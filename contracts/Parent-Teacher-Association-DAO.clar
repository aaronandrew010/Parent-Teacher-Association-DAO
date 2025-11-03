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
(define-constant ERR_NO_REWARDS_AVAILABLE (err u109))
(define-constant ERR_COOLDOWN_ACTIVE (err u110))
(define-constant REWARD_AMOUNT u1000000)
(define-constant REWARD_THRESHOLD u5)
(define-constant REWARD_COOLDOWN u1440)

(define-constant ERR_EMERGENCY_EXISTS (err u111))
(define-constant ERR_NOT_EMERGENCY_ELIGIBLE (err u112))
(define-constant ERR_INSUFFICIENT_APPROVALS (err u113))
(define-constant ERR_EMERGENCY_EXPIRED (err u114))
(define-constant EMERGENCY_DURATION u72)
(define-constant REQUIRED_APPROVALS u3)

(define-constant ERR_INVALID_DELEGATE (err u115))
(define-constant ERR_SELF_DELEGATION (err u116))
(define-constant ERR_CIRCULAR_DELEGATION (err u117))
(define-constant ERR_NO_DELEGATION (err u118))

(define-constant ERR_AMENDMENT_EXISTS (err u119))
(define-constant ERR_AMENDMENT_NOT_FOUND (err u120))
(define-constant ERR_NOT_ORIGINAL_PROPOSER (err u121))
(define-constant ERR_AMENDMENT_NOT_APPROVED (err u122))


(define-constant ERR_MILESTONE_NOT_FOUND (err u123))
(define-constant ERR_MILESTONE_COMPLETED (err u124))
(define-constant ERR_INVALID_MILESTONE_COUNT (err u125))
(define-constant ERR_INSUFFICIENT_MILESTONE_APPROVALS (err u126))
(define-constant MILESTONE_APPROVAL_THRESHOLD u2)

(define-data-var total-rewards-distributed uint u0)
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


(define-map member-activity principal
  {
    proposals-created: uint,
    votes-cast: uint,
    engagement-score: uint,
    last-reward-claimed: uint,
    total-rewards-earned: uint
  }
)

(define-public (track-proposal-activity (member principal))
  (let (
    (current-activity (default-to 
      {proposals-created: u0, votes-cast: u0, engagement-score: u0, last-reward-claimed: u0, total-rewards-earned: u0}
      (map-get? member-activity member)))
    (new-proposals (+ (get proposals-created current-activity) u1))
    (new-score (+ (get engagement-score current-activity) u2))
  )
    (ok (map-set member-activity member (merge current-activity {
      proposals-created: new-proposals,
      engagement-score: new-score
    })))
  )
)

(define-public (track-vote-activity (member principal))
  (let (
    (current-activity (default-to 
      {proposals-created: u0, votes-cast: u0, engagement-score: u0, last-reward-claimed: u0, total-rewards-earned: u0}
      (map-get? member-activity member)))
    (new-votes (+ (get votes-cast current-activity) u1))
    (new-score (+ (get engagement-score current-activity) u1))
  )
    (ok (map-set member-activity member (merge current-activity {
      votes-cast: new-votes,
      engagement-score: new-score
    })))
  )
)

(define-public (claim-engagement-reward)
  (let (
    (caller tx-sender)
    (member-info (unwrap! (map-get? members caller) ERR_NOT_MEMBER))
    (activity (unwrap! (map-get? member-activity caller) ERR_NO_REWARDS_AVAILABLE))
    (current-block stacks-block-height)
  )
    (asserts! (>= (get engagement-score activity) REWARD_THRESHOLD) ERR_NO_REWARDS_AVAILABLE)
    (asserts! (>= current-block (+ (get last-reward-claimed activity) REWARD_COOLDOWN)) ERR_COOLDOWN_ACTIVE)
    (asserts! (>= (var-get treasury-balance) REWARD_AMOUNT) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? REWARD_AMOUNT tx-sender caller)))
    (var-set treasury-balance (- (var-get treasury-balance) REWARD_AMOUNT))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) REWARD_AMOUNT))
    
    (map-set member-activity caller (merge activity {
      engagement-score: u0,
      last-reward-claimed: current-block,
      total-rewards-earned: (+ (get total-rewards-earned activity) REWARD_AMOUNT)
    }))
    
    (ok REWARD_AMOUNT)
  )
)

