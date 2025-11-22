;; title: PhilanthropyDAO
;; version: 1.0.0
;; summary: Philanthropic governance contract for charitable fund allocation
;; description: Enables donor-weighted voting for charitable proposals with impact measurement oracles for transparent giving

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-proposal-expired (err u105))
(define-constant err-proposal-not-active (err u106))
(define-constant err-already-voted (err u107))
(define-constant err-insufficient-funds (err u108))
(define-constant err-invalid-oracle (err u109))
(define-constant err-impact-already-reported (err u110))

;; Proposal states
(define-constant proposal-state-active u1)
(define-constant proposal-state-passed u2)
(define-constant proposal-state-rejected u3)
(define-constant proposal-state-executed u4)

;; Voting quorum (50% of total donations)
(define-constant voting-quorum u50)

;; data vars
;;
(define-data-var proposal-counter uint u0)
(define-data-var total-donations uint u0)
(define-data-var total-distributed uint u0)

;; data maps
;;

;; Track donor contributions (donor -> amount)
(define-map donors principal uint)

;; Proposals for charitable fund allocation
(define-map proposals
    uint
    {
        proposer: principal,
        recipient: principal,
        amount: uint,
        title: (string-ascii 100),
        description: (string-ascii 500),
        votes-for: uint,
        votes-against: uint,
        state: uint,
        created-at: uint,
        expires-at: uint
    }
)

;; Track who voted on which proposal (proposal-id -> voter -> voted)
(define-map votes {proposal-id: uint, voter: principal} bool)

;; Authorized impact measurement oracles
(define-map authorized-oracles principal bool)

;; Impact reports for executed proposals
(define-map impact-reports
    uint
    {
        oracle: principal,
        impact-score: uint,
        report: (string-ascii 500),
        reported-at: uint
    }
)

;; public functions
;;

;; Donate to the DAO treasury
(define-public (donate (amount uint))
    (let
        (
            (current-donations (default-to u0 (map-get? donors tx-sender)))
        )
        (asserts! (> amount u0) err-invalid-amount)
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (map-set donors tx-sender (+ current-donations amount))
        (var-set total-donations (+ (var-get total-donations) amount))
        (ok true)
    )
)

;; Create a new charitable proposal
(define-public (create-proposal
    (recipient principal)
    (amount uint)
    (title (string-ascii 100))
    (description (string-ascii 500))
    (duration uint))
    (let
        (
            (proposal-id (+ (var-get proposal-counter) u1))
            (donor-balance (default-to u0 (map-get? donors tx-sender)))
        )
        (asserts! (> donor-balance u0) err-unauthorized)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (<= amount (- (var-get total-donations) (var-get total-distributed))) err-insufficient-funds)

        (map-set proposals proposal-id
            {
                proposer: tx-sender,
                recipient: recipient,
                amount: amount,
                title: title,
                description: description,
                votes-for: u0,
                votes-against: u0,
                state: proposal-state-active,
                created-at: stacks-block-height,
                expires-at: (+ stacks-block-height duration)
            }
        )
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Vote on a proposal with donor-weighted voting
(define-public (vote (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
            (voter-weight (default-to u0 (map-get? donors tx-sender)))
            (already-voted (default-to false (map-get? votes {proposal-id: proposal-id, voter: tx-sender})))
        )
        (asserts! (> voter-weight u0) err-unauthorized)
        (asserts! (not already-voted) err-already-voted)
        (asserts! (is-eq (get state proposal) proposal-state-active) err-proposal-not-active)
        (asserts! (< stacks-block-height (get expires-at proposal)) err-proposal-expired)

        (map-set votes {proposal-id: proposal-id, voter: tx-sender} true)

        (if vote-for
            (map-set proposals proposal-id
                (merge proposal {votes-for: (+ (get votes-for proposal) voter-weight)})
            )
            (map-set proposals proposal-id
                (merge proposal {votes-against: (+ (get votes-against proposal) voter-weight)})
            )
        )
        (ok true)
    )
)

;; Finalize voting and execute proposal if passed
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (quorum-threshold (/ (* (var-get total-donations) voting-quorum) u100))
            (proposal-passed (> (get votes-for proposal) (get votes-against proposal)))
        )
        (asserts! (is-eq (get state proposal) proposal-state-active) err-proposal-not-active)
        (asserts! (>= stacks-block-height (get expires-at proposal)) err-proposal-expired)
        (asserts! (>= total-votes quorum-threshold) err-insufficient-funds)

        (if proposal-passed
            (begin
                (try! (as-contract (stx-transfer? (get amount proposal) tx-sender (get recipient proposal))))
                (var-set total-distributed (+ (var-get total-distributed) (get amount proposal)))
                (map-set proposals proposal-id (merge proposal {state: proposal-state-executed}))
                (ok true)
            )
            (begin
                (map-set proposals proposal-id (merge proposal {state: proposal-state-rejected}))
                (ok false)
            )
        )
    )
)

;; Add an authorized impact measurement oracle (owner only)
(define-public (add-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-oracles oracle true)
        (ok true)
    )
)

;; Remove an authorized oracle (owner only)
(define-public (remove-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-delete authorized-oracles oracle)
        (ok true)
    )
)

;; Submit impact report for an executed proposal (oracle only)
(define-public (submit-impact-report
    (proposal-id uint)
    (impact-score uint)
    (report (string-ascii 500)))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-not-found))
            (is-authorized (default-to false (map-get? authorized-oracles tx-sender)))
            (existing-report (map-get? impact-reports proposal-id))
        )
        (asserts! is-authorized err-invalid-oracle)
        (asserts! (is-eq (get state proposal) proposal-state-executed) err-proposal-not-active)
        (asserts! (is-none existing-report) err-impact-already-reported)

        (map-set impact-reports proposal-id
            {
                oracle: tx-sender,
                impact-score: impact-score,
                report: report,
                reported-at: stacks-block-height
            }
        )
        (ok true)
    )
)

;; read only functions
;;

;; Get donor's total contribution
(define-read-only (get-donor-balance (donor principal))
    (ok (default-to u0 (map-get? donors donor)))
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (ok (map-get? proposals proposal-id))
)

;; Get impact report for a proposal
(define-read-only (get-impact-report (proposal-id uint))
    (ok (map-get? impact-reports proposal-id))
)

;; Check if address is authorized oracle
(define-read-only (is-authorized-oracle (oracle principal))
    (ok (default-to false (map-get? authorized-oracles oracle)))
)

;; Check if voter has voted on proposal
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (ok (default-to false (map-get? votes {proposal-id: proposal-id, voter: voter})))
)

;; Get total donations to DAO
(define-read-only (get-total-donations)
    (ok (var-get total-donations))
)

;; Get total distributed funds
(define-read-only (get-total-distributed)
    (ok (var-get total-distributed))
)

;; Get available treasury balance
(define-read-only (get-available-balance)
    (ok (- (var-get total-donations) (var-get total-distributed)))
)

;; Get current proposal counter
(define-read-only (get-proposal-counter)
    (ok (var-get proposal-counter))
)

;; Calculate voting power for an address
(define-read-only (get-voting-power (voter principal))
    (ok (default-to u0 (map-get? donors voter)))
)

;; Check if proposal has reached quorum
(define-read-only (has-quorum (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
                (quorum-threshold (/ (* (var-get total-donations) voting-quorum) u100))
            )
            (ok (>= total-votes quorum-threshold))
        )
        err-not-found
    )
)

;; private functions
;;
