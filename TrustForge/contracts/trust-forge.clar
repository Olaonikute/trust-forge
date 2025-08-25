;; Trust Forge - Service Agreement Smart Contract
;; A decentralized platform for creating and managing service agreements with escrow

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_AGREEMENT_NOT_FOUND (err u404))
(define-constant ERR_INVALID_STATUS (err u400))
(define-constant ERR_INSUFFICIENT_FUNDS (err u402))
(define-constant ERR_DEADLINE_PASSED (err u403))
(define-constant ERR_ALREADY_COMPLETED (err u405))
(define-constant ERR_DISPUTE_EXISTS (err u406))
(define-constant DISPUTE_PERIOD u1008) ;; ~1 week in blocks
(define-constant PLATFORM_FEE_BPS u250) ;; 2.5% fee

;; Data structures
(define-map service-agreements
  { agreement-id: uint }
  {
    client: principal,
    provider: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    payment-amount: uint,
    deadline: uint,
    status: (string-ascii 20),
    created-at: uint,
    completed-at: (optional uint),
    is-active: bool
  }
)

(define-map agreement-milestones
  { agreement-id: uint, milestone-id: uint }
  {
    description: (string-ascii 200),
    payment-percentage: uint,
    is-completed: bool,
    completed-at: (optional uint)
  }
)

(define-map escrow-balances
  { agreement-id: uint }
  {
    total-escrowed: uint,
    released-amount: uint,
    remaining-balance: uint
  }
)

(define-map dispute-cases
  { agreement-id: uint }
  {
    initiator: principal,
    reason: (string-ascii 300),
    created-at: uint,
    status: (string-ascii 20),
    resolution: (optional (string-ascii 200))
  }
)

(define-map user-profiles
  { user: principal }
  {
    total-agreements: uint,
    completed-agreements: uint,
    total-earned: uint,
    total-spent: uint,
    reputation-score: uint,
    joined-at: uint
  }
)

;; Data variables
(define-data-var next-agreement-id uint u1)
(define-data-var platform-treasury uint u0)
(define-data-var total-agreements uint u0)
(define-data-var total-volume uint u0)

;; Helper functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount PLATFORM_FEE_BPS) u10000)
)

(define-private (is-agreement-party (agreement-id uint) (user principal))
  (let ((agreement (unwrap! (map-get? service-agreements { agreement-id: agreement-id }) false)))
    (or (is-eq user (get client agreement)) (is-eq user (get provider agreement)))
  )
)

(define-private (validate-string-input (input (string-ascii 500)))
  (> (len input) u0)
)

(define-private (validate-agreement-id (agreement-id uint))
  (and (> agreement-id u0) (< agreement-id (var-get next-agreement-id)))
)

(define-private (update-user-stats (user principal) (amount uint) (is-earning bool))
  (let ((profile (default-to 
    { total-agreements: u0, completed-agreements: u0, total-earned: u0, 
      total-spent: u0, reputation-score: u100, joined-at: block-height }
    (map-get? user-profiles { user: user }))))
    
    (map-set user-profiles
      { user: user }
      (merge profile {
        completed-agreements: (+ (get completed-agreements profile) u1),
        total-earned: (if is-earning (+ (get total-earned profile) amount) (get total-earned profile)),
        total-spent: (if (not is-earning) (+ (get total-spent profile) amount) (get total-spent profile)),
        reputation-score: (+ (get reputation-score profile) u5)
      })
    )
  )
)

;; Public functions
(define-public (create-agreement (provider principal)
                                (title (string-ascii 100))
                                (description (string-ascii 500))
                                (payment-amount uint)
                                (deadline-blocks uint))
  (let ((agreement-id (var-get next-agreement-id)))
    (asserts! (> payment-amount u0) ERR_INSUFFICIENT_FUNDS)
    (asserts! (> deadline-blocks block-height) ERR_DEADLINE_PASSED)
    (asserts! (validate-string-input title) ERR_INVALID_STATUS)
    (asserts! (validate-string-input description) ERR_INVALID_STATUS)
    (asserts! (not (is-eq provider tx-sender)) ERR_UNAUTHORIZED)
    
    ;; Create agreement
    (map-set service-agreements
      { agreement-id: agreement-id }
      {
        client: tx-sender,
        provider: provider,
        title: title,
        description: description,
        payment-amount: payment-amount,
        deadline: deadline-blocks,
        status: "pending",
        created-at: block-height,
        completed-at: none,
        is-active: true
      }
    )
    
    ;; Initialize escrow
    (map-set escrow-balances
      { agreement-id: agreement-id }
      {
        total-escrowed: u0,
        released-amount: u0,
        remaining-balance: u0
      }
    )
    
    ;; Update user profile
    (let ((client-profile (default-to 
      { total-agreements: u0, completed-agreements: u0, total-earned: u0, 
        total-spent: u0, reputation-score: u100, joined-at: block-height }
      (map-get? user-profiles { user: tx-sender }))))
      
      (map-set user-profiles
        { user: tx-sender }
        (merge client-profile { total-agreements: (+ (get total-agreements client-profile) u1) })
      )
    )
    
    (var-set next-agreement-id (+ agreement-id u1))
    (var-set total-agreements (+ (var-get total-agreements) u1))
    (ok agreement-id)
  )
)