(define-read-only (get-member-activity (member principal))
  (map-get? member-activity member)
)

(define-read-only (get-total-rewards-distributed)
  (var-get total-rewards-distributed)
)

(define-read-only (can-claim-reward (member principal))
  (match (map-get? member-activity member)
    activity (and 
      (>= (get engagement-score activity) REWARD_THRESHOLD)
      (>= stacks-block-height (+ (get last-reward-claimed activity) REWARD_COOLDOWN)))
    false
  )
)

(define-map emergency-proposals uint
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    amount: uint,
    recipient: principal,
    proposer: principal,
    created-at: uint,
    expires-at: uint,
    parent-approvals: uint,
    teacher-approvals: uint,
    admin-approvals: uint,
    executed: bool,
    urgency-level: (string-ascii 20)
  }
)

(define-map emergency-approvals {proposal-id: uint, approver: principal}
  {
    approved: bool,
    approved-at: uint,
    member-type: (string-ascii 10)
  }
)

(define-public (create-emergency-proposal 
  (title (string-ascii 100)) 
  (description (string-ascii 500)) 
  (amount uint) 
  (recipient principal) 
  (urgency-level (string-ascii 20)))
  (let (
    (proposal-id (+ (var-get proposal-counter) u1))
    (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
    (member-type (get member-type member-info))
  )
    (asserts! (or (is-eq member-type "admin") (is-eq member-type "teacher")) ERR_NOT_EMERGENCY_ELIGIBLE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (is-none (map-get? emergency-proposals proposal-id)) ERR_EMERGENCY_EXISTS)
    
    (map-set emergency-proposals proposal-id {
      title: title,
      description: description,
      amount: amount,
      recipient: recipient,
      proposer: tx-sender,
      created-at: stacks-block-height,
      expires-at: (+ stacks-block-height EMERGENCY_DURATION),
      parent-approvals: u0,
      teacher-approvals: u0,
      admin-approvals: u0,
      executed: false,
      urgency-level: urgency-level
    })
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (approve-emergency (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? emergency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
    (member-type (get member-type member-info))
    (approval-key {proposal-id: proposal-id, approver: tx-sender})
  )
    (asserts! (< stacks-block-height (get expires-at proposal)) ERR_EMERGENCY_EXPIRED)
    (asserts! (is-none (map-get? emergency-approvals approval-key)) ERR_ALREADY_VOTED)
    (asserts! (get is-active member-info) ERR_NOT_AUTHORIZED)
    
    (map-set emergency-approvals approval-key {
      approved: true,
      approved-at: stacks-block-height,
      member-type: member-type
    })
    
    (let ((updated-proposal 
      (if (is-eq member-type "parent")
        (merge proposal {parent-approvals: (+ (get parent-approvals proposal) u1)})
        (if (is-eq member-type "teacher")
          (merge proposal {teacher-approvals: (+ (get teacher-approvals proposal) u1)})
          (merge proposal {admin-approvals: (+ (get admin-approvals proposal) u1)})))))
      (map-set emergency-proposals proposal-id updated-proposal)
      (ok true)
    )
  )
)

(define-public (execute-emergency (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? emergency-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (total-approvals (+ (+ (get parent-approvals proposal) (get teacher-approvals proposal)) (get admin-approvals proposal)))
  )
    (asserts! (< stacks-block-height (get expires-at proposal)) ERR_EMERGENCY_EXPIRED)
    (asserts! (not (get executed proposal)) ERR_NOT_AUTHORIZED)
    (asserts! (>= total-approvals REQUIRED_APPROVALS) ERR_INSUFFICIENT_APPROVALS)
    (asserts! (>= (var-get treasury-balance) (get amount proposal)) ERR_INSUFFICIENT_FUNDS)
    (asserts! (and (> (get parent-approvals proposal) u0) (> (get teacher-approvals proposal) u0)) ERR_INSUFFICIENT_APPROVALS)
    
    (try! (as-contract (stx-transfer? (get amount proposal) tx-sender (get recipient proposal))))
    (var-set treasury-balance (- (var-get treasury-balance) (get amount proposal)))
    (map-set emergency-proposals proposal-id (merge proposal {executed: true}))
    (ok (get amount proposal))
  )
)

(define-read-only (get-emergency-proposal (proposal-id uint))
  (map-get? emergency-proposals proposal-id)
)

(define-read-only (get-emergency-approval (proposal-id uint) (approver principal))
  (map-get? emergency-approvals {proposal-id: proposal-id, approver: approver})
)

(define-map delegations principal principal)

(define-public (set-delegate (delegate principal))
  (let (
    (caller tx-sender)
    (current-delegate (map-get? delegations caller))
  )
    (asserts! (is-some (map-get? members caller)) ERR_NOT_MEMBER)
    (asserts! (is-some (map-get? members delegate)) ERR_INVALID_DELEGATE)
    (asserts! (not (is-eq caller delegate)) ERR_SELF_DELEGATION)
    (asserts! (is-none (map-get? delegations delegate)) ERR_CIRCULAR_DELEGATION)
    (asserts! (get is-active (unwrap! (map-get? members delegate) ERR_INVALID_DELEGATE)) ERR_NOT_AUTHORIZED)
    
    (ok (map-set delegations caller delegate))
  )
)

(define-public (remove-delegate)
  (let ((caller tx-sender))
    (asserts! (is-some (map-get? members caller)) ERR_NOT_MEMBER)
    (asserts! (is-some (map-get? delegations caller)) ERR_NO_DELEGATION)
    (ok (map-delete delegations caller))
  )
)

(define-public (vote-with-delegation (proposal-id uint) (vote-for bool) (on-behalf-of (optional principal)))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (actual-voter (default-to tx-sender on-behalf-of))
    (delegate-check (map-get? delegations actual-voter))
    (vote-key {proposal-id: proposal-id, voter: actual-voter})
  )
    (asserts! (< stacks-block-height (get voting-end proposal)) ERR_VOTING_ENDED)
    (asserts! (is-none (map-get? votes vote-key)) ERR_ALREADY_VOTED)
    
    (if (is-some on-behalf-of)
      (begin
        (asserts! (is-eq tx-sender (unwrap! delegate-check ERR_NOT_AUTHORIZED)) ERR_NOT_AUTHORIZED)
        (asserts! (get is-active (unwrap! (map-get? members actual-voter) ERR_NOT_MEMBER)) ERR_NOT_AUTHORIZED)
      )
      (asserts! (get is-active (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER)) ERR_NOT_AUTHORIZED)
    )
    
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

(define-read-only (get-delegate (member principal))
  (map-get? delegations member)
)

(define-read-only (has-delegations (delegate principal))
  (let ((sample-check (map-get? delegations delegate)))
    (is-some sample-check)
  )
)

(define-read-only (get-voting-power (member principal))
  u1
)

(define-map amendments {proposal-id: uint, amendment-id: uint}
  {
    proposer: principal,
    new-title: (optional (string-ascii 100)),
    new-description: (optional (string-ascii 500)),
    new-amount: (optional uint),
    new-recipient: (optional principal),
    created-at: uint,
    approved: bool,
    executed: bool
  }
)

(define-map amendment-counter uint uint)

(define-public (propose-amendment 
  (proposal-id uint) 
  (new-title (optional (string-ascii 100)))
  (new-description (optional (string-ascii 500)))
  (new-amount (optional uint))
  (new-recipient (optional principal)))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
    (current-count (default-to u0 (map-get? amendment-counter proposal-id)))
    (amendment-id (+ current-count u1))
  )
    (asserts! (< stacks-block-height (get voting-end proposal)) ERR_VOTING_ENDED)
    (asserts! (get is-active member-info) ERR_NOT_AUTHORIZED)
    
    (map-set amendments {proposal-id: proposal-id, amendment-id: amendment-id} {
      proposer: tx-sender,
      new-title: new-title,
      new-description: new-description,
      new-amount: new-amount,
      new-recipient: new-recipient,
      created-at: stacks-block-height,
      approved: false,
      executed: false
    })
    (map-set amendment-counter proposal-id amendment-id)
    (ok amendment-id)
  )
)

