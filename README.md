# BSC Flash Loan DApp

This project is an MVP operator platform for requesting a single-asset flash loan on BNB Chain through Aave V3 and executing a router-based strategy inside the same transaction.

It includes:

- a Solidity flash-loan receiver contract with owner/operator controls
- Hardhat deployment and configuration scripts
- a lightweight browser dashboard for whitelisting assets and routers, then requesting a flash loan

## Important limits

This is not an audited arbitrage bot and it does not generate profit by itself.

You still need:

- a valid `POOL_ADDRESSES_PROVIDER` for the target Aave market
- a profitable off-chain strategy
- correctly encoded router calldata
- enough operational funds for gas

If the strategy does not return the borrowed asset plus premium in the same transaction, Aave reverts the whole transaction.

## Project layout

```text
bsc-flash-loan-dapp/
├─ contracts/
│  └─ BscFlashLoanAutomation.sol
├─ scripts/
│  ├─ deploy.js
│  └─ configure.js
├─ frontend/
│  ├─ index.html
│  ├─ app.js
│  └─ styles.css
├─ .env.example
├─ hardhat.config.js
└─ package.json
```

## Contract behavior

`BscFlashLoanAutomation.sol` does four main things:

1. restricts execution to the owner or approved operators
2. restricts the flash-loan asset and router to owner-managed allowlists
3. requests `flashLoanSimple()` from the current Aave Pool resolved by `PoolAddressesProvider`
4. executes router calldata, verifies repayment capacity, enforces a minimum profit threshold, and approves repayment

The contract deliberately does not hard-code a trading path. That keeps the contract generic, but it means the operator must prepare safe calldata off-chain.

## Setup

1. Install dependencies:

```bash
npm install
```

2. Copy the env file:

```bash
copy .env.example .env
```

3. Fill in:

- `PRIVATE_KEY`
- `BSC_RPC_URL` or `BSC_TESTNET_RPC_URL`
- `POOL_ADDRESSES_PROVIDER`
- optionally `OWNER_ADDRESS`

## Compile

```bash
npm run compile
```

## Deploy

BNB Chain mainnet:

```bash
npm run deploy:bsc
```

BNB Chain testnet:

```bash
npm run deploy:bscTestnet
```

## Configure

Set the following in `.env` first if you want to use the helper script:

- `FLASH_LOAN_CONTRACT`
- `DEFAULT_ROUTER`
- `DEFAULT_ASSET`
- `DEFAULT_OPERATOR`

Then run:

```bash
npm run configure:bsc
```

or:

```bash
npm run configure:bscTestnet
```

## Frontend

Open `frontend/index.html` in a browser, or serve the folder with any static file server.

The dashboard lets you:

- connect a wallet
- load a deployed contract
- allow a router
- allow an asset
- submit a flash-loan request

You must paste prepared router calldata as hex.

## Suggested BNB Chain integration references

- Aave flash loan guide: https://aave.com/docs/aave-v3/guides/flash-loans
- Aave addresses dashboard: https://aave.com/docs/resources/addresses
- PancakeSwap V3 addresses: https://developer.pancakeswap.finance/contracts/v3/addresses

## Security notes

- Keep the contract paused until whitelists are correct.
- Allow only routers you trust and understand.
- Do not expose owner keys in the frontend.
- Do not keep unnecessary funds inside the flash-loan receiver.
- Test every calldata payload on testnet or forked mainnet before using mainnet funds.
- Add slippage limits and route validation in your off-chain strategy generator.
