(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ALREADY_MEMBER (err u101))
(define-constant ERR_NOT_MEMBER (err u102))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u103))
(define-constant ERR_VOTING_ENDED (err u104))
(define-constant ERR_VOTING_ACTIVE (err u105))
(define-constant ERR_ALREADY_VOTED (err u106))
(define-constant ERR_INSUFFICIENT_FUNDS (err u107))
(define-constant ERR_INVALID_AMOUNT (err u108))

(define-data-var proposal-counter uint u0)
(define-data-var treasury-balance uint u0)

(define-map members principal 
  {
    member-type: (string-ascii 10),
    joined-at: uint,
    is-active: bool
  }
)

(define-map proposals uint
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    amount: uint,
    recipient: principal,
    proposer: principal,
    created-at: uint,
    voting-end: uint,
    votes-for: uint,
    votes-against: uint,
    executed: bool,
    proposal-type: (string-ascii 20)
  }
)

(define-map votes {proposal-id: uint, voter: principal}
  {
    vote: bool,
    voted-at: uint
  }
)

(define-map budget-categories (string-ascii 50) uint)

(define-public (join-as-parent)
  (let ((caller tx-sender))
    (asserts! (is-none (map-get? members caller)) ERR_ALREADY_MEMBER)
    (ok (map-set members caller {
      member-type: "parent",
      joined-at: stacks-block-height,
      is-active: true
    }))
  )
)

(define-public (join-as-teacher)
  (let ((caller tx-sender))
    (asserts! (is-none (map-get? members caller)) ERR_ALREADY_MEMBER)
    (ok (map-set members caller {
      member-type: "teacher",
      joined-at: stacks-block-height,
      is-active: true
    }))
  )
)

(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (ok (map-set members new-admin {
      member-type: "admin",
      joined-at: stacks-block-height,
      is-active: true
    }))
  )
)

(define-public (contribute-to-treasury (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (is-some (map-get? members tx-sender)) ERR_NOT_MEMBER)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    (ok amount)
  )
)

(define-public (create-budget-proposal (title (string-ascii 100)) (description (string-ascii 500)) (amount uint) (recipient principal) (category (string-ascii 50)))
  (let (
    (proposal-id (+ (var-get proposal-counter) u1))
    (member-info (map-get? members tx-sender))
  )
    (asserts! (is-some member-info) ERR_NOT_MEMBER)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (map-set proposals proposal-id {
      title: title,
      description: description,
      amount: amount,
      recipient: recipient,
      proposer: tx-sender,
      created-at: stacks-block-height,
      voting-end: (+ stacks-block-height u144),
      votes-for: u0,
      votes-against: u0,
      executed: false,
      proposal-type: "budget"
    })
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (create-policy-proposal (title (string-ascii 100)) (description (string-ascii 500)))
  (let (
    (proposal-id (+ (var-get proposal-counter) u1))
    (member-info (map-get? members tx-sender))
  )
    (asserts! (is-some member-info) ERR_NOT_MEMBER)
    (map-set proposals proposal-id {
      title: title,
      description: description,
      amount: u0,
      recipient: tx-sender,
      proposer: tx-sender,
      created-at: stacks-block-height,
      voting-end: (+ stacks-block-height u144),
      votes-for: u0,
      votes-against: u0,
      executed: false,
      proposal-type: "policy"
    })
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
    (vote-key {proposal-id: proposal-id, voter: tx-sender})
  )
    (asserts! (< stacks-block-height (get voting-end proposal)) ERR_VOTING_ENDED)
    (asserts! (is-none (map-get? votes vote-key)) ERR_ALREADY_VOTED)
    (asserts! (get is-active member-info) ERR_NOT_AUTHORIZED)
    
    (map-set votes vote-key {
      vote: vote-for,
      voted-at: stacks-block-height
    })
    
    (if vote-for
      (map-set proposals proposal-id (merge proposal {votes-for: (+ (get votes-for proposal) u1)}))
      (map-set proposals proposal-id (merge proposal {votes-against: (+ (get votes-against proposal) u1)}))
    )
    (ok vote-for)
  )
)

(define-public (execute-budget-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
  )
    (asserts! (>= stacks-block-height (get voting-end proposal)) ERR_VOTING_ACTIVE)
    (asserts! (not (get executed proposal)) ERR_NOT_AUTHORIZED)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get proposal-type proposal) "budget") ERR_NOT_AUTHORIZED)
    (asserts! (>= (var-get treasury-balance) (get amount proposal)) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? (get amount proposal) tx-sender (get recipient proposal))))
    (var-set treasury-balance (- (var-get treasury-balance) (get amount proposal)))
    (map-set proposals proposal-id (merge proposal {executed: true}))
    (ok (get amount proposal))
  )
)

(define-public (execute-policy-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
  )
    (asserts! (>= stacks-block-height (get voting-end proposal)) ERR_VOTING_ACTIVE)
    (asserts! (not (get executed proposal)) ERR_NOT_AUTHORIZED)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get proposal-type proposal) "policy") ERR_NOT_AUTHORIZED)
    
    (map-set proposals proposal-id (merge proposal {executed: true}))
    (ok true)
  )
)

(define-public (set-budget-category (category (string-ascii 50)) (allocated-amount uint))
  (let ((member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER)))
    (asserts! (is-eq (get member-type member-info) "admin") ERR_NOT_AUTHORIZED)
    (ok (map-set budget-categories category allocated-amount))
  )
)

(define-read-only (get-member-info (member principal))
  (map-get? members member)
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes {proposal-id: proposal-id, voter: voter})
)

(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

(define-read-only (get-proposal-count)
  (var-get proposal-counter)
)

(define-read-only (get-budget-category (category (string-ascii 50)))
  (map-get? budget-categories category)
)

(define-read-only (is-member (address principal))
  (is-some (map-get? members address))
)

(define-read-only (get-proposal-status (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal (let (
      (voting-ended (>= stacks-block-height (get voting-end proposal)))
      (votes-for (get votes-for proposal))
      (votes-against (get votes-against proposal))
      (executed (get executed proposal))
    )
    (some {
      voting-ended: voting-ended,
      passed: (> votes-for votes-against),
      executed: executed,
      votes-for: votes-for,
      votes-against: votes-against
    }))
    none
  )
)