(define-public (approve-amendment (proposal-id uint) (amendment-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (amendment (unwrap! (map-get? amendments {proposal-id: proposal-id, amendment-id: amendment-id}) ERR_AMENDMENT_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get proposer proposal)) ERR_NOT_ORIGINAL_PROPOSER)
    (asserts! (< stacks-block-height (get voting-end proposal)) ERR_VOTING_ENDED)
    (map-set amendments {proposal-id: proposal-id, amendment-id: amendment-id} (merge amendment {approved: true}))
    (ok true)
  )
)

(define-public (execute-amendment (proposal-id uint) (amendment-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (amendment (unwrap! (map-get? amendments {proposal-id: proposal-id, amendment-id: amendment-id}) ERR_AMENDMENT_NOT_FOUND))
  )
    (asserts! (get approved amendment) ERR_AMENDMENT_NOT_APPROVED)
    (asserts! (not (get executed amendment)) ERR_NOT_AUTHORIZED)
    (asserts! (< stacks-block-height (get voting-end proposal)) ERR_VOTING_ENDED)
    
    (map-set proposals proposal-id (merge proposal {
      title: (default-to (get title proposal) (get new-title amendment)),
      description: (default-to (get description proposal) (get new-description amendment)),
      amount: (default-to (get amount proposal) (get new-amount amendment)),
      recipient: (default-to (get recipient proposal) (get new-recipient amendment))
    }))
    (map-set amendments {proposal-id: proposal-id, amendment-id: amendment-id} (merge amendment {executed: true}))
    (ok true)
  )
)

