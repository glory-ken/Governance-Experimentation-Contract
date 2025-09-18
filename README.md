### Governance Experimentation Smart Contract

A comprehensive governance smart contract built on Stacks blockchain that enables experimental governance models with proposal creation, token-weighted voting, and automated execution.

## Features

### Core Governance

- **Proposal Creation**: Create proposals with customizable governance models
- **Token-Weighted Voting**: Vote with weight proportional to token balance
- **Automated Execution**: Execute proposals that meet quorum and majority requirements
- **Vote Delegation**: Delegate voting power to other addresses


### Experimental Models

- **Multiple Governance Types**: Support for different experimental governance models
- **Configurable Parameters**: Adjustable voting periods, quorum thresholds, and proposal requirements
- **Model Validation**: Only enabled governance models can be used for proposals


## Contract Parameters

| Parameter | Default Value | Description
|-----|-----|-----
| Min Proposal Threshold | 1,000,000 tokens | Minimum tokens required to create proposal
| Quorum Percentage | 20% | Minimum participation required for valid vote
| Voting Period | 2,880 blocks (~48 hours) | Duration of voting period
| Min Voting Period | 1,440 blocks (~24 hours) | Minimum allowed voting period
| Max Voting Period | 20,160 blocks (~2 weeks) | Maximum allowed voting period


## Key Functions

### Public Functions

#### `enable-experiment(model)`

- **Access**: Contract owner only
- **Purpose**: Enable a new governance model for experimentation


#### `create-proposal(title, description, target-contract, function-name, parameters, governance-model)`

- **Access**: Token holders meeting threshold
- **Purpose**: Create a new governance proposal
- **Requirements**: Must have minimum token balance and use enabled governance model


#### `vote(proposal-id, support)`

- **Access**: Token holders
- **Purpose**: Cast vote on active proposal
- **Weight**: Based on token balance at time of voting


#### `execute-proposal(proposal-id)`

- **Access**: Anyone (if conditions met)
- **Purpose**: Execute passed proposal
- **Requirements**: Voting ended, quorum met, majority support, not already executed


#### `delegate-vote(delegate, weight)`

- **Access**: Token holders
- **Purpose**: Delegate voting weight to another address


### Read-Only Functions

#### `get-proposal(proposal-id)`

Returns complete proposal details including votes and status

#### `get-proposal-status(proposal-id)`

Returns current status: active, passed, executed, quorum-met

#### `get-governance-params()`

Returns current governance parameters

## Usage Example

```plaintext
;; 1. Enable a governance model (owner only)
(contract-call? .governance enable-experiment "quadratic-voting")

;; 2. Create a proposal
(contract-call? .governance create-proposal 
  "Increase Rewards" 
  "Proposal to increase staking rewards by 10%" 
  (some 'ST1REWARDS-CONTRACT) 
  (some "update-rewards") 
  (some 0x1234) 
  "quadratic-voting")

;; 3. Vote on proposal
(contract-call? .governance vote u1 true)

;; 4. Execute proposal (after voting period)
(contract-call? .governance execute-proposal u1)
```

## Error Codes

| Code | Error | Description
|-----|-----|-----
| u100 | ERR-NOT-AUTHORIZED | Insufficient permissions
| u101 | ERR-PROPOSAL-NOT-FOUND | Proposal doesn't exist
| u102 | ERR-VOTING-ENDED | Voting period has ended
| u103 | ERR-VOTING-ACTIVE | Voting period hasn't started
| u104 | ERR-ALREADY-VOTED | User has already voted
| u105 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance
| u106 | ERR-PROPOSAL-EXECUTED | Proposal already executed
| u107 | ERR-QUORUM-NOT-MET | Insufficient participation
| u108 | ERR-INVALID-INPUT | Invalid input parameters


## Security Features

- **Input Validation**: All user inputs are validated and sanitized
- **Access Control**: Owner-only functions for critical operations
- **Double-Voting Prevention**: Users cannot vote twice on same proposal
- **Quorum Requirements**: Proposals need minimum participation to pass
- **Execution Guards**: Multiple checks before proposal execution


This contract enables safe experimentation with different governance mechanisms while maintaining security and preventing common attack vectors.