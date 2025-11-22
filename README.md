# PhilanthropyDAO

A decentralized autonomous organization (DAO) for philanthropic governance and charitable fund allocation on the Stacks blockchain. PhilanthropyDAO enables transparent charitable giving through donor-weighted voting and impact measurement oracles.

## Overview

PhilanthropyDAO is a Clarity smart contract that facilitates democratic allocation of charitable funds through a governance system where voting power is proportional to donation amounts. The contract incorporates impact measurement oracles to ensure transparency and accountability in charitable giving.

## Features

- **Donor-Weighted Voting**: Voting power is proportional to donation amounts, ensuring that contributors have influence commensurate with their stake
- **Proposal-Based Fund Allocation**: Donors can create proposals for charitable fund distribution to specific recipients
- **Quorum Requirements**: Proposals must achieve 50% participation threshold based on total donations
- **Impact Measurement Oracles**: Authorized oracles can submit impact reports for executed proposals, ensuring transparency
- **Treasury Management**: Automatic tracking of total donations, distributed funds, and available balance
- **Time-Bound Proposals**: Each proposal has a defined voting period with expiration mechanism
- **One Vote Per Donor**: Prevention of duplicate voting on the same proposal
- **State Management**: Comprehensive proposal lifecycle tracking (Active, Passed, Rejected, Executed)

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Version**: 1.0.0
- **Clarity Version**: 3
- **Voting Quorum**: 50% of total donations
- **Proposal States**: Active (1), Passed (2), Rejected (3), Executed (4)

### Data Structures

**Donors Map**: Tracks individual donor contributions
```clarity
(define-map donors principal uint)
```

**Proposals Map**: Stores proposal details including proposer, recipient, amount, votes, and state
```clarity
(define-map proposals uint {...})
```

**Votes Map**: Records voter participation per proposal to prevent double voting
```clarity
(define-map votes {proposal-id: uint, voter: principal} bool)
```

**Impact Reports Map**: Stores oracle-submitted impact assessments for executed proposals
```clarity
(define-map impact-reports uint {...})
```

**Authorized Oracles Map**: Maintains list of approved impact measurement oracles
```clarity
(define-map authorized-oracles principal bool)
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Node.js](https://nodejs.org/) (v14 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment and interaction

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd PhilanthropyDAO
```

2. Navigate to the contract directory:
```bash
cd PhilanthropyDAO_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify the contract:
```bash
clarinet check
```

5. Run tests (if available):
```bash
clarinet test
```

## Usage Examples

### Donating to the DAO

Donors contribute STX to the DAO treasury, which grants them voting power:

```clarity
(contract-call? .PhilanthropyDAO donate u1000000) ;; Donate 1 STX (in microSTX)
```

### Creating a Proposal

Any donor can create a proposal to allocate funds to a charitable recipient:

```clarity
(contract-call? .PhilanthropyDAO create-proposal
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7  ;; recipient
    u500000                                        ;; amount (0.5 STX)
    "Fund Local Food Bank"                        ;; title
    "Allocate funds to support community food distribution program"  ;; description
    u144                                          ;; duration in blocks (~1 day)
)
```

### Voting on a Proposal

Donors vote on active proposals with their donation-weighted voting power:

```clarity
;; Vote in favor
(contract-call? .PhilanthropyDAO vote u1 true)

;; Vote against
(contract-call? .PhilanthropyDAO vote u1 false)
```

### Finalizing a Proposal

After the voting period expires, anyone can finalize the proposal:

```clarity
(contract-call? .PhilanthropyDAO finalize-proposal u1)
```

If the proposal passes (more votes for than against) and meets quorum requirements, funds are automatically transferred to the recipient.

### Submitting Impact Reports

Authorized oracles can submit impact assessments for executed proposals:

```clarity
(contract-call? .PhilanthropyDAO submit-impact-report
    u1                                            ;; proposal-id
    u85                                           ;; impact-score (0-100)
    "Successfully distributed 500 meals to 200 families in Q1 2024"  ;; report
)
```

## Contract Functions Documentation

### Public Functions

#### `donate`
```clarity
(donate (amount uint))
```
Allows users to contribute STX to the DAO treasury and receive voting power.

**Parameters:**
- `amount`: Amount of STX to donate (in microSTX)

**Returns:** `(response bool uint)`

**Errors:**
- `err-invalid-amount (u104)`: Amount must be greater than 0

---

#### `create-proposal`
```clarity
(create-proposal (recipient principal) (amount uint) (title (string-ascii 100))
                 (description (string-ascii 500)) (duration uint))