(define-read-only (get-amendment (proposal-id uint) (amendment-id uint))
  (map-get? amendments {proposal-id: proposal-id, amendment-id: amendment-id})
)

(define-map milestone-proposals uint
  {
    base-proposal-id: uint,
    total-milestones: uint,
    amount-per-milestone: uint,
    milestones-completed: uint,
    total-released: uint,
    proposer: principal,
    recipient: principal,
    active: bool
  }
)

(define-map milestone-completion {milestone-proposal-id: uint, milestone-number: uint}
  {
    completed: bool,
    completion-block: uint,
    verifier-approvals: uint,
    funds-released: bool,
    description: (string-ascii 200)
  }
)

(define-map milestone-verifications {milestone-proposal-id: uint, milestone-number: uint, verifier: principal}
  {
    verified: bool,
    verified-at: uint
  }
)

(define-public (create-milestone-proposal (base-proposal-id uint) (total-milestones uint) (description (string-ascii 200)))
  (let (
    (proposal (unwrap! (map-get? proposals base-proposal-id) ERR_PROPOSAL_NOT_FOUND))
    (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
    (amount-per-milestone (/ (get amount proposal) total-milestones))
  )
    (asserts! (is-eq (get proposer proposal) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (and (> total-milestones u0) (<= total-milestones u10)) ERR_INVALID_MILESTONE_COUNT)
    (asserts! (not (get executed proposal)) ERR_NOT_AUTHORIZED)
    
    (map-set milestone-proposals base-proposal-id {
      base-proposal-id: base-proposal-id,
      total-milestones: total-milestones,
      amount-per-milestone: amount-per-milestone,
      milestones-completed: u0,
      total-released: u0,
      proposer: tx-sender,
      recipient: (get recipient proposal),
      active: true
    })
    (ok base-proposal-id)
  )
)

(define-public (verify-milestone-completion (milestone-proposal-id uint) (milestone-number uint))
  (let (
    (milestone-plan (unwrap! (map-get? milestone-proposals milestone-proposal-id) ERR_MILESTONE_NOT_FOUND))
    (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
    (member-type (get member-type member-info))
    (verification-key {milestone-proposal-id: milestone-proposal-id, milestone-number: milestone-number, verifier: tx-sender})
    (milestone-key {milestone-proposal-id: milestone-proposal-id, milestone-number: milestone-number})
    (current-milestone (default-to 
      {completed: false, completion-block: u0, verifier-approvals: u0, funds-released: false, description: ""}
      (map-get? milestone-completion milestone-key)))
  )
    (asserts! (get is-active member-info) ERR_NOT_AUTHORIZED)
    (asserts! (or (is-eq member-type "admin") (is-eq member-type "teacher")) ERR_NOT_AUTHORIZED)
    (asserts! (is-none (map-get? milestone-verifications verification-key)) ERR_ALREADY_VOTED)
    (asserts! (not (get funds-released current-milestone)) ERR_MILESTONE_COMPLETED)
    
    (map-set milestone-verifications verification-key {verified: true, verified-at: stacks-block-height})
    (map-set milestone-completion milestone-key 
      (merge current-milestone {verifier-approvals: (+ (get verifier-approvals current-milestone) u1)}))
    (ok true)
  )
)

(define-public (release-milestone-funds (milestone-proposal-id uint) (milestone-number uint))
  (let (
    (milestone-plan (unwrap! (map-get? milestone-proposals milestone-proposal-id) ERR_MILESTONE_NOT_FOUND))
    (milestone-key {milestone-proposal-id: milestone-proposal-id, milestone-number: milestone-number})
    (milestone-data (unwrap! (map-get? milestone-completion milestone-key) ERR_MILESTONE_NOT_FOUND))
    (release-amount (get amount-per-milestone milestone-plan))
  )
    (asserts! (>= (get verifier-approvals milestone-data) MILESTONE_APPROVAL_THRESHOLD) ERR_INSUFFICIENT_MILESTONE_APPROVALS)
    (asserts! (not (get funds-released milestone-data)) ERR_MILESTONE_COMPLETED)
    (asserts! (>= (var-get treasury-balance) release-amount) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? release-amount tx-sender (get recipient milestone-plan))))
    (var-set treasury-balance (- (var-get treasury-balance) release-amount))
    (map-set milestone-completion milestone-key (merge milestone-data {funds-released: true, completed: true, completion-block: stacks-block-height}))
    (map-set milestone-proposals milestone-proposal-id 
      (merge milestone-plan {
        milestones-completed: (+ (get milestones-completed milestone-plan) u1),
        total-released: (+ (get total-released milestone-plan) release-amount)
      }))
    (ok release-amount)
  )
)

(define-read-only (get-milestone-proposal (proposal-id uint))
  (map-get? milestone-proposals proposal-id)
)

(define-read-only (get-milestone-status (milestone-proposal-id uint) (milestone-number uint))
  (map-get? milestone-completion {milestone-proposal-id: milestone-proposal-id, milestone-number: milestone-number})
)

(define-read-only (has-verified-milestone (milestone-proposal-id uint) (milestone-number uint) (verifier principal))
  (map-get? milestone-verifications {milestone-proposal-id: milestone-proposal-id, milestone-number: milestone-number, verifier: verifier})
)