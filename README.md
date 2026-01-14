# PresVault

Immutable voting infrastructure contract for presidential primaries and general elections with multi-signature verification and publicly auditable vote tallying.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [Error Codes](#error-codes)
- [License](#license)

## Overview

PresVault is a Clarity smart contract designed for the Stacks blockchain that provides a secure, transparent, and immutable voting infrastructure for presidential elections. The contract supports both primary and general elections, featuring multi-signature verification for result finalization and a comprehensive audit trail for public verification.

## Features

### Election Management
- Support for both presidential primaries and general elections
- Block-height based election timing (start and end blocks)
- Candidate registration with party affiliation
- Voter registration system per election

### Multi-Signature Verification
- Configurable multi-sig threshold (default: 3 of 5 signers required)
- Authorized signer management by contract owner
- Election finalization requires multiple independent signatures
- Prevents single point of failure in result certification

### Publicly Auditable Vote Tallying
- Real-time vote counting per candidate
- SHA256 vote hashing for audit trail
- Vote verification system for voters
- Complete transparency of election results after finalization

### Security Features
- One vote per registered voter per election
- Immutable vote records
- Block-height timestamp for all votes
- Prevention of double-voting and vote manipulation

## Technical Specifications

| Specification | Value |
|---------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Required Signatures | 3 |
| Maximum Signers | 5 |
| Election Types | Primary (1), General (2) |

### Data Structures

**Elections Map**
```clarity
{
  name: (string-ascii 100),
  election-type: uint,
  start-block: uint,
  end-block: uint,
  candidate-count: uint,
  total-votes: uint,
  is-finalized: bool,
  creator: principal
}
```

**Candidates Map**
```clarity
{
  name: (string-ascii 100),
  party: (string-ascii 50),
  vote-count: uint
}
```

**Vote Audit Log**
```clarity
{
  vote-hash: (buff 32),
  block-height: uint,
  timestamp: uint
}
```

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks Wallet](https://www.hiro.so/wallet) for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/PresVault.git
cd PresVault
```

2. Install dependencies:
```bash
cd PresVault_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

## Usage

### Creating an Election

```clarity
;; Create a general election starting at block 1000, ending at block 2000
(contract-call? .PresVault create-election
  "2024 Presidential General Election"
  u2
  u1000
  u2000)
```

### Adding Candidates

```clarity
;; Add a candidate to election ID 1
(contract-call? .PresVault add-candidate
  u1
  "John Doe"
  "Democratic")
```

### Registering Voters

```clarity
;; Register a voter for election ID 1
(contract-call? .PresVault register-voter
  u1
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Casting a Vote

```clarity
;; Cast a vote for candidate 1 in election 1
(contract-call? .PresVault cast-vote u1 u1)
```

### Finalizing an Election (Multi-Sig)

```clarity
;; Each authorized signer must call this function
(contract-call? .PresVault sign-finalization u1)
```

### Querying Results

```clarity
;; Get election details
(contract-call? .PresVault get-election u1)

;; Get candidate vote count
(contract-call? .PresVault get-candidate-votes u1 u1)

;; Get finalized results
(contract-call? .PresVault get-election-results u1)
```

## Contract Functions

### Administrative Functions

| Function | Description | Access |
|----------|-------------|--------|
| `add-signer` | Add an authorized multi-sig signer | Owner only |
| `remove-signer` | Remove an authorized signer | Owner only |
| `create-election` | Create a new election | Owner only |
| `add-candidate` | Add a candidate to an election | Owner only |
| `register-voter` | Register a voter for an election | Owner only |

### Voting Functions

| Function | Description | Access |
|----------|-------------|--------|
| `cast-vote` | Cast a vote for a candidate | Registered voters |
| `sign-finalization` | Sign to finalize election results | Authorized signers |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-election` | Get election details by ID |
| `get-candidate` | Get candidate details |
| `get-candidate-votes` | Get vote count for a candidate |
| `get-total-votes` | Get total votes in an election |
| `has-voted` | Check if an address has voted |
| `is-voter-registered` | Check voter registration status |
| `get-election-count` | Get total number of elections |
| `check-election-active` | Check if election is currently active |
| `is-election-finalized` | Check if election is finalized |
| `get-vote-audit` | Get vote audit entry |
| `get-finalization-signature-count` | Get current signature count |
| `has-signed-finalization` | Check if signer has signed |
| `get-required-signatures` | Get required signature threshold |
| `check-is-signer` | Verify if address is authorized signer |
| `get-signer-count` | Get number of authorized signers |
| `get-election-results` | Get finalized election results |
| `verify-vote-recorded` | Verify a vote was recorded |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml for testnet:
```toml
[network]
name = "testnet"
```

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Ensure all tests pass:
```bash
clarinet test
```

2. Review the contract thoroughly

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. After deployment, set up authorized signers:
```clarity
(contract-call? .PresVault add-signer 'SIGNER_ADDRESS_1)
(contract-call? .PresVault add-signer 'SIGNER_ADDRESS_2)
(contract-call? .PresVault add-signer 'SIGNER_ADDRESS_3)
```

### Post-Deployment Checklist

- [ ] Verify contract deployment on explorer
- [ ] Add at least 3 authorized signers
- [ ] Test election creation on testnet first
- [ ] Document signer addresses securely
- [ ] Establish signer communication protocols

## Security Notes

### Access Control
- Only the contract owner can create elections, add candidates, and register voters
- Only authorized signers can finalize election results
- Voters can only vote once per election

### Immutability
- Once a vote is cast, it cannot be modified or deleted
- Election results become permanent after finalization
- All votes are recorded with block-height timestamps

### Multi-Signature Security
- Election finalization requires 3 out of 5 authorized signatures
- Signers cannot sign twice for the same election
- Elections can only be finalized after the end block has passed

### Audit Trail
- Every vote generates a SHA256 hash stored in the audit log
- Vote hashes include election ID, candidate ID, and voter address
- Voters can verify their vote was recorded correctly

### Recommendations
- Store signer private keys in hardware wallets
- Use a distributed set of signers across different organizations
- Conduct regular security audits before major elections
- Test thoroughly on testnet before mainnet deployment
- Implement off-chain voter identity verification

### Known Limitations
- Voter registration is managed off-chain and submitted by the contract owner
- The contract does not implement voter identity verification
- Block-height timing may vary slightly from real-world time

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller is not authorized for this action |
| u101 | ERR-ELECTION-NOT-FOUND | Election ID does not exist |
| u102 | ERR-ELECTION-NOT-ACTIVE | Election is not currently active |
| u103 | ERR-ALREADY-VOTED | Voter has already cast a vote |
| u104 | ERR-INVALID-CANDIDATE | Candidate ID does not exist |
| u105 | ERR-ELECTION-ALREADY-EXISTS | Election already exists |
| u106 | ERR-NOT-REGISTERED-VOTER | Voter is not registered |
| u107 | ERR-INSUFFICIENT-SIGNATURES | Not enough signatures for finalization |
| u108 | ERR-ALREADY-SIGNED | Signer has already signed |
| u109 | ERR-ELECTION-FINALIZED | Election has already been finalized |
| u110 | ERR-ELECTION-NOT-ENDED | Election has not ended yet |
| u111 | ERR-INVALID-ELECTION-TYPE | Invalid election type specified |
| u112 | ERR-VOTER-ALREADY-REGISTERED | Voter is already registered |
| u113 | ERR-CANDIDATE-ALREADY-EXISTS | Candidate already exists |
| u114 | ERR-INVALID-TIME-RANGE | Invalid start/end block range |
| u115 | ERR-SIGNER-ALREADY-EXISTS | Signer is already authorized |
| u116 | ERR-MAX-SIGNERS-REACHED | Maximum number of signers reached |

## License

This project is licensed under the MIT License - see the LICENSE file for details.

---

Built on the Stacks blockchain using Clarity smart contracts.