```
Creates a new charitable funding proposal. Only donors can create proposals.

**Parameters:**
- `recipient`: Principal address to receive funds if proposal passes
- `amount`: Amount of STX to allocate (in microSTX)
- `title`: Proposal title (max 100 characters)
- `description`: Proposal description (max 500 characters)
- `duration`: Voting period duration in Stacks blocks

**Returns:** `(response uint uint)` - Returns the proposal ID

**Errors:**
- `err-unauthorized (u103)`: Caller must be a donor
- `err-invalid-amount (u104)`: Amount must be greater than 0
- `err-insufficient-funds (u108)`: Amount exceeds available treasury balance

---

#### `vote`
```clarity
(vote (proposal-id uint) (vote-for bool))
```
Casts a vote on an active proposal with donor-weighted voting power.

**Parameters:**
- `proposal-id`: ID of the proposal to vote on
- `vote-for`: `true` to vote in favor, `false` to vote against

**Returns:** `(response bool uint)`

**Errors:**
- `err-not-found (u101)`: Proposal does not exist
- `err-unauthorized (u103)`: Caller is not a donor
- `err-proposal-not-active (u106)`: Proposal is not in active state
- `err-proposal-expired (u105)`: Voting period has ended
- `err-already-voted (u107)`: Caller has already voted on this proposal

---

#### `finalize-proposal`
```clarity
(finalize-proposal (proposal-id uint))
```
Finalizes voting and executes the proposal if it passed. Can be called by anyone after voting period expires.

**Parameters:**
- `proposal-id`: ID of the proposal to finalize

**Returns:** `(response bool uint)` - Returns `true` if proposal passed, `false` if rejected

**Errors:**
- `err-not-found (u101)`: Proposal does not exist
- `err-proposal-not-active (u106)`: Proposal is not in active state
- `err-proposal-expired (u105)`: Called before voting period ended
- `err-insufficient-funds (u108)`: Quorum not reached

**Execution Logic:**
- Proposal passes if: votes-for > votes-against AND quorum is met
- If passed: funds are transferred and state set to Executed
- If rejected: state set to Rejected

---

#### `add-oracle`
```clarity
(add-oracle (oracle principal))
```
Authorizes a principal to submit impact reports. Owner-only function.

**Parameters:**
- `oracle`: Principal address to authorize

**Returns:** `(response bool uint)`

**Errors:**
- `err-owner-only (u100)`: Only contract owner can call this function

---

#### `remove-oracle`
```clarity
(remove-oracle (oracle principal))
```
Removes oracle authorization. Owner-only function.

**Parameters:**
- `oracle`: Principal address to revoke

**Returns:** `(response bool uint)`

**Errors:**
- `err-owner-only (u100)`: Only contract owner can call this function

---

#### `submit-impact-report`
```clarity
(submit-impact-report (proposal-id uint) (impact-score uint)
                      (report (string-ascii 500)))
