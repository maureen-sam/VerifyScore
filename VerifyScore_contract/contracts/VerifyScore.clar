;; VerifyScore - KYC Provider Reputation Contract
;; Measures verification accuracy, regulatory compliance, and false positive rates
;; with audited baseline comparisons and score locking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-score (err u104))
(define-constant err-score-locked (err u105))
(define-constant err-invalid-input (err u106))
(define-constant err-auditor-only (err u107))

;; Score bounds (0-10000 representing 0.00% to 100.00%)
(define-constant min-score u0)
(define-constant max-score u10000)

;; Data Variables
(define-data-var auditor-principal principal contract-owner)

;; Data Maps

;; KYC Provider registry
(define-map providers
    principal
    {
        name: (string-ascii 50),
        registered-at: uint,
        total-verifications: uint,
        is-active: bool
    }
)

;; Provider reputation scores
(define-map provider-scores
    principal
    {
        accuracy-score: uint,           ;; Verification accuracy (0-10000)
        compliance-score: uint,         ;; Regulatory compliance (0-10000)
        false-positive-rate: uint,      ;; False positive rate (0-10000, lower is better)
        last-updated: uint,
        is-locked: bool
    }
)

;; Audited baseline comparisons
(define-map audit-baselines
    { provider: principal, audit-id: uint }
    {
        baseline-accuracy: uint,
        baseline-compliance: uint,
        baseline-false-positive: uint,
        auditor: principal,
        audit-date: uint,
        notes: (string-utf8 256)
    }
)

;; Track audit IDs per provider
(define-map provider-audit-count
    principal
    uint
)

;; Score lock information
(define-map score-locks
    principal
    {
        locked-by: principal,
        locked-at: uint,
        unlock-height: uint,
        reason: (string-utf8 128)
    }
)

;; Read-only functions

(define-read-only (get-provider (provider principal))
    (map-get? providers provider)
)

(define-read-only (get-provider-scores (provider principal))
    (map-get? provider-scores provider)
)

(define-read-only (get-audit-baseline (provider principal) (audit-id uint))
    (map-get? audit-baselines { provider: provider, audit-id: audit-id })
)

(define-read-only (get-provider-audit-count (provider principal))
    (default-to u0 (map-get? provider-audit-count provider))
)

(define-read-only (get-score-lock (provider principal))
    (map-get? score-locks provider)
)

(define-read-only (is-score-locked (provider principal))
    (match (map-get? provider-scores provider)
        score-data (get is-locked score-data)
        false
    )
)

(define-read-only (get-auditor)
    (ok (var-get auditor-principal))
)

(define-read-only (calculate-overall-score (provider principal))
    (match (map-get? provider-scores provider)
        score-data
        (let
            (
                (accuracy (get accuracy-score score-data))
                (compliance (get compliance-score score-data))
                (false-pos (get false-positive-rate score-data))
                ;; Overall score: 40% accuracy + 40% compliance + 20% inverse false-positive
                (weighted-score (+
                    (/ (* accuracy u40) u100)
                    (+ (/ (* compliance u40) u100)
                       (/ (* (- max-score false-pos) u20) u100))
                ))
            )
            (ok weighted-score)
        )
        err-not-found
    )
)

(define-read-only (compare-to-baseline (provider principal) (audit-id uint))
    (match (map-get? provider-scores provider)
        current-scores
        (match (map-get? audit-baselines { provider: provider, audit-id: audit-id })
            baseline
            (ok {
                accuracy-delta: (if (>= (get accuracy-score current-scores) (get baseline-accuracy baseline))
                    (- (get accuracy-score current-scores) (get baseline-accuracy baseline))
                    (- (get baseline-accuracy baseline) (get accuracy-score current-scores))),
                compliance-delta: (if (>= (get compliance-score current-scores) (get baseline-compliance baseline))
                    (- (get compliance-score current-scores) (get baseline-compliance baseline))
                    (- (get baseline-compliance baseline) (get compliance-score current-scores))),
                false-positive-delta: (if (>= (get false-positive-rate current-scores) (get baseline-false-positive baseline))
                    (- (get false-positive-rate current-scores) (get baseline-false-positive baseline))
                    (- (get baseline-false-positive baseline) (get false-positive-rate current-scores))),
                improvement: (and
                    (>= (get accuracy-score current-scores) (get baseline-accuracy baseline))
                    (and (>= (get compliance-score current-scores) (get baseline-compliance baseline))
                         (<= (get false-positive-rate current-scores) (get baseline-false-positive baseline))))
            })
            err-not-found
        )
        err-not-found
    )
)

;; Private functions

(define-private (is-valid-score (score uint))
    (and (>= score min-score) (<= score max-score))
)

;; Public functions

;; Register a new KYC provider
(define-public (register-provider (name (string-ascii 50)))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-none (map-get? providers caller)) err-already-exists)
        (asserts! (> (len name) u0) err-invalid-input)

        (map-set providers
            caller
            {
                name: name,
                registered-at: stacks-block-height,
                total-verifications: u0,
                is-active: true
            }
        )

        ;; Initialize scores at 0
        (map-set provider-scores
            caller
            {
                accuracy-score: u0,
                compliance-score: u0,
                false-positive-rate: u0,
                last-updated: stacks-block-height,
                is-locked: false
            }
        )

        (ok true)
    )
)

