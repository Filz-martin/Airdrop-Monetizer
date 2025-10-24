# Airdrop Monetizer Smart Contract

## Overview

The Airdrop Monetizer is a Clarity smart contract built on the Stacks blockchain that enables recipients of token airdrops to immediately monetize their positions by selling call options. This allows airdrop recipients to lock in guaranteed profits regardless of future price action.

## Problem Statement

Token airdrop recipients often face uncertainty about when to sell their tokens. Selling too early may mean missing out on potential gains, while holding too long risks price depreciation. The Airdrop Monetizer solves this by allowing recipients to earn immediate premiums while maintaining upside exposure.

## How It Works

### For Airdrop Recipients (Option Sellers)

1. **Deposit Tokens**: Transfer your airdropped tokens into the contract
2. **Create Call Option**: Set your terms (token amount, strike price, premium, expiration)
3. **Receive Premium**: Get paid immediately when a buyer purchases your option
4. **Outcome**: Either the buyer exercises (you receive strike price) or the option expires (you keep your tokens plus the premium)

### For Option Buyers

1. **Browse Options**: View available call options listed by sellers
2. **Purchase Option**: Pay the premium to acquire the right to buy tokens
3. **Exercise or Expire**: Before expiration, either exercise at the strike price or let it expire worthless

## Key Features

- **Guaranteed Income**: Sellers receive premiums upfront regardless of price movement
- **Covered Calls**: All options are fully collateralized with locked tokens
- **Flexible Terms**: Sellers set their own strike prices, premiums, and expiration periods
- **Trustless Execution**: Smart contract automatically handles token transfers and settlements
- **No Counterparty Risk**: Tokens are locked in the contract until expiration or exercise

## Contract Functions

### Public Functions

#### deposit-tokens
```clarity
(deposit-tokens (amount uint))
```
Deposits tokens into the contract for your account.

**Parameters:**
- `amount`: Number of tokens to deposit

**Returns:** `(ok true)` on success

---

#### withdraw-tokens
```clarity
(withdraw-tokens (amount uint))
```
Withdraws unlocked tokens from your account balance.

**Parameters:**
- `amount`: Number of tokens to withdraw

**Returns:** `(ok true)` on success

---

#### create-call-option
```clarity
(create-call-option (token-amount uint) (strike-price uint) (premium uint) (expiry-blocks uint))
```
Creates a new call option by locking tokens and setting terms.

**Parameters:**
- `token-amount`: Number of tokens covered by the option
- `strike-price`: Price in microSTX the buyer must pay to exercise
- `premium`: Upfront payment in microSTX from buyer to seller
- `expiry-blocks`: Number of blocks until option expires

**Returns:** `(ok option-id)` - The unique ID of the created option

**Example:**
- Lock 1000 tokens
- Strike price: 10,000,000 microSTX (10 STX)
- Premium: 200,000 microSTX (0.2 STX)
- Expiry: 144 blocks (approximately 24 hours)

---

#### buy-call-option
```clarity
(buy-call-option (option-id uint))
```
Purchases an existing call option by paying the premium.

**Parameters:**
- `option-id`: The ID of the option to purchase

**Returns:** `(ok true)` on success

**Requirements:**
- Option must be active and unsold
- Option must not be expired
- Buyer must have sufficient STX for premium

---

#### exercise-call-option
```clarity
(exercise-call-option (option-id uint))
```
Exercises a purchased call option to buy the underlying tokens.

**Parameters:**
- `option-id`: The ID of the option to exercise

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be the option buyer
- Option must not be expired
- Option must not already be exercised
- Buyer must have sufficient STX for strike price

---

#### reclaim-expired-option
```clarity
(reclaim-expired-option (option-id uint))
```
Allows sellers to reclaim their tokens after an option expires unexercised.

**Parameters:**
- `option-id`: The ID of the expired option

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be the option seller
- Option must be expired
- Option must not have been exercised

---

#### cancel-option
```clarity
(cancel-option (option-id uint))
```
Cancels an unsold option and returns tokens to the seller.

**Parameters:**
- `option-id`: The ID of the option to cancel

**Returns:** `(ok true)` on success

**Requirements:**
- Caller must be the option seller
- Option must not have been purchased
- Option must still be active

---

### Read-Only Functions

#### get-option
```clarity
(get-option (option-id uint))
```
Retrieves details about a specific option.

**Returns:** Option data including seller, buyer, amounts, prices, and status

---

#### get-user-options
```clarity
(get-user-options (user principal))
```
Gets all option IDs associated with a user (as buyer or seller).

**Returns:** List of option IDs

---

#### get-token-balance
```clarity
(get-token-balance (user principal))
```
Gets the available token balance for a user.

**Returns:** Token balance as uint

---

#### get-option-nonce
```clarity
(get-option-nonce)
```
Gets the current option ID counter.

**Returns:** Next option ID to be created

---

## Use Cases

### Example 1: Conservative Seller
- Received 10,000 tokens from airdrop
- Current market price: $1 per token
- Creates option: Strike $1.50, Premium $1,000, 7 days expiry
- **Guaranteed outcome**: $1,000 profit immediately
- **If exercised**: Additional $15,000 = $16,000 total
- **If expires**: Keeps tokens + $1,000 premium

### Example 2: Bullish Buyer
- Sees airdrop tokens trading at $1
- Believes price will reach $3
- Buys option: Strike $1.50, Premium $1,000, 7 days
- Price rises to $3
- Exercises option: Pays $15,000 for tokens worth $30,000
- **Net profit**: $14,000 ($30,000 - $15,000 - $1,000)

### Example 3: Hedged Seller
- Received 5,000 tokens worth $5,000
- Uncertain about price direction
- Creates option: Strike $1.20, Premium $500
- **Scenario A** (price rises to $2): Option exercised, receives $6,500 total
- **Scenario B** (price drops to $0.50): Keeps tokens worth $2,500 + $500 = $3,000
- Either outcome better than immediate sale at $1

## Error Codes

- `u100` - Owner only operation
- `u101` - Option not found
- `u102` - Option already exists or action already taken
- `u103` - Insufficient token balance
- `u104` - Option expired
- `u105` - Option not yet expired
- `u106` - Invalid parameters
- `u107` - Unauthorized access

## Security Considerations

1. **Token Locking**: Tokens are locked in the contract when options are created, preventing double-spending
2. **Expiration Checks**: All time-sensitive operations verify current block height
3. **Authorization**: Only sellers can cancel options, only buyers can exercise
4. **State Management**: Options track active status, exercise status, and buyer assignment
5. **Balance Tracking**: Internal accounting prevents withdrawal of locked tokens

## Deployment

### Prerequisites
- Clarinet CLI installed
- Stacks wallet with STX for deployment

### Steps
1. Clone the repository
2. Run `clarinet check` to verify contract syntax
3. Run `clarinet test` to execute test suite
4. Deploy to testnet: `clarinet deploy --testnet`
5. Deploy to mainnet: `clarinet deploy --mainnet`

## Testing

Run the test suite:
```bash
npm install
npm test
```

## Future Enhancements

- Support for multiple token types (SIP-010 fungible tokens)
- Put options for downside protection
- Option marketplace with order book
- Partial exercise capabilities
- Automated market maker for option pricing
- Oracle integration for fair value pricing

## License

MIT License

## Support

For issues, questions, or contributions, please open an issue on the GitHub repository.

## Disclaimer

This smart contract is provided as-is. Users should conduct their own security audits and understand the risks involved in options trading. Always test thoroughly on testnet before mainnet deployment.