```
Submits an impact measurement report for an executed proposal. Oracle-only function.

**Parameters:**
- `proposal-id`: ID of the executed proposal
- `impact-score`: Numerical impact score (suggested 0-100 scale)
- `report`: Detailed impact report (max 500 characters)

**Returns:** `(response bool uint)`

**Errors:**
- `err-not-found (u101)`: Proposal does not exist
- `err-invalid-oracle (u109)`: Caller is not an authorized oracle
- `err-proposal-not-active (u106)`: Proposal is not in executed state
- `err-impact-already-reported (u110)`: Report already submitted for this proposal

---

### Read-Only Functions

#### `get-donor-balance`
```clarity
(get-donor-balance (donor principal))
```
Returns the total donation amount for a specific donor.

**Returns:** `(response uint uint)`

---

#### `get-proposal`
```clarity
(get-proposal (proposal-id uint))
```
Retrieves full details of a specific proposal.

**Returns:** `(response (optional proposal-data) uint)`

---

#### `get-impact-report`
```clarity
(get-impact-report (proposal-id uint))
```
Retrieves the impact report for a proposal, if submitted.

**Returns:** `(response (optional impact-report-data) uint)`

---

#### `is-authorized-oracle`
```clarity
(is-authorized-oracle (oracle principal))
```
Checks if a principal is an authorized oracle.

**Returns:** `(response bool uint)`

---

#### `has-voted`
```clarity
(has-voted (proposal-id uint) (voter principal))
```
Checks if a voter has already voted on a specific proposal.

**Returns:** `(response bool uint)`

---

#### `get-total-donations`
```clarity
(get-total-donations)
```
Returns the total amount donated to the DAO.

**Returns:** `(response uint uint)`

---

#### `get-total-distributed`
```clarity
(get-total-distributed)
```
Returns the total amount distributed to charitable causes.

**Returns:** `(response uint uint)`

---

#### `get-available-balance`
```clarity
(get-available-balance)
```
Returns the current treasury balance available for allocation.

**Returns:** `(response uint uint)`

---

#### `get-proposal-counter`
```clarity
(get-proposal-counter)
```
Returns the total number of proposals created.

**Returns:** `(response uint uint)`

---

#### `get-voting-power`
```clarity
(get-voting-power (voter principal))
```
Returns the voting power for a specific address (equal to their total donations).

**Returns:** `(response uint uint)`

---

#### `has-quorum`
```clarity
(has-quorum (proposal-id uint))
```
Checks if a proposal has reached the required quorum threshold (50% of total donations).

**Returns:** `(response bool uint)`

**Errors:**
- `err-not-found (u101)`: Proposal does not exist

## Deployment Guide

### Local Deployment (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .PhilanthropyDAO donate u1000000)
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

3. Verify deployment on [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with your configuration

2. Ensure you have sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. After deployment, immediately authorize impact measurement oracles:
```clarity
(contract-call? .PhilanthropyDAO add-oracle <oracle-principal>)
```

## Security Considerations

### Contract Security Features

1. **Access Control**: Owner-only functions for oracle management
2. **Authorization Checks**: Donor verification before proposal creation and voting
3. **State Validation**: Comprehensive checks for proposal states and expiration
4. **Double-Vote Prevention**: Mapping-based tracking prevents duplicate voting
5. **Balance Verification**: Ensures sufficient funds before proposal creation
6. **Quorum Requirements**: Prevents low-participation proposals from executing

### Security Best Practices

1. **Oracle Selection**: Carefully vet and select trustworthy impact measurement oracles
2. **Proposal Review**: Donors should thoroughly review proposals before voting
3. **Duration Setting**: Set appropriate voting durations (recommended: 144-1008 blocks or 1-7 days)
4. **Amount Limits**: Consider implementing proposal amount limits relative to treasury size
5. **Multi-Oracle Validation**: Consider requiring multiple oracle confirmations for large distributions
6. **Regular Audits**: Periodically review executed proposals and impact reports

### Known Limitations

1. **Single Impact Report**: Each proposal can only have one impact report
2. **No Proposal Cancellation**: Active proposals cannot be cancelled by proposers
3. **No Vote Changes**: Voters cannot change their vote after casting
4. **Fixed Quorum**: 50% quorum is hardcoded and cannot be adjusted
5. **No Refund Mechanism**: Donations cannot be withdrawn once contributed

### Audit Recommendations

Before mainnet deployment, consider:
- Professional security audit of the contract code
- Stress testing with various proposal scenarios
- Testing oracle integration and impact reporting workflows
- Validating arithmetic operations for edge cases
- Testing with maximum string lengths for title/description fields

## Error Codes Reference

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Only contract owner can perform this action |
| u101 | err-not-found | Requested resource does not exist |
| u102 | err-already-exists | Resource already exists |
| u103 | err-unauthorized | Caller lacks required authorization |
| u104 | err-invalid-amount | Invalid amount specified (must be > 0) |
| u105 | err-proposal-expired | Proposal voting period has ended or not ended |
| u106 | err-proposal-not-active | Proposal is not in the required state |
| u107 | err-already-voted | Voter has already cast a vote on this proposal |
| u108 | err-insufficient-funds | Insufficient treasury balance or quorum not met |
| u109 | err-invalid-oracle | Caller is not an authorized oracle |
| u110 | err-impact-already-reported | Impact report already submitted for proposal |

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## License

This project is released under the MIT License. See LICENSE file for details.

## Resources

- [Clarity Language Reference](https://docs.stacks.co/clarity/)
- [Stacks Documentation](https://docs.stacks.co/)
- [Clarinet Documentation](https://github.com/hirosystems/clarinet)
- [Hiro Platform](https://www.hiro.so/)

## Support

For questions, issues, or feature requests, please open an issue on the GitHub repository.
