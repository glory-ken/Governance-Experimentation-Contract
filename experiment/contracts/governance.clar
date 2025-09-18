;; Governance Experimentation Contract
;; Enables experimental governance models with proposals, voting, and execution

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-VOTING-ENDED (err u102))
(define-constant ERR-VOTING-ACTIVE (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-PROPOSAL-EXECUTED (err u106))
(define-constant ERR-QUORUM-NOT-MET (err u107))
(define-constant ERR-INVALID-INPUT (err u108))
(define-constant MIN-VOTING-PERIOD u1440) ;; ~24 hours in blocks
(define-constant MAX-VOTING-PERIOD u20160) ;; ~2 weeks in blocks
(define-constant MAX-QUORUM u100) ;; 100%

;; Data Variables
(define-data-var proposal-counter uint u0)
(define-data-var governance-token principal 'ST1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE)
(define-data-var min-proposal-threshold uint u1000000) ;; 1 token (6 decimals)
(define-data-var quorum-percentage uint u20) ;; 20%
(define-data-var voting-period uint u2880) ;; ~48 hours

;; Data Maps
(define-map proposals 
  uint 
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-contract: (optional principal),
    function-name: (optional (string-ascii 50)),
    parameters: (optional (buff 2048)),
    votes-for: uint,
    votes-against: uint,
    start-height: uint,
    end-height: uint,
    executed: bool,
    governance-model: (string-ascii 20)
  }
)

(define-map votes 
  {proposal-id: uint, voter: principal}
  {vote: bool, weight: uint, timestamp: uint}
)

(define-map voter-weights principal uint)
(define-map governance-experiments (string-ascii 20) bool)

;; Public Functions

;; Initialize governance experiments
(define-public (enable-experiment (model (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len model) u0) ERR-INVALID-INPUT)
    (let ((validated-model model))
      (map-set governance-experiments validated-model true)
      (ok true)
    )
  )
)

;; Create a new proposal
(define-public (create-proposal 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (target-contract (optional principal))
  (function-name (optional (string-ascii 50)))
  (parameters (optional (buff 2048)))
  (governance-model (string-ascii 20))
)
  (let (
    (proposal-id (+ (var-get proposal-counter) u1))
    (proposer-balance (get-balance tx-sender))
    (voting-start (+ block-height u10))
    (voting-end (+ voting-start (var-get voting-period)))
    (validated-title title)
    (validated-description description)
    (validated-target target-contract)
    (validated-function function-name)
    (validated-params parameters)
    (validated-model governance-model)
  )
    (asserts! (>= proposer-balance (var-get min-proposal-threshold)) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> (len validated-title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len validated-description) u0) ERR-INVALID-INPUT)
    (asserts! (> (len validated-model) u0) ERR-INVALID-INPUT)
    (asserts! (default-to false (map-get? governance-experiments validated-model)) ERR-NOT-AUTHORIZED)
    
    (map-set proposals proposal-id {
      proposer: tx-sender,
      title: validated-title,
      description: validated-description,
      target-contract: validated-target,
      function-name: validated-function,
      parameters: validated-params,
      votes-for: u0,
      votes-against: u0,
      start-height: voting-start,
      end-height: voting-end,
      executed: false,
      governance-model: validated-model
    })
    
    (var-set proposal-counter proposal-id)
    (print {event: "proposal-created", proposal-id: proposal-id, proposer: tx-sender})
    (ok proposal-id)
  )
)

;; Cast vote on a proposal
(define-public (vote (proposal-id uint) (support bool))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (voter-balance (get-balance tx-sender))
    (current-height block-height)
    (validated-support support)
  )
    (asserts! (>= current-height (get start-height proposal)) ERR-VOTING-ACTIVE)
    (asserts! (<= current-height (get end-height proposal)) ERR-VOTING-ENDED)
    (asserts! (is-none (map-get? votes {proposal-id: proposal-id, voter: tx-sender})) ERR-ALREADY-VOTED)
    (asserts! (> voter-balance u0) ERR-INSUFFICIENT-BALANCE)
    
    (map-set votes {proposal-id: proposal-id, voter: tx-sender} {
      vote: validated-support,
      weight: voter-balance,
      timestamp: current-height
    })
    
    (if validated-support
      (map-set proposals proposal-id (merge proposal {votes-for: (+ (get votes-for proposal) voter-balance)}))
      (map-set proposals proposal-id (merge proposal {votes-against: (+ (get votes-against proposal) voter-balance)}))
    )
    
    (print {event: "vote-cast", proposal-id: proposal-id, voter: tx-sender, support: validated-support, weight: voter-balance})
    (ok true)
  )
)

