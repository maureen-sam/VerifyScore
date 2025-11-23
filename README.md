# VerifyScore

A Clarity smart contract for measuring and tracking KYC provider reputation on the Stacks blockchain. VerifyScore enables transparent assessment of verification accuracy, regulatory compliance, and false positive rates through audited baseline comparisons and score locking mechanisms.

## Overview

VerifyScore provides a decentralized reputation system for Know Your Customer (KYC) providers, allowing auditors to measure and track provider performance across key metrics. The contract supports score locking for investigation periods and maintains historical audit baselines for performance comparison.

## Features

- **Provider Registration**: Self-service registration for KYC providers with unique identification
- **Multi-Metric Scoring**: Track three key performance indicators:
  - Verification accuracy (0-100%)
  - Regulatory compliance (0-100%)
  - False positive rate (0-100%, lower is better)
- **Audited Baselines**: Record historical performance benchmarks with auditor attestation
- **Score Locking**: Temporarily freeze scores during investigations or dispute resolution
- **Overall Score Calculation**: Weighted composite score (40% accuracy + 40% compliance + 20% inverse false-positive)
- **Performance Comparison**: Compare current metrics against historical audit baselines
- **Verification Tracking**: Record total number of verifications performed by each provider
- **Access Control**: Role-based permissions for contract owner and designated auditor
- **Provider Management**: Activate/deactivate providers as needed

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 3
- **Contract Name**: VerifyScore
- **Score Range**: 0-10000 (representing 0.00% to 100.00%)
- **String Limits**:
  - Provider name: 50 ASCII characters
  - Lock reason: 128 UTF-8 characters
  - Audit notes: 256 UTF-8 characters

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (version 2.0 or higher)
- Node.js (version 14 or higher)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd VerifyScore
```

2. Navigate to the contract directory:
```bash
cd VerifyScore_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
clarinet test
```

5. Start local development environment:
```bash
clarinet console
```

## Usage Examples

### Register as a KYC Provider

```clarity
(contract-call? .VerifyScore register-provider "Acme KYC Services")
```

### Update Provider Scores (Auditor Only)

```clarity
(contract-call? .VerifyScore update-provider-scores
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u9500  ;; 95.00% accuracy
    u9800  ;; 98.00% compliance
    u250   ;; 2.50% false positive rate
)
```

### Record an Audit Baseline

```clarity
(contract-call? .VerifyScore record-audit-baseline
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u9200  ;; baseline accuracy
    u9500  ;; baseline compliance
    u300   ;; baseline false positive
    u"Q4 2024 audit - initial baseline"
)
```

### Lock Provider Scores

```clarity
(contract-call? .VerifyScore lock-scores
    'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7
    u1000  ;; unlock at block height 1000
    u"Under investigation for compliance issues"
)
```

### Query Provider Information

```clarity
;; Get provider details
(contract-call? .VerifyScore get-provider 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Get provider scores
(contract-call? .VerifyScore get-provider-scores 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Calculate overall weighted score
(contract-call? .VerifyScore calculate-overall-score 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)

;; Compare to baseline audit
(contract-call? .VerifyScore compare-to-baseline 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 u1)
```

### Record a Verification

```clarity
;; Provider records that they performed a verification
(contract-call? .VerifyScore record-verification tx-sender)
```

## Contract Functions Documentation

### Read-Only Functions

#### get-provider
Returns provider registration details.
```clarity
(define-read-only (get-provider (provider principal)))
```
**Returns**: `(optional { name, registered-at, total-verifications, is-active })`

#### get-provider-scores
Returns current reputation scores for a provider.
```clarity
(define-read-only (get-provider-scores (provider principal)))
```
**Returns**: `(optional { accuracy-score, compliance-score, false-positive-rate, last-updated, is-locked })`

#### get-audit-baseline
Retrieves a specific audit baseline record.
```clarity
(define-read-only (get-audit-baseline (provider principal) (audit-id uint)))
```
**Returns**: `(optional { baseline-accuracy, baseline-compliance, baseline-false-positive, auditor, audit-date, notes })`

#### get-provider-audit-count
Returns the total number of audits recorded for a provider.
```clarity
(define-read-only (get-provider-audit-count (provider principal)))
```
**Returns**: `uint`

#### get-score-lock
Returns score lock information if scores are locked.
```clarity
(define-read-only (get-score-lock (provider principal)))
```
**Returns**: `(optional { locked-by, locked-at, unlock-height, reason })`

#### is-score-locked
Checks if a provider's scores are currently locked.
```clarity
(define-read-only (is-score-locked (provider principal)))
```
**Returns**: `bool`

#### get-auditor
Returns the current auditor principal.
```clarity
(define-read-only (get-auditor))
```
**Returns**: `(response principal)`

#### calculate-overall-score
Calculates weighted composite score from all metrics.
```clarity
(define-read-only (calculate-overall-score (provider principal)))
```
**Formula**: `(accuracy * 0.4) + (compliance * 0.4) + ((10000 - false-positive) * 0.2)`
**Returns**: `(response uint)`

#### compare-to-baseline
Compares current scores to a historical audit baseline.
```clarity
(define-read-only (compare-to-baseline (provider principal) (audit-id uint)))
```
**Returns**: `(response { accuracy-delta, compliance-delta, false-positive-delta, improvement })`

### Public Functions

#### register-provider
Register a new KYC provider (self-service).
```clarity
(define-public (register-provider (name (string-ascii 50))))
```
**Access**: Anyone (creates registration for tx-sender)
**Errors**: `err-already-exists`, `err-invalid-input`

#### update-provider-scores
Update reputation scores for a provider.
```clarity
(define-public (update-provider-scores (provider principal) (accuracy uint) (compliance uint) (false-positive uint)))
```
**Access**: Auditor only
**Errors**: `err-auditor-only`, `err-not-found`, `err-score-locked`, `err-invalid-score`

#### record-audit-baseline
Record a new audit baseline for performance comparison.
```clarity
(define-public (record-audit-baseline (provider principal) (baseline-accuracy uint) (baseline-compliance uint) (baseline-false-positive uint) (notes (string-utf8 256))))
```
**Access**: Auditor only
**Returns**: New audit-id
**Errors**: `err-auditor-only`, `err-not-found`, `err-invalid-score`

#### lock-scores
Lock a provider's scores to prevent updates.
```clarity
(define-public (lock-scores (provider principal) (unlock-height uint) (reason (string-utf8 128))))
```
**Access**: Auditor only
**Errors**: `err-auditor-only`, `err-not-found`, `err-invalid-input`

#### unlock-scores
Unlock a provider's scores after the unlock height is reached.
```clarity
(define-public (unlock-scores (provider principal)))
```
**Access**: Auditor only
**Errors**: `err-auditor-only`, `err-not-found`, `err-score-locked`

#### record-verification
Increment the verification count for a provider.
```clarity
(define-public (record-verification (provider principal)))
```
**Access**: Provider only (must be called by the provider principal)
**Errors**: `err-unauthorized`, `err-not-found`

#### set-auditor
Change the designated auditor principal.
```clarity
(define-public (set-auditor (new-auditor principal)))
```
**Access**: Contract owner only
**Errors**: `err-owner-only`

#### deactivate-provider
Mark a provider as inactive.
```clarity
(define-public (deactivate-provider (provider principal)))
```
**Access**: Contract owner only
**Errors**: `err-owner-only`, `err-not-found`

#### reactivate-provider
Mark an inactive provider as active again.
```clarity
(define-public (reactivate-provider (provider principal)))
```
**Access**: Contract owner only
**Errors**: `err-owner-only`, `err-not-found`

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation requires contract owner |
| u101 | err-not-found | Provider or record not found |
| u102 | err-already-exists | Provider already registered |
| u103 | err-unauthorized | Caller not authorized for operation |
| u104 | err-invalid-score | Score outside valid range (0-10000) |
| u105 | err-score-locked | Scores are locked and cannot be modified |
| u106 | err-invalid-input | Invalid input parameters |
| u107 | err-auditor-only | Operation requires auditor role |

## Deployment Guide

### Deploy to Devnet

1. Configure your devnet settings in `settings/Devnet.toml`
2. Deploy the contract:
```bash
clarinet deployments generate --devnet
clarinet deployments apply --devnet
```

### Deploy to Testnet

1. Configure your testnet settings in `settings/Testnet.toml`
2. Ensure you have testnet STX tokens
3. Deploy the contract:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Deploy to Mainnet

1. Configure your mainnet settings in `settings/Mainnet.toml`
2. Review all contract code and test thoroughly
3. Ensure you have sufficient STX for deployment
4. Deploy the contract:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Security Considerations

### Access Control

- **Contract Owner**: Has exclusive rights to set auditor, deactivate/reactivate providers
- **Auditor**: Has exclusive rights to update scores, record baselines, lock/unlock scores
- **Providers**: Can only register themselves and record their own verifications

### Score Integrity

- Scores are validated to be within range (0-10000) before updates
- Score locking prevents tampering during investigations
- Unlock height must be in the future to prevent immediate unlocking
- Historical audit baselines are immutable once recorded

### Best Practices

1. **Auditor Selection**: Choose a trusted, independent auditor principal
2. **Regular Audits**: Record baselines periodically to track performance trends
3. **Score Verification**: Always verify scores before relying on them for decisions
4. **Lock Management**: Use score locks judiciously and provide clear reasons
5. **Provider Vetting**: Verify provider identity before registration in production
6. **Monitoring**: Track verification counts to detect anomalies

### Known Limitations

- Provider names cannot be changed after registration
- Audit baselines cannot be updated or deleted once recorded
- Score locks can only be removed by auditor after unlock height
- No automatic score calculation from on-chain verification data
- Provider registration is permissionless (consider adding approval mechanism)

## Data Structures

### Provider Record
```clarity
{
    name: (string-ascii 50),
    registered-at: uint,
    total-verifications: uint,
    is-active: bool
}
```

### Score Record
```clarity
{
    accuracy-score: uint,
    compliance-score: uint,
    false-positive-rate: uint,
    last-updated: uint,
    is-locked: bool
}
```

### Audit Baseline
```clarity
{
    baseline-accuracy: uint,
    baseline-compliance: uint,
    baseline-false-positive: uint,
    auditor: principal,
    audit-date: uint,
    notes: (string-utf8 256)
}
```

### Score Lock
```clarity
{
    locked-by: principal,
    locked-at: uint,
    unlock-height: uint,
    reason: (string-utf8 128)
}
```

## Contributing

Contributions are welcome! Please ensure all tests pass before submitting pull requests.

## License

This project is licensed under the MIT License.

## Support

For questions, issues, or feature requests, please open an issue on the project repository.
