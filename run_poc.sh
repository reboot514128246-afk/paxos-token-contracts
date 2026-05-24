#!/bin/bash
export URL_ETH_MAINNET=http://localhost:8545
export URL_ETH_SEPOLIA=http://localhost:8545
export URL_INK_MAINNET=http://localhost:8545
export URL_INK_SEPOLIA=http://localhost:8545
export URL_ARB_MAINNET=http://localhost:8545
export URL_ARB_SEPOLIA=http://localhost:8545
export URL_XLAYER_TESTNET=http://localhost:8545
export URL_XLAYER_MAINNET=http://localhost:8545
export PRIVATE_KEY=0xabc123abc123abc123abc123abc123abc123abc123abc123abc123abc123abc1
npx hardhat test test/PoC_ShareDrift.js
npx hardhat test test/PoC_ShareDrift_SameGroup.js
