use starknet::ContractAddress;

#[starknet::interface]
trait IUltraKeccakHonkVerifier<TContractState> {
    fn verify_ultra_keccak_honk_proof(
        self: @TContractState, full_proof_with_hints: Span<felt252>,
    ) -> Option<Span<u256>>;
}

#[starknet::interface]
pub trait IPortfolio<TContractState> {
    fn fetch_total_balance(self: @TContractState, user_address: ContractAddress) -> u256;
    fn deposit(ref self: TContractState, amount: u256, user_address: ContractAddress);
    fn stake(ref self: TContractState, amount: u256, user_address: ContractAddress);
    fn claim_rewards(ref self: TContractState, user_address: ContractAddress);
    fn withdraw(ref self: TContractState, amount: u256, user_address: ContractAddress);
    fn unstake(ref self: TContractState, amount: u256, user_address: ContractAddress);
    fn fetch_wallet_balance(self: @TContractState, user_address: ContractAddress) -> u256;
    fn fetch_staked_balance(self: @TContractState, user_address: ContractAddress) -> u256;
    fn fetch_pending_rewards(self: @TContractState, user_address: ContractAddress) -> u256;
    fn zkdeposit(self: @TContractState, full_proof_with_hints: Span<felt252>) -> bool;
}

#[starknet::contract]
pub mod PortfolioContract {
    use openzeppelin::token::erc20::{
        ERC20ABIDispatcher, ERC20ABIDispatcherTrait, ERC20Component, ERC20HooksEmptyImpl,
    };
    use openzeppelin::upgrades::UpgradeableComponent;
    use openzeppelin::upgrades::interface::IUpgradeable;
    use starknet::storage::{
        Map, StoragePathEntry, StoragePointerReadAccess, StoragePointerWriteAccess,
    };
    use starknet::{ClassHash, ContractAddress, get_caller_address};
    use super::{IUltraKeccakHonkVerifierDispatcher, IUltraKeccakHonkVerifierDispatcherTrait};

    component!(path: UpgradeableComponent, storage: upgradeable, event: UpgradeableEvent);
    component!(path: ERC20Component, storage: erc20, event: ERC20Event);

    impl UpgradeableInternalImpl = UpgradeableComponent::InternalImpl<ContractState>;

    #[abi(embed_v0)]
    impl ERC20MixinImpl = ERC20Component::ERC20MixinImpl<ContractState>;
    impl ERC20InternalImpl = ERC20Component::InternalImpl<ContractState>;

    #[storage]
    pub struct Storage {
        wallet_balances: Map<ContractAddress, u256>,
        staked_balances: Map<ContractAddress, u256>,
        pending_rewards: Map<ContractAddress, u256>,
        user_total_stark_yields: Map<ContractAddress, u256>,
        used_commitments: Map<u256, bool>,
        #[substorage(v0)]
        upgradeable: UpgradeableComponent::Storage,
        #[substorage(v0)]
        erc20: ERC20Component::Storage,
    }

    #[event]
    #[derive(Drop, starknet::Event)]
    enum Event {
        UpgradeableEvent: UpgradeableComponent::Event,
        #[flat]
        ERC20Event: ERC20Component::Event,
    }

    #[abi(embed_v0)]
    pub impl Portfolio of super::IPortfolio<ContractState> {
        fn fetch_total_balance(self: @ContractState, user_address: ContractAddress) -> u256 {
            let wallet = self.wallet_balances.entry(user_address).read();
            let staked = self.staked_balances.entry(user_address).read();
            wallet + staked
        }

        fn deposit(ref self: ContractState, amount: u256, user_address: ContractAddress) {
            let current_wallet = self.wallet_balances.entry(user_address).read();
            self.wallet_balances.entry(user_address).write(current_wallet + amount);
        }

        fn stake(ref self: ContractState, amount: u256, user_address: ContractAddress) {
            let current_wallet = self.wallet_balances.entry(user_address).read();
            assert(current_wallet >= amount, 'Insufficient wallet balance');
            self.wallet_balances.entry(user_address).write(current_wallet - amount);
            let current_staked = self.staked_balances.entry(user_address).read();
            self.staked_balances.entry(user_address).write(current_staked + amount);
        }

        fn claim_rewards(ref self: ContractState, user_address: ContractAddress) {
            let rewards = self.pending_rewards.entry(user_address).read();
            if rewards == 0 {
                return;
            }
            self.pending_rewards.entry(user_address).write(0);
            let current_wallet = self.wallet_balances.entry(user_address).read();
            self.wallet_balances.entry(user_address).write(current_wallet + rewards);
        }

        fn withdraw(ref self: ContractState, amount: u256, user_address: ContractAddress) {
            let erc20 = ERC20ABIDispatcher {
                contract_address: 0x04861ba938aed21f2cd7740acd3765ac4d2974783a3218367233de0153490cb6
                    .try_into()
                    .unwrap(),
            };
            let current_wallet_balance = self.wallet_balances.entry(user_address).read();
            assert(current_wallet_balance >= amount, 'Insufficient staked balance');
            self.wallet_balances.entry(user_address).write(current_wallet_balance - amount);
            erc20.transfer(user_address, amount);
        }

        fn unstake(ref self: ContractState, amount: u256, user_address: ContractAddress) {
            let current_staked = self.staked_balances.entry(user_address).read();
            assert(current_staked >= amount, 'Insufficient staked balance');
            self.staked_balances.entry(user_address).write(current_staked - amount);
            let current_wallet = self.wallet_balances.entry(user_address).read();
            self.wallet_balances.entry(user_address).write(current_wallet + amount);
        }

        fn fetch_wallet_balance(self: @ContractState, user_address: ContractAddress) -> u256 {
            self.wallet_balances.entry(user_address).read()
        }

        fn fetch_staked_balance(self: @ContractState, user_address: ContractAddress) -> u256 {
            self.staked_balances.entry(user_address).read()
        }

        fn fetch_pending_rewards(self: @ContractState, user_address: ContractAddress) -> u256 {
            self.pending_rewards.entry(user_address).read()
        }

        fn zkdeposit(self: @ContractState, full_proof_with_hints: Span<felt252>) -> bool {
            let verifier = IUltraKeccakHonkVerifierDispatcher {
                contract_address: 0x063f47236270c5596192ba3c6fcce23018953cae33d92a3128f1cdb8c006d4a8
                    .try_into()
                    .unwrap(),
            };
            let result: Option<Span<u256>> = verifier
                .verify_ultra_keccak_honk_proof(full_proof_with_hints);
            // let outputs = result.expect('Invalid proof');
            // let len = outputs.len();
            // assert(len > 0, 'empty verifier output');
            // let yield_amount: u256 = *outputs.at(len - 1);
            // let deposit_commitment: u256 = *outputs.at(3);
            // let already_used = self.used_commitments.entry(deposit_commitment).read();
            // assert(!already_used, 'Commitment already used');
            // let caller = get_caller_address();
            // let current_balance = self.wallet_balances.entry(caller).read();
            // let new_balance = current_balance + yield_amount;
            // self.user_total_stark_yields.entry(caller).write(new_balance);
            // self.used_commitments.entry(deposit_commitment).write(true);
            true
        }
    }


    #[abi(embed_v0)]
    impl UpgradeableImpl of IUpgradeable<ContractState> {
        fn upgrade(ref self: ContractState, new_class_hash: ClassHash) {
            self.upgradeable.upgrade(new_class_hash);
        }
    }
}

