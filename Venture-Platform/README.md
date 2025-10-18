# Decentralized Crowdfunding Investment Platform

A blockchain-based crowdfunding platform built on Stacks that enables entrepreneurs to create funding campaigns while allowing investors to participate with micro-investments and earn returns.

## Overview

This smart contract implements a decentralized crowdfunding system where campaign creators can raise funds for their projects, and investors can contribute capital in exchange for projected returns. The platform charges a service fee and includes mechanisms for fund distribution, refunds, and investor tracking.

## Key Features

- **Campaign Creation**: Entrepreneurs can launch funding campaigns with customizable parameters
- **Investment Management**: Support for multiple investors with contribution tracking
- **Return Distribution**: Automated calculation and distribution of returns to investors
- **Refund Mechanism**: Automatic refunds for failed campaigns that don't meet their goals
- **Platform Fees**: Built-in fee collection system (2.5% of contributions)
- **User Profiles**: Reputation tracking system for both creators and investors
- **Administrative Controls**: Emergency campaign suspension capabilities

## Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller lacks required permissions
- `ERR-DUPLICATE-ENTRY (u101)`: Attempt to create duplicate entry
- `ERR-RESOURCE-NOT-FOUND (u102)`: Requested resource does not exist
- `ERR-INSUFFICIENT-BALANCE (u103)`: Insufficient funds for operation
- `ERR-CAMPAIGN-INACTIVE (u104)`: Campaign is not accepting investments
- `ERR-FUNDING-GOAL-NOT-MET (u105)`: Campaign did not reach funding target
- `ERR-FUNDS-ALREADY-CLAIMED (u106)`: Funds have already been withdrawn
- `ERR-INVALID-TRANSFER-AMOUNT (u107)`: Invalid amount specified
- `ERR-TIME-LIMIT-EXCEEDED (u108)`: Deadline has passed
- `ERR-TIME-LIMIT-NOT-REACHED (u109)`: Deadline has not been reached
- `ERR-ZERO-VALUE-NOT-ALLOWED (u110)`: Zero values not permitted
- `ERR-MALFORMED-INPUT-DATA (u111)`: Invalid input data format
- `ERR-CAMPAIGN-ID-OUT-OF-RANGE (u112)`: Campaign ID exceeds limits

### Platform Configuration
- `SERVICE-FEE-BASIS-POINTS`: 250 (2.5% platform fee)
- `MAXIMUM-CAMPAIGN-IDENTIFIER`: 1,000,000 campaigns maximum
- `MINIMUM-TITLE-CHARACTERS`: At least 1 character required
- `MINIMUM-DESCRIPTION-CHARACTERS`: At least 10 characters required

## Data Structures

### User Profiles
Tracks user activity and reputation:
- `cumulative-investment-amount`: Total amount invested across all campaigns
- `campaigns-created-count`: Number of campaigns created
- `trust-score`: Reputation score based on platform activity
- `identity-verified`: Verification status

### Funding Campaigns
Complete campaign information:
- `campaign-owner`: Principal address of campaign creator
- `campaign-title`: Campaign name (max 100 characters)
- `campaign-description`: Detailed description (max 500 characters)
- `target-funding-amount`: Goal amount in microSTX
- `raised-funding-amount`: Current amount raised
- `expiration-block-height`: Campaign deadline
- `accepting-investments`: Whether campaign is active
- `funding-goal-achieved`: Whether target was reached
- `profit-sharing-completed`: Whether returns have been enabled
- `minimum-contribution-amount`: Minimum investment per contributor
- `projected-return-percentage`: Expected return rate (basis points)
- `unique-investor-count`: Number of distinct investors

### Contribution Records
Individual investment tracking:
- `contributed-amount`: Total amount invested by user
- `contribution-block-height`: Block when contribution was made
- `returns-withdrawal-completed`: Whether returns have been claimed

## Public Functions

### User Management

#### `initialize-user-account`
Creates or updates a user profile and increases trust score by 10 points.

**Returns**: `(ok bool)`

### Campaign Management

#### `launch-funding-campaign`
Creates a new funding campaign with specified parameters.

**Parameters**:
- `campaign-title` (string-ascii 100): Campaign name
- `campaign-description` (string-ascii 500): Campaign details
- `target-amount` (uint): Funding goal in microSTX
- `deadline-block` (uint): Block height deadline
- `minimum-investment` (uint): Minimum contribution amount
- `expected-return-rate` (uint): Projected returns in basis points

**Returns**: `(ok uint)` - The new campaign ID

**Requirements**:
- Title must be at least 1 character
- Description must be at least 10 characters
- Target amount must be greater than 0
- Deadline must be in the future
- Minimum investment must be greater than 0
- Return rate must be <= 10000 (100%)

#### `suspend-campaign-operations`
Administrator-only function to halt a problematic campaign.

**Parameters**:
- `campaign-id` (uint): ID of campaign to suspend

**Returns**: `(ok bool)`

