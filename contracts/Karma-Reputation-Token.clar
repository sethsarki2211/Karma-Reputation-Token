(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-verifier (err u101))
(define-constant err-already-verified (err u102))
(define-constant err-invalid-action (err u103))
(define-constant err-insufficient-karma (err u104))
(define-constant err-user-not-found (err u105))

(define-fungible-token karma-token)

(define-constant err-invalid-stake-amount (err u109))
(define-constant err-stake-not-found (err u110))
(define-constant err-stake-locked (err u111))
(define-constant err-insufficient-pool-funds (err u112))

(define-constant err-invalid-delegation (err u113))
(define-constant err-self-delegation (err u114))
(define-constant err-delegation-not-found (err u115))
(define-constant err-delegation-expired (err u116))

(define-constant err-bounty-not-found (err u117))
(define-constant err-bounty-closed (err u118))
(define-constant err-not-bounty-creator (err u119))
(define-constant err-claim-not-found (err u120))
(define-constant err-invalid-bounty (err u121))

(define-data-var bounty-id-nonce uint u0)
(define-data-var claim-id-nonce uint u0)

(define-data-var delegation-id-nonce uint u0)

(define-data-var stake-id-nonce uint u0)
(define-data-var rewards-pool-balance uint u0)
(define-data-var total-staked uint u0)

(define-data-var verifiers (list 50 principal) (list))
(define-data-var total-actions uint u0)
(define-data-var action-id-nonce uint u0)

(define-map user-profiles
  { user: principal }
  {
    karma-balance: uint,
    total-earned: uint,
    reputation-score: uint,
    actions-verified: uint,
    last-activity: uint
  }
)

(define-map pending-actions
  { action-id: uint }
  {
    user: principal,
    action-type: (string-ascii 50),
    description: (string-ascii 200),
    karma-reward: uint,
    verifier: (optional principal),
    verified: bool,
    timestamp: uint
  }
)

(define-map action-types
  { action-name: (string-ascii 50) }
  { karma-reward: uint, required-verifications: uint }
)

(define-read-only (get-user-profile (user principal))
  (default-to
    { karma-balance: u0, total-earned: u0, reputation-score: u0, actions-verified: u0, last-activity: u0 }
    (map-get? user-profiles { user: user })
  )
)

(define-read-only (get-action-details (action-id uint))
  (map-get? pending-actions { action-id: action-id })
)

(define-read-only (get-action-type-reward (action-name (string-ascii 50)))
  (map-get? action-types { action-name: action-name })
)

(define-read-only (get-karma-balance (user principal))
  (ft-get-balance karma-token user)
)

(define-read-only (get-total-supply)
  (ft-get-supply karma-token)
)

(define-read-only (get-verifiers)
  (var-get verifiers)
)

(define-read-only (is-verifier (user principal))
  (is-some (index-of (var-get verifiers) user))
)

(define-read-only (calculate-reputation-score (user principal))
  (let ((profile (get-user-profile user)))
    (let ((karma (get karma-balance profile))
          (actions (get actions-verified profile)))
      (if (> actions u0)
        (/ (* karma u100) (+ actions u1))
        karma
      )
    )
  )
)

(define-private (update-user-activity (user principal))
  (let ((current-profile (get-user-profile user)))
    (map-set user-profiles
      { user: user }
      (merge current-profile { last-activity: stacks-block-height })
    )
  )
)

(define-public (initialize-action-types)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set action-types { action-name: "code-review" } { karma-reward: u50, required-verifications: u1 })
    (map-set action-types { action-name: "bug-report" } { karma-reward: u30, required-verifications: u1 })
    (map-set action-types { action-name: "documentation" } { karma-reward: u40, required-verifications: u1 })
    (map-set action-types { action-name: "mentoring" } { karma-reward: u80, required-verifications: u2 })
    (map-set action-types { action-name: "community-help" } { karma-reward: u25, required-verifications: u1 })
    (ok true)
  )
)

(define-public (add-verifier (new-verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let ((current-verifiers (var-get verifiers)))
      (asserts! (< (len current-verifiers) u50) (err u106))
      (var-set verifiers (unwrap! (as-max-len? (append current-verifiers new-verifier) u50) (err u107)))
      (ok true)
    )
  )
)