(define-public (accept-agreement (agreement-id uint))
  (let ((agreement (unwrap! (map-get? service-agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND)))
    (asserts! (validate-agreement-id agreement-id) ERR_AGREEMENT_NOT_FOUND)
    (asserts! (is-eq tx-sender (get provider agreement)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) "pending") ERR_INVALID_STATUS)
    
    (map-set service-agreements
      { agreement-id: agreement-id }
      (merge agreement { status: "accepted" })
    )
    (ok true)
  )
)

(define-public (fund-escrow (agreement-id uint) (amount uint))
  (let (
    (agreement (unwrap! (map-get? service-agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (escrow (unwrap! (map-get? escrow-balances { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
  )
    (asserts! (validate-agreement-id agreement-id) ERR_AGREEMENT_NOT_FOUND)
    (asserts! (is-eq tx-sender (get client agreement)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) "accepted") ERR_INVALID_STATUS)
    (asserts! (> amount u0) ERR_INSUFFICIENT_FUNDS)
    
    (map-set escrow-balances
      { agreement-id: agreement-id }
      (merge escrow {
        total-escrowed: (+ (get total-escrowed escrow) amount),
        remaining-balance: (+ (get remaining-balance escrow) amount)
      })
    )
    
    ;; Update agreement status to active
    (map-set service-agreements
      { agreement-id: agreement-id }
      (merge agreement { status: "active" })
    )
    
    (var-set total-volume (+ (var-get total-volume) amount))
    (ok true)
  )
)

(define-public (add-milestone (agreement-id uint) 
                             (milestone-id uint)
                             (description (string-ascii 200))
                             (payment-percentage uint))
  (let ((agreement (unwrap! (map-get? service-agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND)))
    (asserts! (validate-agreement-id agreement-id) ERR_AGREEMENT_NOT_FOUND)
    (asserts! (> milestone-id u0) ERR_INVALID_STATUS)
    (asserts! (validate-string-input description) ERR_INVALID_STATUS)
    (asserts! (is-agreement-party agreement-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (<= payment-percentage u100) ERR_INVALID_STATUS)
    
    (map-set agreement-milestones
      { agreement-id: agreement-id, milestone-id: milestone-id }
      {
        description: description,
        payment-percentage: payment-percentage,
        is-completed: false,
        completed-at: none
      }
    )
    (ok true)
  )
)

(define-public (complete-milestone (agreement-id uint) (milestone-id uint))
  (let (
    (agreement (unwrap! (map-get? service-agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (milestone (unwrap! (map-get? agreement-milestones { agreement-id: agreement-id, milestone-id: milestone-id }) ERR_AGREEMENT_NOT_FOUND))
  )
    (asserts! (validate-agreement-id agreement-id) ERR_AGREEMENT_NOT_FOUND)
    (asserts! (> milestone-id u0) ERR_INVALID_STATUS)
    (asserts! (is-eq tx-sender (get provider agreement)) ERR_UNAUTHORIZED)
    (asserts! (not (get is-completed milestone)) ERR_ALREADY_COMPLETED)
    
    (map-set agreement-milestones
      { agreement-id: agreement-id, milestone-id: milestone-id }
      (merge milestone { 
        is-completed: true,
        completed-at: (some block-height)
      })
    )
    (ok true)
  )
)

(define-public (approve-milestone (agreement-id uint) (milestone-id uint))
  (let (
    (agreement (unwrap! (map-get? service-agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
    (milestone (unwrap! (map-get? agreement-milestones { agreement-id: agreement-id, milestone-id: milestone-id }) ERR_AGREEMENT_NOT_FOUND))
    (escrow (unwrap! (map-get? escrow-balances { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND))
  )
    (asserts! (validate-agreement-id agreement-id) ERR_AGREEMENT_NOT_FOUND)
    (asserts! (> milestone-id u0) ERR_INVALID_STATUS)
    (asserts! (is-eq tx-sender (get client agreement)) ERR_UNAUTHORIZED)
    (asserts! (get is-completed milestone) ERR_INVALID_STATUS)
    
    (let (
      (payment-amount (/ (* (get payment-amount agreement) (get payment-percentage milestone)) u100))
      (platform-fee (calculate-platform-fee payment-amount))
      (provider-payment (- payment-amount platform-fee))
    )
      (asserts! (<= payment-amount (get remaining-balance escrow)) ERR_INSUFFICIENT_FUNDS)
      
      ;; Update escrow
      (map-set escrow-balances
        { agreement-id: agreement-id }
        (merge escrow {
          released-amount: (+ (get released-amount escrow) payment-amount),
          remaining-balance: (- (get remaining-balance escrow) payment-amount)
        })
      )
      
      ;; Update platform treasury
      (var-set platform-treasury (+ (var-get platform-treasury) platform-fee))
      
      ;; Update user stats
      (update-user-stats (get provider agreement) provider-payment true)
      
      (ok provider-payment)
    )
  )
)

(define-public (complete-agreement (agreement-id uint))
  (let ((agreement (unwrap! (map-get? service-agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND)))
    (asserts! (validate-agreement-id agreement-id) ERR_AGREEMENT_NOT_FOUND)
    (asserts! (is-eq tx-sender (get provider agreement)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status agreement) "active") ERR_INVALID_STATUS)
    
    (map-set service-agreements
      { agreement-id: agreement-id }
      (merge agreement { 
        status: "completed",
        completed-at: (some block-height),
        is-active: false
      })
    )
    
    ;; Update user stats
    (update-user-stats (get client agreement) (get payment-amount agreement) false)
    (update-user-stats (get provider agreement) (get payment-amount agreement) true)
    
    (ok true)
  )
)

(define-public (initiate-dispute (agreement-id uint) (reason (string-ascii 300)))
  (let ((agreement (unwrap! (map-get? service-agreements { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND)))
    (asserts! (validate-agreement-id agreement-id) ERR_AGREEMENT_NOT_FOUND)
    (asserts! (validate-string-input reason) ERR_INVALID_STATUS)
    (asserts! (is-agreement-party agreement-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-none (map-get? dispute-cases { agreement-id: agreement-id })) ERR_DISPUTE_EXISTS)
    
    (map-set dispute-cases
      { agreement-id: agreement-id }
      {
        initiator: tx-sender,
        reason: reason,
        created-at: block-height,
        status: "open",
        resolution: none
      }
    )
    (ok true)
  )
)

(define-public (resolve-dispute (agreement-id uint) (resolution (string-ascii 200)))
  (let ((dispute (unwrap! (map-get? dispute-cases { agreement-id: agreement-id }) ERR_AGREEMENT_NOT_FOUND)))
    (asserts! (validate-agreement-id agreement-id) ERR_AGREEMENT_NOT_FOUND)
    (asserts! (validate-string-input resolution) ERR_INVALID_STATUS)
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status dispute) "open") ERR_INVALID_STATUS)
    
    (map-set dispute-cases
      { agreement-id: agreement-id }
      (merge dispute { 
        status: "resolved",
        resolution: (some resolution)
      })
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-agreement (agreement-id uint))
  (map-get? service-agreements { agreement-id: agreement-id })
)

(define-read-only (get-escrow-balance (agreement-id uint))
  (map-get? escrow-balances { agreement-id: agreement-id })
)

(define-read-only (get-milestone (agreement-id uint) (milestone-id uint))
  (map-get? agreement-milestones { agreement-id: agreement-id, milestone-id: milestone-id })
)

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles { user: user })
)

(define-read-only (get-platform-stats)
  (ok {
    total-agreements: (var-get total-agreements),
    total-volume: (var-get total-volume),
    platform-treasury: (var-get platform-treasury),
    next-agreement-id: (var-get next-agreement-id)
  })
)