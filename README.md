# CurrencyBasket

A Stacks smart contract for creating synthetic exposure to traditional global currencies through diversified currency baskets.

## Overview

CurrencyBasket enables users to create and manage synthetic exposure to multiple global currencies without directly holding the underlying assets. Users can mint synthetic currency basket tokens backed by STX collateral, providing diversified exposure to traditional financial markets through blockchain infrastructure.

## Features

- **Synthetic Asset Creation**: Create synthetic exposure to traditional currencies
- **Diversified Currency Baskets**: Build custom baskets with multiple global currencies  
- **Weighted Composition**: Define precise weight allocations for each currency in a basket
- **Oracle Integration**: Real-time price feeds through integrated oracle system
- **Collateralized Minting**: STX-backed token minting with automated collateral management
- **Redemption Mechanism**: Redeem synthetic tokens for underlying STX collateral
- **Protocol Fees**: Built-in fee structure for protocol sustainability
- **Position Management**: Track user positions across multiple currency baskets

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Token Standard**: SIP-010 Fungible Token
- **Clarity Version**: 2.0
- **Epoch**: 2.5

### Architecture Components

- **Currency Oracle Trait**: Interface for price feed integration
- **Fungible Token**: `currency-basket-token` for synthetic exposure
- **Data Maps**: 
  - `currencies`: Currency metadata and pricing
  - `currency-baskets`: Basket configurations
  - `basket-composition`: Weight allocations
  - `user-positions`: Individual user holdings
  - `currency-oracles`: Oracle contract addresses

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks development toolkit
- Node.js 18+ 
- npm or yarn

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd CurrencyBasket
```

2. Install dependencies:
```bash
cd CurrencyBasket_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Check contract syntax:
```bash
clarinet check
```

## Usage Examples

### Creating a Currency Basket

```clarity
;; Create a basket with USD (50%), EUR (30%), JPY (20%)
(contract-call? .CurrencyBasket create-basket 
  "Global Major Currencies"
  (list "USD" "EUR" "JPY")
  (list u5000 u3000 u2000)) ;; Weights in basis points (10000 = 100%)
```

### Minting Synthetic Tokens

```clarity
;; Mint 100 units of basket tokens for basket ID 0
(contract-call? .CurrencyBasket mint-basket-tokens u0 u100)
```

### Redeeming Tokens

```clarity
;; Redeem 50 units of basket tokens for STX
(contract-call? .CurrencyBasket redeem-basket-tokens u0 u50)
```

### Updating Currency Prices

```clarity
;; Update USD price to $1.00 (in micro-units)
(contract-call? .CurrencyBasket update-currency-price "USD" u1000000)
```

## Contract Functions

### Public Functions

#### `add-currency(symbol, initial-price, oracle)`
Adds a new supported currency with oracle integration.
- **Access**: Contract owner only
- **Parameters**:
  - `symbol`: 3-character currency code (e.g., "USD")
  - `initial-price`: Initial price in micro-units
  - `oracle`: Oracle contract principal for price feeds

#### `create-basket(name, currency-list, weights)`
Creates a new diversified currency basket.
- **Parameters**:
  - `name`: Basket name (max 50 characters)
  - `currency-list`: List of currency symbols (max 10)
  - `weights`: Corresponding weights in basis points (must sum to 10000)
- **Returns**: Basket ID

#### `mint-basket-tokens(basket-id, amount)`
Mints synthetic tokens for a specific basket.
- **Collateral**: Requires STX transfer for backing + protocol fee
- **Parameters**:
  - `basket-id`: Target basket identifier
  - `amount`: Number of tokens to mint

#### `redeem-basket-tokens(basket-id, amount)`
Redeems synthetic tokens for STX collateral.
- **Parameters**:
  - `basket-id`: Target basket identifier  
  - `amount`: Number of tokens to redeem
- **Returns**: Net STX amount after fees

#### `update-currency-price(symbol, new-price)`
Updates currency price data.
- **Access**: Contract owner or registered oracle
- **Parameters**:
  - `symbol`: Currency symbol to update
  - `new-price`: New price in micro-units

### Read-Only Functions

#### `get-currency-data(symbol)`
Returns currency metadata and current price.

#### `get-basket-info(basket-id)`
Returns basket configuration and statistics.

#### `get-basket-composition(basket-id, currency)`
Returns weight allocation for a currency in a basket.

#### `get-user-position(user, basket-id)`
Returns user's token holdings for a specific basket.

#### `calculate-basket-value(basket-id)`
Calculates current STX value of basket tokens.

#### `get-protocol-fee-rate()`
Returns current protocol fee rate in basis points.

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
::deploy_contracts
```

3. Add supported currencies:
```clarity
(contract-call? .CurrencyBasket add-currency "USD" u1000000 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Security Considerations

### Access Controls
- Contract owner permissions for currency management
- Oracle-based price updates with authentication
- User-specific position tracking and validation

### Economic Security
- STX collateralization for all synthetic tokens
- Protocol fees for sustainability and security incentives  
- Weighted basket validation (must sum to 100%)
- Minimum amount requirements prevent dust attacks

### Oracle Dependencies
- Relies on external price oracles for currency valuation
- Oracle failure protection through error handling
- Price staleness considerations in production deployments

### Known Limitations
- Maximum 10 currencies per basket
- Simplified basket valuation algorithm (placeholder implementation)
- No liquidation mechanism for under-collateralized positions
- Fixed precision calculations (6 decimal places)

### Audit Recommendations
- Complete oracle integration testing
- Implement basket value calculation algorithm
- Add liquidation mechanisms for risk management  
- Extensive economic security testing
- Gas optimization review

## Error Codes

| Code | Description |
|------|-------------|
| u100 | ERR_UNAUTHORIZED - Insufficient permissions |
| u101 | ERR_INSUFFICIENT_BALANCE - Insufficient token balance |
| u102 | ERR_CURRENCY_NOT_FOUND - Currency not supported |
| u103 | ERR_INVALID_AMOUNT - Invalid amount parameter |
| u104 | ERR_BASKET_NOT_FOUND - Basket does not exist |
| u105 | ERR_ORACLE_ERROR - Oracle-related error |
| u106 | ERR_INVALID_WEIGHT - Invalid weight allocation |

## Development

### Testing

Run the test suite:
```bash
npm test
```

Run tests with coverage:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

### Project Structure

```
CurrencyBasket_contract/
├── contracts/
│   └── CurrencyBasket.clar      # Main contract
├── tests/
│   └── CurrencyBasket.test.ts   # Test suite
├── settings/
│   ├── Devnet.toml             # Local development config
│   ├── Testnet.toml            # Testnet deployment config
│   └── Mainnet.toml            # Mainnet deployment config
├── Clarinet.toml               # Project configuration
├── package.json                # Node.js dependencies
└── tsconfig.json               # TypeScript configuration
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add comprehensive tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with detailed description

## License

[Specify License]

## Disclaimer

This smart contract is experimental software. Use at your own risk. Thoroughly test and audit before any production deployment. The synthetic assets created by this contract are not backed by actual currency reserves and carry inherent smart contract and oracle risks.