(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let ((current-verifiers (var-get verifiers)))
      (var-set verifiers (filter is-not-target current-verifiers))
      (ok true)
    )
  )
)

(define-private (is-not-target (item principal))
  (not (is-eq item tx-sender))
)

(define-public (submit-action (action-type (string-ascii 50)) (description (string-ascii 200)))
  (let ((action-reward (get-action-type-reward action-type))
        (new-action-id (+ (var-get action-id-nonce) u1)))
    (asserts! (is-some action-reward) err-invalid-action)
    (map-set pending-actions
      { action-id: new-action-id }
      {
        user: tx-sender,
        action-type: action-type,
        description: description,
        karma-reward: (get karma-reward (unwrap-panic action-reward)),
        verifier: none,
        verified: false,
        timestamp: stacks-block-height
      }
    )
    (var-set action-id-nonce new-action-id)
    (update-user-activity tx-sender)
    (ok new-action-id)
  )
)

(define-public (verify-action (action-id uint))
  (let ((action (unwrap! (get-action-details action-id) err-invalid-action)))
    (asserts! (is-verifier tx-sender) err-not-verifier)
    (asserts! (not (get verified action)) err-already-verified)
    (asserts! (not (is-eq tx-sender (get user action))) (err u108))
    
    (map-set pending-actions
      { action-id: action-id }
      (merge action { verified: true, verifier: (some tx-sender) })
    )
    
    (let ((user (get user action))
          (reward (get karma-reward action))
          (current-profile (get-user-profile user)))
      (try! (ft-mint? karma-token reward user))
      (map-set user-profiles
        { user: user }
        {
          karma-balance: (+ (get karma-balance current-profile) reward),
          total-earned: (+ (get total-earned current-profile) reward),
          reputation-score: (calculate-reputation-score user),
          actions-verified: (+ (get actions-verified current-profile) u1),
          last-activity: (get last-activity current-profile)
        }
      )
      (var-set total-actions (+ (var-get total-actions) u1))
      (update-user-activity user)
      (ok true)
    )
  )
)

(define-public (spend-karma (amount uint) (recipient principal))
  (begin
    (asserts! (>= (ft-get-balance karma-token tx-sender) amount) err-insufficient-karma)
    (try! (ft-transfer? karma-token amount tx-sender recipient))
    (update-user-activity tx-sender)
    (update-user-activity recipient)
    (ok true)
  )
)

(define-public (burn-karma (amount uint))
  (begin
    (asserts! (>= (ft-get-balance karma-token tx-sender) amount) err-insufficient-karma)
    (try! (ft-burn? karma-token amount tx-sender))
    (update-user-activity tx-sender)
    (ok true)
  )
)

(define-read-only (get-leaderboard-data (user principal))
  (let ((profile (get-user-profile user)))
    {
      user: user,
      karma-balance: (get karma-balance profile),
      reputation-score: (calculate-reputation-score user),
      actions-verified: (get actions-verified profile)
    }
  )
)

(define-read-only (get-contract-stats)
  {
    total-actions: (var-get total-actions),
    total-karma-supply: (ft-get-supply karma-token),
    total-verifiers: (len (var-get verifiers)),
    contract-owner: contract-owner
  }
)


(define-map user-stakes
  { stake-id: uint }
  {
    user: principal,
    amount: uint,
    start-height: uint,
    duration-blocks: uint,
    reward-rate: uint,
    claimed: bool
  }
)

(define-map stake-duration-rates
  { duration-blocks: uint }
  { reward-rate: uint }
)

(define-read-only (get-stake-details (stake-id uint))
  (map-get? user-stakes { stake-id: stake-id })
)

(define-read-only (get-staking-stats)
  {
    total-staked: (var-get total-staked),
    rewards-pool: (var-get rewards-pool-balance),
    active-stakes: (var-get stake-id-nonce)
  }
)

(define-read-only (calculate-stake-rewards (stake-id uint))
  (match (get-stake-details stake-id)
    stake-data (let ((amount (get amount stake-data))
                     (rate (get reward-rate stake-data)))
                 (/ (* amount rate) u100))
    u0
  )
)

(define-public (initialize-rewards-pool)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set stake-duration-rates { duration-blocks: u1440 } { reward-rate: u5 })
    (map-set stake-duration-rates { duration-blocks: u10080 } { reward-rate: u15 })
    (map-set stake-duration-rates { duration-blocks: u43200 } { reward-rate: u30 })
    (ok true)
  )
)

