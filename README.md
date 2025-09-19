# 🏪 Local Shop Inventory Collateralization Pool

A Clarity smart contract that enables local shops to pool their inventory as collateral, unlocking community microcredit opportunities.

## 💡 Concept

Local shops deposit their merchandise into a shared collateral pool, which community members can borrow against. This creates a decentralized lending system backed by real-world inventory assets.

## 🚀 Features

- **Shop Registration & Verification** 🏪
- **Inventory Deposits** 📦
- **Microloan Origination** 💰
- **Automated Repayment Tracking** 📊
- **Collateral Management** 🔒
- **Liquidation Mechanisms** ⚖️

## 📋 How It Works

### For Shop Owners

1. **Register** your shop with a unique name
2. **Get verified** by the contract owner
3. **Deposit inventory** items with their values
4. **Earn** from the collateral pool participation

### For Borrowers

1. **Request loans** against the collateral pool
2. **Receive funds** up to 50% of total pool value
3. **Repay** with 5% interest
4. **Avoid liquidation** by repaying on time

## 🔧 Contract Functions

### Public Functions

| Function | Description |
|----------|-------------|
| `register-shop` | Register a new shop with name |
| `verify-shop` | Verify a shop (owner only) |
| `deposit-inventory` | Add inventory to collateral pool |
| `request-loan` | Request a microloan |
| `repay-loan` | Make loan payments |
| `liquidate-overdue-loan` | Liquidate overdue loans |
| `withdraw-inventory` | Remove inventory from pool |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-shop-info` | Get shop details |
| `get-inventory-item` | Get inventory item details |
| `get-loan-info` | Get loan information |
| `get-pool-stats` | Get pool statistics |
| `get-available-collateral` | Check available collateral |

## 💳 Usage Examples

### Register and Verify Shop
```clarity
;; Register shop
(contract-call? .contract register-shop "Bob's Electronics")

;; Owner verifies the shop
(contract-call? .contract verify-shop 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Deposit Inventory
```clarity
;; Deposit a laptop worth 1000 STX
(contract-call? .contract deposit-inventory "MacBook Pro 2023" u1000000000)
```

### Request Loan
```clarity
;; Request 500 STX loan for 1000 blocks
(contract-call? .contract request-loan u500000000 u1000)
```

### Repay Loan
```clarity
;; Repay 100 STX towards loan #1
(contract-call? .contract repay-loan u1 u100000000)
```

## 📊 Pool Mechanics

- **Collateralization Ratio**: 150% (loans require 1.5x collateral backing)
- **Interest Rate**: 5% fixed
- **Maximum Utilization**: 50% of total pool value
- **Loan Status**: Active → Repaid/Liquidated

## 🛡️ Security Features

- Owner-only shop verification
- Collateral requirement enforcement
- Automatic liquidation for overdue loans
- Pool utilization limits
- Shop-specific inventory tracking

## 🏗️ Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- Node.js (for testing)

### Setup
```bash
clarinet console
```

### Testing
```bash
clarinet test
```

## 📈 Pool Statistics

Check real-time pool health:
- Total pool value
- Outstanding loans
- Available collateral
- Utilization ratio

## ⚠️ Risk Considerations

- Inventory valuation accuracy
- Shop verification process
- Collateral liquidation mechanisms
- Market volatility impact

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Submit a pull request

## 📄 License

MIT License - See LICENSE file for details

---

*Empowering local communities through decentralized collateralized lending* 🌟