;; Execute a proposal
(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
    (total-supply (get-total-supply))
    (required-quorum (/ (* total-supply (var-get quorum-percentage)) u100))
  )
    (asserts! (> block-height (get end-height proposal)) ERR-VOTING-ACTIVE)
    (asserts! (not (get executed proposal)) ERR-PROPOSAL-EXECUTED)
    (asserts! (>= total-votes required-quorum) ERR-QUORUM-NOT-MET)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR-NOT-AUTHORIZED)
    
    (map-set proposals proposal-id (merge proposal {executed: true}))
    (print {event: "proposal-executed", proposal-id: proposal-id})
    (ok true)
  )
)

;; Delegate voting weight
(define-public (delegate-vote (delegate principal) (weight uint))
  (let (
    (current-weight (default-to u0 (map-get? voter-weights delegate)))
    (validated-delegate delegate)
    (validated-weight weight)
  )
    (asserts! (> validated-weight u0) ERR-INVALID-INPUT)
    (asserts! (>= (get-balance tx-sender) validated-weight) ERR-INSUFFICIENT-BALANCE)
    (asserts! (not (is-eq tx-sender validated-delegate)) ERR-INVALID-INPUT)
    
    (map-set voter-weights validated-delegate (+ current-weight validated-weight))
    (print {event: "vote-delegated", delegator: tx-sender, delegate: validated-delegate, weight: validated-weight})
    (ok true)
  )
)

;; Update governance parameters (owner only)
(define-public (update-parameters (new-threshold uint) (new-quorum uint) (new-period uint))
  (let (
    (validated-threshold new-threshold)
    (validated-quorum new-quorum)
    (validated-period new-period)
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (>= validated-period MIN-VOTING-PERIOD) ERR-INVALID-INPUT)
    (asserts! (<= validated-period MAX-VOTING-PERIOD) ERR-INVALID-INPUT)
    (asserts! (<= validated-quorum MAX-QUORUM) ERR-INVALID-INPUT)
    (asserts! (> validated-threshold u0) ERR-INVALID-INPUT)
    
    (var-set min-proposal-threshold validated-threshold)
    (var-set quorum-percentage validated-quorum)
    (var-set voting-period validated-period)
    (ok true)
  )
)

;; Read-only functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes {proposal-id: proposal-id, voter: voter})
)

;; Check proposal status
(define-read-only (get-proposal-status (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal (let (
      (current-height block-height)
      (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
      (total-supply (get-total-supply))
      (required-quorum (/ (* total-supply (var-get quorum-percentage)) u100))
    )
      (ok {
        active: (and (>= current-height (get start-height proposal)) 
                     (<= current-height (get end-height proposal))),
        passed: (and (> (get votes-for proposal) (get votes-against proposal))
                     (>= total-votes required-quorum)),
        executed: (get executed proposal),
        quorum-met: (>= total-votes required-quorum)
      })
    )
    ERR-PROPOSAL-NOT-FOUND
  )
)

;; Get governance parameters
(define-read-only (get-governance-params)
  {
    proposal-threshold: (var-get min-proposal-threshold),
    quorum-percentage: (var-get quorum-percentage),
    voting-period: (var-get voting-period),
    total-proposals: (var-get proposal-counter)
  }
)

;; Helper functions
(define-read-only (get-balance (account principal))
  (+ (default-to u0 (map-get? voter-weights account)) u1000000) ;; Mock balance
)

(define-read-only (get-total-supply)
  u100000000000 ;; Mock total supply
)