(define-public (fund-rewards-pool (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (try! (ft-transfer? karma-token amount tx-sender (as-contract tx-sender)))
    (var-set rewards-pool-balance (+ (var-get rewards-pool-balance) amount))
    (ok true)
  )
)

(define-public (stake-karma (amount uint) (duration-blocks uint))
  (let ((rate-data (map-get? stake-duration-rates { duration-blocks: duration-blocks }))
        (new-stake-id (+ (var-get stake-id-nonce) u1)))
    (asserts! (>= amount u10) err-invalid-stake-amount)
    (asserts! (is-some rate-data) err-invalid-action)
    (try! (ft-transfer? karma-token amount tx-sender (as-contract tx-sender)))
    (map-set user-stakes
      { stake-id: new-stake-id }
      {
        user: tx-sender,
        amount: amount,
        start-height: stacks-block-height,
        duration-blocks: duration-blocks,
        reward-rate: (get reward-rate (unwrap-panic rate-data)),
        claimed: false
      }
    )
    (var-set stake-id-nonce new-stake-id)
    (var-set total-staked (+ (var-get total-staked) amount))
    (update-user-activity tx-sender)
    (ok new-stake-id)
  )
)

(define-public (claim-staking-rewards (stake-id uint))
  (let ((stake-data (unwrap! (get-stake-details stake-id) err-stake-not-found)))
    (asserts! (is-eq tx-sender (get user stake-data)) err-owner-only)
    (asserts! (not (get claimed stake-data)) err-already-verified)
    (asserts! (>= stacks-block-height (+ (get start-height stake-data) (get duration-blocks stake-data))) err-stake-locked)
    (let ((stake-amount (get amount stake-data))
          (reward-amount (calculate-stake-rewards stake-id))
          (total-return (+ stake-amount reward-amount)))
      (asserts! (>= (var-get rewards-pool-balance) reward-amount) err-insufficient-pool-funds)
      (try! (as-contract (ft-transfer? karma-token total-return tx-sender (get user stake-data))))
      (map-set user-stakes { stake-id: stake-id } (merge stake-data { claimed: true }))
      (var-set rewards-pool-balance (- (var-get rewards-pool-balance) reward-amount))
      (var-set total-staked (- (var-get total-staked) stake-amount))
      (update-user-activity tx-sender)
      (ok total-return)
    )
  )
)

(define-map karma-delegations
  { delegation-id: uint }
  {
    delegator: principal,
    delegate: principal,
    voting-power: uint,
    start-height: uint,
    end-height: uint,
    active: bool
  }
)

(define-map user-delegations-out
  { user: principal }
  { delegation-ids: (list 20 uint) }
)

(define-map user-delegations-in
  { user: principal }
  { delegation-ids: (list 20 uint) }
)

(define-read-only (get-delegation (delegation-id uint))
  (map-get? karma-delegations { delegation-id: delegation-id })
)

(define-read-only (get-user-delegated-power (user principal))
  (let ((delegations-in (default-to { delegation-ids: (list) } (map-get? user-delegations-in { user: user }))))
    (fold sum-active-delegations (get delegation-ids delegations-in) u0)
  )
)

(define-private (sum-active-delegations (delegation-id uint) (total uint))
  (match (get-delegation delegation-id)
    delegation (if (and (get active delegation) (>= (get end-height delegation) stacks-block-height))
                 (+ total (get voting-power delegation))
                 total)
    total
  )
)

(define-read-only (get-total-voting-power (user principal))
  (+ (ft-get-balance karma-token user) (get-user-delegated-power user))
)

(define-public (delegate-karma (delegate principal) (amount uint) (duration-blocks uint))
  (begin
    (asserts! (not (is-eq tx-sender delegate)) err-self-delegation)
    (asserts! (>= (ft-get-balance karma-token tx-sender) amount) err-insufficient-karma)
    (asserts! (> amount u0) err-invalid-delegation)
    (asserts! (> duration-blocks u0) err-invalid-delegation)
    (let ((new-delegation-id (+ (var-get delegation-id-nonce) u1))
          (end-height (+ stacks-block-height duration-blocks)))
      (map-set karma-delegations
        { delegation-id: new-delegation-id }
        {
          delegator: tx-sender,
          delegate: delegate,
          voting-power: amount,
          start-height: stacks-block-height,
          end-height: end-height,
          active: true
        }
      )
      (var-set delegation-id-nonce new-delegation-id)
      (ok new-delegation-id)
    )
  )
)

(define-public (revoke-delegation (delegation-id uint))
  (let ((delegation (unwrap! (get-delegation delegation-id) err-delegation-not-found)))
    (asserts! (is-eq tx-sender (get delegator delegation)) err-owner-only)
    (asserts! (get active delegation) err-invalid-delegation)
    (map-set karma-delegations { delegation-id: delegation-id } (merge delegation { active: false }))
    (ok true)
  )
)

(define-map bounties
  { bounty-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 300),
    reward: uint,
    deadline-height: uint,
    active: bool,
    claimed-by: (optional principal)
  }
)

