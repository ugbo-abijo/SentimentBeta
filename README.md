# SentimentBeta

On-chain sentiment oracle derivatives tracking social signal alpha

## Overview

SentimentBeta is a decentralized platform built on the Stacks blockchain that enables sentiment-based derivative trading. The platform allows registered oracles to submit sentiment data about various assets, aggregates this data into weighted sentiment scores, and enables traders to open leveraged positions based on sentiment movements.

## Features

- **Decentralized Sentiment Oracle Network**: Register as an oracle by staking STX and submit sentiment signals for various assets
- **Reputation-Weighted Aggregation**: Sentiment data is weighted by oracle reputation scores for more accurate signals
- **Sentiment-Based Derivatives**: Open LONG or SHORT positions based on sentiment movements
- **Leveraged Trading**: Support for leveraged positions with configurable leverage ratios
- **Automated Settlement**: Positions automatically settle after a predefined period with PnL calculation
- **Collateral Management**: Deposit and withdraw STX as collateral for trading
- **Platform Fees**: Built-in fee mechanism (2% default) on profitable settlements

## Technical Specifications

### Blockchain
- **Platform**: Stacks Blockchain
- **Language**: Clarity (Version 3)
- **Epoch**: Latest

### Key Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| Minimum Oracle Stake | 1,000 STX | Required stake to become a registered oracle |
| Sentiment Range | 0-100 | 0 = extremely bearish, 50 = neutral, 100 = extremely bullish |
| Settlement Period | 144 blocks | Approximately 24 hours (assuming 10-minute blocks) |
| Platform Fee | 2% | Fee taken from profitable position settlements |

### Smart Contract Architecture

#### Data Structures

**Oracles Map**
```clarity
{
  stake: uint,
  reputation-score: uint,
  total-submissions: uint,
  accurate-submissions: uint,
  registered-at: uint
}
```

**Sentiment Signals Map**
```clarity
{
  oracle: principal,
  asset-symbol: (string-ascii 10),
  sentiment-score: uint,
  timestamp: uint,
  block-height: uint,
  metadata: (string-utf8 256)
}
```

**Aggregated Sentiment Map**
```clarity
{
  total-sentiment: uint,
  submission-count: uint,
  weighted-sentiment: uint,
  is-finalized: bool
}
```

**Positions Map**
```clarity
{
  trader: principal,
  asset-symbol: (string-ascii 10),
  position-type: (string-ascii 5), // "LONG" or "SHORT"
  entry-sentiment: uint,
  amount: uint,
  leverage: uint,
  open-block: uint,
  settlement-block: uint,
  is-settled: bool,
  pnl: int
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd SentimentBeta
```