**Requirements**:
- Caller must be contract administrator
- Campaign must be active

### Investment Operations

#### `contribute-to-campaign`
Allows users to invest in an active campaign.

**Parameters**:
- `campaign-id` (uint): Target campaign ID
- `contribution-amount` (uint): Amount to invest in microSTX

**Returns**: `(ok bool)`

**Requirements**:
- Campaign must be accepting investments
- Current block must be before deadline
- Amount must meet minimum contribution requirement
- Amount must be greater than 0

**Note**: A 2.5% platform fee is deducted from contributions

#### `finalize-campaign`
Campaign owner withdraws raised funds after reaching the goal.

**Parameters**:
- `campaign-id` (uint): Campaign to finalize

**Returns**: `(ok uint)` - Amount withdrawn

**Requirements**:
- Caller must be campaign owner
- Campaign must be active
- Funding goal must be achieved

#### `initiate-return-distribution`
Campaign owner enables return claims for investors.

**Parameters**:
- `campaign-id` (uint): Campaign to enable returns for

**Returns**: `(ok bool)`

**Requirements**:
- Caller must be campaign owner
- Campaign must be finalized (not accepting investments)
- Returns must not have been previously initiated

#### `withdraw-investment-returns`
Investors claim their proportional returns.

**Parameters**:
- `campaign-id` (uint): Campaign to claim returns from

**Returns**: `(ok uint)` - Amount of returns claimed

**Requirements**:
- Return distribution must be initiated
- Caller must have invested in the campaign
- Returns must not have been previously claimed

#### `request-contribution-refund`
Investors reclaim funds from failed campaigns.

**Parameters**:
- `campaign-id` (uint): Failed campaign to refund from

**Returns**: `(ok uint)` - Refund amount

**Requirements**:
- Campaign deadline must have passed
- Funding goal must not have been achieved
- Caller must have invested in the campaign
- Refund must not have been previously claimed

### Platform Administration

#### `collect-platform-revenue`
Administrator withdraws accumulated platform fees.

**Parameters**:
- `withdrawal-amount` (uint): Amount to withdraw in microSTX

**Returns**: `(ok uint)` - Amount withdrawn

**Requirements**:
- Caller must be contract administrator
- Withdrawal amount must not exceed accumulated fees
- Amount must be greater than 0

## Read-Only Functions

### `fetch-user-profile`
Retrieves user profile information.

**Parameters**: `user-address` (principal)

**Returns**: User profile map or default values

### `fetch-campaign-details`
Gets complete campaign information.

**Parameters**: `campaign-id` (uint)

**Returns**: Campaign data map or none

### `fetch-investment-record`
Retrieves investment details for a specific investor and campaign.

**Parameters**: 
- `investor-address` (principal)
- `campaign-id` (uint)

**Returns**: Contribution record or none

### `fetch-platform-fee-balance`
Returns total accumulated platform fees.

**Returns**: `uint`

### `fetch-next-campaign-id`
Gets the next available campaign identifier.

**Returns**: `uint`

### `check-funding-goal-status`
Checks if campaign has reached its funding target.

**Parameters**: `campaign-id` (uint)

**Returns**: `bool`

### `compute-investment-returns`
Calculates expected returns based on investment amount.

**Parameters**:
- `campaign-id` (uint)
- `investment-value` (uint)

**Returns**: `(ok uint)` or error

### `fetch-campaign-investor-by-index`
Gets investor address at specific position in campaign.

**Parameters**:
- `campaign-id` (uint)
- `position-index` (uint)

**Returns**: Principal or none

### `fetch-total-investor-count`
Returns total number of unique investors for a campaign.

**Parameters**: `campaign-id` (uint)

**Returns**: `uint`

## Usage Flow

### For Campaign Creators

1. Call `initialize-user-account` to create profile
2. Call `launch-funding-campaign` with campaign parameters
3. Wait for investors to contribute
4. Once goal is reached, call `finalize-campaign` to withdraw funds
5. After project completion, call `initiate-return-distribution`
6. Investors can then claim their returns

### For Investors

1. Call `initialize-user-account` to create profile
2. Find desired campaign using read-only functions
3. Call `contribute-to-campaign` to invest funds
4. If campaign succeeds:
   - Wait for `initiate-return-distribution`
   - Call `withdraw-investment-returns` to claim profits
5. If campaign fails:
   - Wait for deadline to pass
   - Call `request-contribution-refund` to recover investment

## Security Considerations

- All fund transfers use the `try!` operator for error handling
- Campaign owners can only withdraw funds after reaching their goal
- Investors can only claim refunds after deadline if goal was not met
- Platform fees are automatically deducted and tracked
- Administrator privileges are limited to fee collection and emergency suspension
- Double-claim protection through status flags
- Input validation on all parameters

## Fee Structure

The platform charges a 2.5% fee (250 basis points) on all contributions. This fee is:
- Automatically deducted from each contribution
- Accumulated in the platform treasury
- Withdrawable only by the contract administrator