(define-map bounty-claims
  { claim-id: uint }
  {
    bounty-id: uint,
    claimer: principal,
    proof: (string-ascii 200),
    submission-height: uint,
    verified: bool
  }
)

(define-read-only (get-bounty (bounty-id uint))
  (map-get? bounties { bounty-id: bounty-id })
)

(define-read-only (get-claim (claim-id uint))
  (map-get? bounty-claims { claim-id: claim-id })
)

(define-public (create-bounty (title (string-ascii 100)) (description (string-ascii 300)) (reward uint) (duration-blocks uint))
  (let ((new-bounty-id (+ (var-get bounty-id-nonce) u1)))
    (asserts! (>= reward u10) err-invalid-bounty)
    (asserts! (> duration-blocks u0) err-invalid-bounty)
    (try! (ft-transfer? karma-token reward tx-sender (as-contract tx-sender)))
    (map-set bounties
      { bounty-id: new-bounty-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        reward: reward,
        deadline-height: (+ stacks-block-height duration-blocks),
        active: true,
        claimed-by: none
      }
    )
    (var-set bounty-id-nonce new-bounty-id)
    (update-user-activity tx-sender)
    (ok new-bounty-id)
  )
)

(define-public (submit-bounty-claim (bounty-id uint) (proof (string-ascii 200)))
  (let ((bounty (unwrap! (get-bounty bounty-id) err-bounty-not-found))
        (new-claim-id (+ (var-get claim-id-nonce) u1)))
    (asserts! (get active bounty) err-bounty-closed)
    (asserts! (<= stacks-block-height (get deadline-height bounty)) err-bounty-closed)
    (map-set bounty-claims
      { claim-id: new-claim-id }
      { bounty-id: bounty-id, claimer: tx-sender, proof: proof, submission-height: stacks-block-height, verified: false }
    )
    (var-set claim-id-nonce new-claim-id)
    (update-user-activity tx-sender)
    (ok new-claim-id)
  )
)

(define-public (verify-bounty-claim (claim-id uint))
  (let ((claim (unwrap! (get-claim claim-id) err-claim-not-found))
        (bounty (unwrap! (get-bounty (get bounty-id claim)) err-bounty-not-found)))
    (asserts! (or (is-verifier tx-sender) (is-eq tx-sender (get creator bounty))) err-not-verifier)
    (asserts! (get active bounty) err-bounty-closed)
    (asserts! (not (get verified claim)) err-already-verified)
    (try! (as-contract (ft-transfer? karma-token (get reward bounty) tx-sender (get claimer claim))))
    (map-set bounty-claims { claim-id: claim-id } (merge claim { verified: true }))
    (map-set bounties { bounty-id: (get bounty-id claim) } (merge bounty { active: false, claimed-by: (some (get claimer claim)) }))
    (update-user-activity (get claimer claim))
    (ok true)
  )
)

(define-public (cancel-bounty (bounty-id uint))
  (let ((bounty (unwrap! (get-bounty bounty-id) err-bounty-not-found)))
    (asserts! (is-eq tx-sender (get creator bounty)) err-not-bounty-creator)
    (asserts! (get active bounty) err-bounty-closed)
    (asserts! (is-none (get claimed-by bounty)) err-bounty-closed)
    (try! (as-contract (ft-transfer? karma-token (get reward bounty) tx-sender (get creator bounty))))
    (map-set bounties { bounty-id: bounty-id } (merge bounty { active: false }))
    (ok true)
  )
)