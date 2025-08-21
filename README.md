# 🎮 Esports Tournament Prize Pool Smart Contract

A decentralized esports tournament management system built on Stacks blockchain where entry fees are pooled and winners receive automatic payouts.

## 🚀 Features

- **Tournament Creation**: Create tournaments with custom entry fees and player limits
- **Player Registration**: Secure entry fee collection and player management  
- **Prize Pool**: Automatic pooling of entry fees with transparent distribution
- **Winner Payouts**: 90% to winner, 10% creator fee
- **Tournament States**: Registration → Active → Completed workflow
- **Refund System**: Emergency refunds and cancelled tournament handling

## 📋 Contract Functions

### Public Functions

#### `create-tournament`
```clarity
(create-tournament (name (string-ascii 50)) (entry-fee uint) (max-players uint) (duration uint))
```
Creates a new tournament with specified parameters.

#### `register-for-tournament`
```clarity
(register-for-tournament (tournament-id uint))
```
Register for a tournament by paying the entry fee.

#### `start-tournament`
```clarity  
(start-tournament (tournament-id uint))
```
Start a tournament (creator or contract owner only).

#### `declare-winner`
```clarity
(declare-winner (tournament-id uint) (winner principal))
```
Declare tournament winner and trigger automatic payout.

#### `end-tournament`
```clarity
(end-tournament (tournament-id uint))
```
End tournament after duration expires, handle refunds if needed.

### Read-Only Functions

#### `get-tournament`
```clarity
(get-tournament (tournament-id uint))
```
Get tournament details by ID.

#### `is-player-registered`
```clarity
(is-player-registered (tournament-id uint) (player principal))
```
Check if player is registered for tournament.

#### `get-contract-balance`
```clarity
(get-contract-balance)
```
Get total STX balance held by contract.

## 🎯 Usage Example

```clarity
;; Create tournament
(contract-call? .esports-tournament-prize-pool create-tournament "Championship Finals" u1000000 u8 u1000)

;; Register for tournament
(contract-call? .esports-tournament-prize-pool register-for-tournament u1)

;; Start tournament (creator only)
(contract-call? .esports-tournament-prize-pool start-tournament u1)

;; Declare winner (creator only)
(contract-call? .esports-tournament-prize-pool declare-winner u1 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

## 💰 Prize Distribution

- **90%** goes to tournament winner
- **10%** goes to tournament creator as fee
- Entry fees are held in contract until payout

## 🔒 Security Features

- Entry fee validation before registration
- Tournament state management prevents invalid operations
- Creator/owner authorization for administrative functions
- Emergency refund system for edge cases

## 🛠 Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing

### Testing
```bash
clarinet test
```

### Deploy
```bash
clarinet deploy
```

## 📖 Tournament States

1. **🟢 Registration**: Players can join and pay entry fees
2. **🔴 Active**: Tournament is running, no new registrations  
3. **✅ Completed**: Winner declared and paid out
4. **❌ Cancelled**: Tournament ended without winner, refunds issued

## ⚠️ Important Notes

- Entry fees are non-refundable once tournament starts
- Tournaments auto-cancel if duration expires without winner
- Contract owner has emergency refund capabilities
- Maximum 50 tournaments per player tracking limit

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Submit pull request with tests

## 📄 License

MIT License - see LICENSE file for details
