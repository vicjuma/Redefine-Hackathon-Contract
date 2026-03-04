# COMMANDS

1. Import Account `sncast account import --type ready --address 0x02f02356893365D8fC0F91663A0DaE38a3f2690B616026BC52D1D4c126E008E7 --private-key 0x07b81c2c18f4c2486e583c3b1ef05222f7d9a2a01e5fa815aeb2009004c94419 --network sepolia`

2. Declare Class `sncast declare --contract-name PortfolioContract --network sepolia` (class hash: 0x44d627a042f92cb2ae540405938776e31d314b4b8a5de0afe5961ade70c0bfc)

3. Deploy Contract `sncast deploy --class-hash 0x4d0300cf32de505c58e90d36f5d793ad885057c6d2f057833c84ac81683bd55 --network sepolia` (Contract Address: 0x02e5f0821522bf53b59bbc326b97ad41c672994e222467330e9cd339478e4a5c) or (sncast --account account-2 deploy --class-hash 0x4d0300cf32de505c58e90d36f5d793ad885057c6d2f057833c84ac81683bd55 --network sepolia)

sncast invoke --contract-address 0x02e5f0821522bf53b59bbc326b97ad41c672994e222467330e9cd339478e4a5c --network sepolia --function upgrade --arguments '0x6560ba853b8c98039d89214e33b2fbfceaf0ccf61170e9af26f102cce98fdcd'