;; Update provider scores (only by auditor)
(define-public (update-provider-scores
    (provider principal)
    (accuracy uint)
    (compliance uint)
    (false-positive uint))
    (let
        (
            (caller tx-sender)
        )
        ;; Verify caller is the auditor
        (asserts! (is-eq caller (var-get auditor-principal)) err-auditor-only)

        ;; Verify provider exists
        (asserts! (is-some (map-get? providers provider)) err-not-found)

        ;; Verify scores are not locked
        (asserts! (not (is-score-locked provider)) err-score-locked)

        ;; Validate score ranges
        (asserts! (is-valid-score accuracy) err-invalid-score)
        (asserts! (is-valid-score compliance) err-invalid-score)
        (asserts! (is-valid-score false-positive) err-invalid-score)

        ;; Update scores
        (map-set provider-scores
            provider
            {
                accuracy-score: accuracy,
                compliance-score: compliance,
                false-positive-rate: false-positive,
                last-updated: stacks-block-height,
                is-locked: false
            }
        )

        (ok true)
    )
)

;; Record an audited baseline
(define-public (record-audit-baseline
    (provider principal)
    (baseline-accuracy uint)
    (baseline-compliance uint)
    (baseline-false-positive uint)
    (notes (string-utf8 256)))
    (let
        (
            (caller tx-sender)
            (current-audit-count (get-provider-audit-count provider))
            (new-audit-id (+ current-audit-count u1))
        )
        ;; Verify caller is the auditor
        (asserts! (is-eq caller (var-get auditor-principal)) err-auditor-only)

        ;; Verify provider exists
        (asserts! (is-some (map-get? providers provider)) err-not-found)

        ;; Validate baseline scores
        (asserts! (is-valid-score baseline-accuracy) err-invalid-score)
        (asserts! (is-valid-score baseline-compliance) err-invalid-score)
        (asserts! (is-valid-score baseline-false-positive) err-invalid-score)

        ;; Record baseline
        (map-set audit-baselines
            { provider: provider, audit-id: new-audit-id }
            {
                baseline-accuracy: baseline-accuracy,
                baseline-compliance: baseline-compliance,
                baseline-false-positive: baseline-false-positive,
                auditor: caller,
                audit-date: stacks-block-height,
                notes: notes
            }
        )

        ;; Update audit count
        (map-set provider-audit-count provider new-audit-id)

        (ok new-audit-id)
    )
)

;; Lock provider scores
(define-public (lock-scores
    (provider principal)
    (unlock-height uint)
    (reason (string-utf8 128)))
    (let
        (
            (caller tx-sender)
        )
        ;; Only auditor can lock scores
        (asserts! (is-eq caller (var-get auditor-principal)) err-auditor-only)

        ;; Verify provider exists
        (asserts! (is-some (map-get? providers provider)) err-not-found)

        ;; Verify unlock height is in the future
        (asserts! (> unlock-height stacks-block-height) err-invalid-input)

        ;; Update score lock status
        (match (map-get? provider-scores provider)
            score-data
            (begin
                (map-set provider-scores
                    provider
                    (merge score-data { is-locked: true })
                )
                (map-set score-locks
                    provider
                    {
                        locked-by: caller,
                        locked-at: stacks-block-height,
                        unlock-height: unlock-height,
                        reason: reason
                    }
                )
                (ok true)
            )
            err-not-found
        )
    )
)

;; Unlock provider scores
(define-public (unlock-scores (provider principal))
    (let
        (
            (caller tx-sender)
        )
        ;; Only auditor can unlock scores
        (asserts! (is-eq caller (var-get auditor-principal)) err-auditor-only)

        ;; Verify provider exists and scores are locked
        (asserts! (is-score-locked provider) err-not-found)

        ;; Check if unlock height has been reached
        (match (map-get? score-locks provider)
            lock-data
            (begin
                (asserts! (>= stacks-block-height (get unlock-height lock-data)) err-score-locked)

                ;; Update score lock status
                (match (map-get? provider-scores provider)
                    score-data
                    (begin
                        (map-set provider-scores
                            provider
                            (merge score-data { is-locked: false })
                        )
                        (map-delete score-locks provider)
                        (ok true)
                    )
                    err-not-found
                )
            )
            err-not-found
        )
    )
)

;; Increment verification count
(define-public (record-verification (provider principal))
    (let
        (
            (caller tx-sender)
        )
        ;; Only the provider themselves can record verifications
        (asserts! (is-eq caller provider) err-unauthorized)

        ;; Update verification count
        (match (map-get? providers provider)
            provider-data
            (begin
                (map-set providers
                    provider
                    (merge provider-data
                        { total-verifications: (+ (get total-verifications provider-data) u1) }
                    )
                )
                (ok true)
            )
            err-not-found
        )
    )
)

;; Set auditor (only contract owner)
(define-public (set-auditor (new-auditor principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set auditor-principal new-auditor)
        (ok true)
    )
)

;; Deactivate provider (only contract owner)
(define-public (deactivate-provider (provider principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        (match (map-get? providers provider)
            provider-data
            (begin
                (map-set providers
                    provider
                    (merge provider-data { is-active: false })
                )
                (ok true)
            )
            err-not-found
        )
    )
)

;; Reactivate provider (only contract owner)
(define-public (reactivate-provider (provider principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)

        (match (map-get? providers provider)
            provider-data
            (begin
                (map-set providers
                    provider
                    (merge provider-data { is-active: true })
                )
                (ok true)
            )
            err-not-found
        )
    )
)