2. Navigate to the contract directory:
```bash
cd SentimentBeta_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run Clarinet console:
```bash
clarinet console
```

5. Run tests:
```bash
clarinet test
```

## Usage Examples

### For Oracles

#### Register as an Oracle

To become an oracle, you must stake at least 1,000 STX:

```clarity
(contract-call? .SentimentBeta register-oracle u1000000000)
```

#### Submit Sentiment Signal

Submit a sentiment score (0-100) for an asset:

```clarity
(contract-call? .SentimentBeta submit-sentiment "BTC" u75 u"Positive social media trends detected")
```

### For Traders

#### Deposit Collateral

Deposit STX to use as collateral for trading:

```clarity
(contract-call? .SentimentBeta deposit u5000000000)
```

#### Open a Position

Open a LONG position on BTC with 2x leverage:

```clarity
(contract-call? .SentimentBeta open-position "BTC" "LONG" u1000000000 u2)
```

Open a SHORT position on ETH with 3x leverage:

```clarity
(contract-call? .SentimentBeta open-position "ETH" "SHORT" u500000000 u3)
```

#### Settle a Position

After the settlement period (144 blocks), settle your position:

```clarity
(contract-call? .SentimentBeta settle-position u1)
```

#### Withdraw Funds

Withdraw available balance:

```clarity
(contract-call? .SentimentBeta withdraw u1000000000)
```

### Read-Only Functions

#### Check Oracle Information

```clarity
(contract-call? .SentimentBeta get-oracle 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

#### Get User Balance

```clarity
(contract-call? .SentimentBeta get-user-balance tx-sender)
```

#### Get Position Details

```clarity
(contract-call? .SentimentBeta get-position u1)
```

#### Get Current Sentiment

```clarity
(contract-call? .SentimentBeta get-current-sentiment "BTC" u1000)
```

#### Get Sentiment Signal

```clarity
(contract-call? .SentimentBeta get-signal u1)
```

## Contract Functions Documentation

### Public Functions

#### `register-oracle`
**Parameters**: `(stake-amount uint)`
**Returns**: `(response bool uint)`
**Description**: Register as a sentiment oracle by staking STX. Minimum stake: 1,000 STX.

#### `submit-sentiment`
**Parameters**: `(asset-symbol (string-ascii 10)) (sentiment-score uint) (metadata (string-utf8 256))`
**Returns**: `(response uint uint)`
**Description**: Submit a sentiment signal for an asset. Only registered oracles can call this function.

#### `open-position`
**Parameters**: `(asset-symbol (string-ascii 10)) (position-type (string-ascii 5)) (amount uint) (leverage uint)`
**Returns**: `(response uint uint)`
**Description**: Open a derivative position (LONG or SHORT) with specified leverage.

#### `settle-position`
**Parameters**: `(position-id uint)`
**Returns**: `(response {pnl: int, payout: uint, fee: uint} uint)`
**Description**: Settle a position after the settlement period and calculate profit/loss.

#### `deposit`
**Parameters**: `(amount uint)`
**Returns**: `(response uint uint)`
**Description**: Deposit STX as collateral for trading.

#### `withdraw`
**Parameters**: `(amount uint)`
**Returns**: `(response bool uint)`
**Description**: Withdraw available STX balance.

### Read-Only Functions

#### `get-oracle`
**Parameters**: `(oracle principal)`
**Returns**: `(optional oracle-data)`
**Description**: Get oracle registration and reputation data.

#### `get-signal`
**Parameters**: `(signal-id uint)`
**Returns**: `(optional signal-data)`
**Description**: Get sentiment signal details by ID.

#### `get-aggregated-sentiment`
**Parameters**: `(asset-symbol (string-ascii 10)) (period-start uint)`
**Returns**: `(optional aggregated-data)`
**Description**: Get aggregated sentiment data for an asset in a specific period.

#### `get-position`
**Parameters**: `(position-id uint)`
**Returns**: `(optional position-data)`
**Description**: Get position details by ID.

#### `get-user-balance`
**Parameters**: `(user principal)`
**Returns**: `(response uint uint)`
**Description**: Get user's collateral balance.

#### `get-current-sentiment`
**Parameters**: `(asset-symbol (string-ascii 10)) (period-start uint)`
**Returns**: `uint`
**Description**: Get the current weighted average sentiment score for an asset.

## Deployment Guide

### Devnet Deployment

1. Start the local devnet:
```bash
clarinet integrate
```

2. Deploy the contract:
```bash
clarinet deployments apply -p deployments/default.devnet-plan.yaml
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Configure your mainnet settings in `settings/Mainnet.toml`

2. Review the deployment plan carefully

3. Deploy to mainnet:
```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

## Security Notes

### Oracle System
- Oracles must stake a minimum of 1,000 STX to participate
- Reputation scores weight sentiment submissions
- Oracle stakes are held by the contract and can be subject to slashing (future enhancement)

### Trading Risks
- Leveraged positions amplify both gains and losses
- Positions are locked until the settlement period expires (144 blocks)
- Platform fees (2%) are deducted from profitable positions
- Users should only deposit funds they can afford to lose

### Smart Contract Security
- All critical functions validate caller permissions
- Balance checks prevent overdrafts and insufficient collateral issues
- Settlement period enforcement prevents premature position closure
- Position data is immutable once settled

### Known Limitations
- Sentiment range is fixed at 0-100 with no decimal precision
- Settlement period is fixed at 144 blocks
- No mechanism for oracle slashing based on inaccurate submissions
- Platform fee percentage can only be changed by redeployment

### Recommended Practices
- Start with small position sizes to test the system
- Oracles should submit reliable and timely sentiment data
- Monitor your positions and ensure settlement after the period expires
- Keep sufficient collateral in your account to cover potential losses
- Verify all transaction details before confirming

### Audit Status
This smart contract has not undergone a professional security audit. Use at your own risk in production environments.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action requires contract owner privileges |
| u101 | err-not-authorized | Caller not authorized for this action |
| u102 | err-insufficient-stake | Oracle stake amount below minimum |
| u103 | err-invalid-sentiment | Sentiment score outside valid range (0-100) |
| u104 | err-position-not-found | Position ID does not exist |
| u105 | err-already-settled | Position has already been settled |
| u106 | err-settlement-not-ready | Settlement period has not elapsed |
| u107 | err-insufficient-balance | User balance insufficient for operation |
| u108 | err-oracle-not-registered | Caller is not a registered oracle |

## License

This project is provided as-is for educational and research purposes.

## Contributing

Contributions are welcome. Please submit pull requests with clear descriptions of changes and ensure all tests pass.

## Support

For issues, questions, or suggestions, please open an issue in the repository.
