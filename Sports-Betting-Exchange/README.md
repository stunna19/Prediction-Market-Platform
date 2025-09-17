# Sports Betting Exchange

A comprehensive blockchain-based platform for creating and managing sports betting markets with multiple payout strategies, automated settlement, and decentralized governance features.

## Overview

The Sports Betting Exchange is a decentralized smart contract built on the Stacks blockchain that enables users to create betting markets for sporting events, place wagers on outcomes, and automatically distribute payouts based on configurable payout methods.

## Features

- **Multi-Outcome Betting Markets**: Support for up to 10 different outcomes per market
- **Multiple Payout Strategies**: Winner-takes-all, stake-proportional, and fixed-odds betting
- **Automated Settlement**: Smart contract handles payout distribution automatically
- **Market Management**: Create, deactivate, and cancel betting markets
- **Deadline Protection**: Time-based restrictions on betting and market operations
- **Refund System**: Automatic refunds for cancelled markets
- **Administrative Controls**: Contract administrator can resolve market outcomes

## Constants and Limits

- **Minimum Wager Amount**: 1 STX
- **Maximum Market Outcomes**: 10 per market
- **Maximum Winners Per Event**: 5 outcomes can be declared as winners
- **Contract Administrator**: Set to the contract deployer

## Payout Methods

### 1. Winner-Takes-All
The entire prize pool is divided equally among all winning participants.

### 2. Stake-Proportional
Participants receive back their original stake amount.

### 3. Fixed-Odds Betting
Participants receive their stake plus winnings calculated using predefined multipliers.

## Core Functions

### Market Creation

```clarity
(establish-sports-betting-market 
  sporting-event-description 
  available-betting-outcomes 
  wager-acceptance-deadline 
  selected-payout-method 
  outcome-payout-multipliers)
```

Creates a new betting market with specified parameters.

**Parameters:**
- `sporting-event-description`: Description of the sporting event (max 256 characters)
- `available-betting-outcomes`: List of possible outcomes (2-10 outcomes)
- `wager-acceptance-deadline`: Block height when betting closes
- `selected-payout-method`: One of the supported payout strategies
- `outcome-payout-multipliers`: Optional multipliers for fixed-odds betting

### Placing Wagers

```clarity
(submit-participant-wager market-identifier chosen-outcome wager-amount)
```

Allows participants to place wagers on specific outcomes.

**Parameters:**
- `market-identifier`: Unique ID of the betting market
- `chosen-outcome`: Index of the selected outcome (1-based)
- `wager-amount`: Amount to wager in STX

### Market Management

#### Deactivate Market
```clarity
(deactivate-betting-market market-identifier)
```
Deactivates a market after the betting deadline expires. Can be called by market creator or contract administrator.

#### Cancel Market
```clarity
(cancel-betting-market market-identifier)
```
Cancels a market before the deadline and initiates refunds. Only market creator can cancel.

#### Declare Winners
```clarity
(establish-market-winning-outcomes market-identifier winning-outcome-indices)
```
Officially declares winning outcomes. Only contract administrator can perform this action.

### Claiming Payouts

```clarity
(process-winning-payout-claim market-identifier)
```
Allows winning participants to claim their payouts from resolved markets.

## Read-Only Functions

### Market Information
- `get-betting-market-information(market-identifier)`: Retrieve complete market data
- `get-participant-betting-details(market-identifier, participant-principal)`: Get specific participant's position
- `estimate-potential-participant-winnings(market-identifier, participant-principal)`: Calculate potential winnings

### Platform Information
- `get-current-blockchain-height()`: Current block height
- `get-next-available-market-id()`: Next market identifier
- `get-supported-payout-strategies()`: List of available payout methods
- `get-platform-metadata()`: Platform statistics and information
- `generate-market-statistics(market-identifier)`: Detailed market statistics

## Error Codes

### Authorization Errors
- `100`: Unauthorized access
- `104`: Insufficient balance
- `118`: Payout transaction failed

### Market State Errors
- `101`: Duplicate market exists
- `102`: Betting market not found
- `103`: Betting market inactive
- `105`: Market outcome already determined
- `106`: Active market cannot close
- `107`: Expired market cannot cancel
- `113`: Betting deadline exceeded
- `119`: Refund previously processed

### Validation Errors
- `108`: Invalid outcome count
- `109`: Invalid betting deadline
- `110`: Unsupported payout method
- `111`: Odds data missing
- `112`: Outcome selection invalid
- `114`: Winners not declared
- `115`: Excessive winners declared
- `116`: Winner declaration invalid
- `117`: Selected outcome not winner
- `120`: Event description empty
- `121`: Wager amount invalid

## Usage Examples

### Creating a Market

```clarity
(establish-sports-betting-market 
  "Lakers vs Warriors - NBA Finals Game 1"
  (list "Lakers Win" "Warriors Win" "Draw")
  u1000000  ;; Block height deadline
  "winner-takes-all"
  none)
```

### Placing a Bet

```clarity
(submit-participant-wager u1 u1 u100) ;; Market 1, Outcome 1, 100 STX
```

### Claiming Winnings

```clarity
(process-winning-payout-claim u1) ;; Claim winnings from market 1
```

## Security Features

- **Access Control**: Market creators and administrators have specific permissions
- **Deadline Enforcement**: Time-based restrictions prevent late betting
- **Balance Validation**: Ensures participants have sufficient funds
- **Outcome Validation**: Prevents invalid winner declarations
- **Refund Protection**: Automatic refunds for cancelled markets

## Market Lifecycle

1. **Creation**: Market creator establishes market with outcomes and deadline
2. **Betting Phase**: Participants place wagers until deadline
3. **Settlement**: Administrator declares winning outcomes
4. **Payout**: Winners claim their rewards based on selected payout method

## Administrative Functions

Only the contract administrator can:
- Declare winning outcomes for markets
- Access platform-wide statistics
- Resolve disputes (through outcome declaration)

## Best Practices

- Set reasonable betting deadlines to allow sufficient participation time
- Choose appropriate payout methods based on the nature of the sporting event
- Provide clear and descriptive outcome options
- Ensure adequate STX balance before placing wagers
- Claim winnings promptly after markets are resolved

## Technical Requirements

- Stacks blockchain compatible wallet
- Sufficient STX balance for wagers and transaction fees
- Understanding of Clarity smart contract interactions