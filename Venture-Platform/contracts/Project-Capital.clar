;; Decentralized Crowdfunding Investment Platform Contract
;; A blockchain-based platform enabling entrepreneurs to create funding campaigns
;; while allowing investors to participate with micro-investments and earn returns

;; Error codes for transaction failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-DUPLICATE-ENTRY (err u101))
(define-constant ERR-RESOURCE-NOT-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-BALANCE (err u103))
(define-constant ERR-CAMPAIGN-INACTIVE (err u104))
(define-constant ERR-FUNDING-GOAL-NOT-MET (err u105))
(define-constant ERR-FUNDS-ALREADY-CLAIMED (err u106))
(define-constant ERR-INVALID-TRANSFER-AMOUNT (err u107))
(define-constant ERR-TIME-LIMIT-EXCEEDED (err u108))
(define-constant ERR-TIME-LIMIT-NOT-REACHED (err u109))
(define-constant ERR-ZERO-VALUE-NOT-ALLOWED (err u110))
(define-constant ERR-MALFORMED-INPUT-DATA (err u111))
(define-constant ERR-CAMPAIGN-ID-OUT-OF-RANGE (err u112))

;; Platform configuration constants
(define-constant CONTRACT-ADMINISTRATOR tx-sender)
(define-constant SERVICE-FEE-BASIS-POINTS u250)
(define-constant MAXIMUM-CAMPAIGN-IDENTIFIER u1000000)
(define-constant MINIMUM-TITLE-CHARACTERS u1)
(define-constant MINIMUM-DESCRIPTION-CHARACTERS u10)

;; State tracking variables
(define-data-var campaign-id-counter uint u1)
(define-data-var accumulated-platform-fees uint u0)

;; User account data structure storing investment history and reputation
(define-map user-profiles 
  principal 
  {
    cumulative-investment-amount: uint,
    campaigns-created-count: uint,
    trust-score: uint,
    identity-verified: bool
  }
)

;; Campaign data structure containing all project details and status
(define-map funding-campaigns 
  uint 
  {
    campaign-owner: principal,
    campaign-title: (string-ascii 100),
    campaign-description: (string-ascii 500),
    target-funding-amount: uint,
    raised-funding-amount: uint,
    expiration-block-height: uint,
    accepting-investments: bool,
    funding-goal-achieved: bool,
    profit-sharing-completed: bool,
    minimum-contribution-amount: uint,
    projected-return-percentage: uint,
    unique-investor-count: uint
  }
)

;; Investment records tracking individual contributions per campaign
(define-map contribution-records 
  {contributor-address: principal, campaign-identifier: uint}
  {
    contributed-amount: uint,
    contribution-block-height: uint,
    returns-withdrawal-completed: bool
  }
)

;; Ordered list of investors for each campaign to enable iteration
(define-map campaign-contributor-registry
  {campaign-identifier: uint, contributor-position: uint}
  principal
)

;; Counter tracking total number of investors per campaign
(define-map campaign-contributor-totals
  uint
  uint
)

;; Validates that text input meets minimum length requirements
(define-private (validate-text-input (text-value (string-ascii 500)) (required-minimum-length uint))
  (and 
    (>= (len text-value) required-minimum-length)
    (> (len text-value) u0)
  )
)

;; Ensures campaign identifier is within acceptable range
(define-private (validate-campaign-identifier (campaign-id uint))
  (and 
    (> campaign-id u0)
    (<= campaign-id MAXIMUM-CAMPAIGN-IDENTIFIER)
  )
)

;; Retrieves campaign data with validation checks
(define-private (fetch-validated-campaign (campaign-id uint))
  (begin
    (asserts! (validate-campaign-identifier campaign-id) ERR-CAMPAIGN-ID-OUT-OF-RANGE)
    (ok (unwrap! (map-get? funding-campaigns campaign-id) ERR-RESOURCE-NOT-FOUND))
  )
)

;; Returns user profile information or default values if not found
(define-read-only (fetch-user-profile (user-address principal))
  (default-to 
    {
      cumulative-investment-amount: u0,
      campaigns-created-count: u0,
      trust-score: u0,
      identity-verified: false
    }
    (map-get? user-profiles user-address)
  )
)

;; Retrieves campaign details with identifier validation
(define-read-only (fetch-campaign-details (campaign-id uint))
  (if (validate-campaign-identifier campaign-id)
    (map-get? funding-campaigns campaign-id)
    none
  )
)

;; Returns investment details for a specific investor and campaign
(define-read-only (fetch-investment-record (investor-address principal) (campaign-id uint))
  (if (validate-campaign-identifier campaign-id)
    (map-get? contribution-records {contributor-address: investor-address, campaign-identifier: campaign-id})
    none
  )
)

;; Returns the total accumulated platform fees
(define-read-only (fetch-platform-fee-balance)
  (var-get accumulated-platform-fees)
)

;; Returns the next available campaign identifier
(define-read-only (fetch-next-campaign-id)
  (var-get campaign-id-counter)
)

;; Checks whether campaign has reached its funding target
(define-read-only (check-funding-goal-status (campaign-id uint))
  (match (fetch-campaign-details campaign-id)
    campaign-data (>= (get raised-funding-amount campaign-data) (get target-funding-amount campaign-data))
    false
  )
)

;; Calculates expected returns based on investment amount and rate
(define-read-only (compute-investment-returns (campaign-id uint) (investment-value uint))
  (match (fetch-campaign-details campaign-id)
    campaign-data 
      (let 
        (
          (return-rate (get projected-return-percentage campaign-data))
          (calculated-returns (/ (* investment-value return-rate) u10000))
        )
        (ok calculated-returns)
      )
    (err ERR-RESOURCE-NOT-FOUND)
  )
)

;; Retrieves investor address at specific position in campaign
(define-read-only (fetch-campaign-investor-by-index (campaign-id uint) (position-index uint))
  (if (validate-campaign-identifier campaign-id)
    (map-get? campaign-contributor-registry {campaign-identifier: campaign-id, contributor-position: position-index})
    none
  )
)

;; Returns total number of unique investors for a campaign
(define-read-only (fetch-total-investor-count (campaign-id uint))
  (if (validate-campaign-identifier campaign-id)
    (default-to u0 (map-get? campaign-contributor-totals campaign-id))
    u0
  )
)

;; Creates or updates user profile and increases reputation score
(define-public (initialize-user-account)
  (let 
    (
      (existing-profile (fetch-user-profile tx-sender))
    )
    (ok (map-set user-profiles tx-sender
      (merge existing-profile {trust-score: (+ (get trust-score existing-profile) u10)})
    ))
  )
)

;; Creates a new funding campaign with comprehensive validation
(define-public (launch-funding-campaign 
  (campaign-title (string-ascii 100))
  (campaign-description (string-ascii 500))
  (target-amount uint)
  (deadline-block uint)
  (minimum-investment uint)
  (expected-return-rate uint)
)
  (let 
    (
      (new-campaign-id (var-get campaign-id-counter))
      (creator-profile (fetch-user-profile tx-sender))
    )
    ;; Validate all input parameters
    (asserts! (validate-text-input campaign-title MINIMUM-TITLE-CHARACTERS) ERR-MALFORMED-INPUT-DATA)
    (asserts! (validate-text-input campaign-description MINIMUM-DESCRIPTION-CHARACTERS) ERR-MALFORMED-INPUT-DATA)
    (asserts! (> target-amount u0) ERR-INVALID-TRANSFER-AMOUNT)
    (asserts! (> deadline-block block-height) ERR-TIME-LIMIT-EXCEEDED)
    (asserts! (> minimum-investment u0) ERR-ZERO-VALUE-NOT-ALLOWED)
    (asserts! (<= expected-return-rate u10000) ERR-INVALID-TRANSFER-AMOUNT)
    (asserts! (< new-campaign-id MAXIMUM-CAMPAIGN-IDENTIFIER) ERR-CAMPAIGN-ID-OUT-OF-RANGE)
    
    ;; Store campaign with validated parameters
    (map-set funding-campaigns new-campaign-id
      {
        campaign-owner: tx-sender,
        campaign-title: campaign-title,
        campaign-description: campaign-description,
        target-funding-amount: target-amount,
        raised-funding-amount: u0,
        expiration-block-height: deadline-block,
        accepting-investments: true,
        funding-goal-achieved: false,
        profit-sharing-completed: false,
        minimum-contribution-amount: minimum-investment,
        projected-return-percentage: expected-return-rate,
        unique-investor-count: u0
      }
    )
    
    ;; Initialize investor tracking for this campaign
    (map-set campaign-contributor-totals new-campaign-id u0)
    
    ;; Update creator's profile statistics
    (map-set user-profiles tx-sender
      (merge creator-profile {
        campaigns-created-count: (+ (get campaigns-created-count creator-profile) u1),
        trust-score: (+ (get trust-score creator-profile) u20)
      })
    )
    
    ;; Increment campaign counter for next campaign
    (var-set campaign-id-counter (+ new-campaign-id u1))
    
    (ok new-campaign-id)
  )
)

;; Allows users to contribute funds to an active campaign
(define-public (contribute-to-campaign (campaign-id uint) (contribution-amount uint))
  (let 
    (
      (campaign-data (try! (fetch-validated-campaign campaign-id)))
      (existing-contribution (map-get? contribution-records {contributor-address: tx-sender, campaign-identifier: campaign-id}))
      (contributor-profile (fetch-user-profile tx-sender))
      (platform-fee-deduction (/ (* contribution-amount SERVICE-FEE-BASIS-POINTS) u10000))
      (net-contribution-amount (- contribution-amount platform-fee-deduction))
    )
    ;; Verify campaign is accepting investments
    (asserts! (get accepting-investments campaign-data) ERR-CAMPAIGN-INACTIVE)
    (asserts! (< block-height (get expiration-block-height campaign-data)) ERR-TIME-LIMIT-EXCEEDED)
    (asserts! (>= contribution-amount (get minimum-contribution-amount campaign-data)) ERR-INVALID-TRANSFER-AMOUNT)
    (asserts! (> contribution-amount u0) ERR-ZERO-VALUE-NOT-ALLOWED)
    
    ;; Transfer funds from contributor to contract
    (try! (stx-transfer? contribution-amount tx-sender (as-contract tx-sender)))
    
    ;; Add platform fee to treasury
    (var-set accumulated-platform-fees (+ (var-get accumulated-platform-fees) platform-fee-deduction))
    
    ;; Update or create contribution record
    (match existing-contribution
      previous-contribution
        ;; Update existing contribution
        (map-set contribution-records {contributor-address: tx-sender, campaign-identifier: campaign-id}
          {
            contributed-amount: (+ (get contributed-amount previous-contribution) net-contribution-amount),
            contribution-block-height: block-height,
            returns-withdrawal-completed: false
          }
        )
      ;; Create new contribution and register investor
      (begin
        (map-set contribution-records {contributor-address: tx-sender, campaign-identifier: campaign-id}
          {
            contributed-amount: net-contribution-amount,
            contribution-block-height: block-height,
            returns-withdrawal-completed: false
          }
        )
        ;; Add contributor to campaign investor list
        (let ((current-investor-count (fetch-total-investor-count campaign-id)))
          (map-set campaign-contributor-registry 
            {campaign-identifier: campaign-id, contributor-position: current-investor-count}
            tx-sender
          )
          (map-set campaign-contributor-totals campaign-id (+ current-investor-count u1))
        )
        ;; Increment unique investor count in campaign
        (map-set funding-campaigns campaign-id
          (merge campaign-data {unique-investor-count: (+ (get unique-investor-count campaign-data) u1)})
        )
      )
    )
    
    ;; Update campaign funding totals and check if goal reached
    (let ((updated-funding-total (+ (get raised-funding-amount campaign-data) net-contribution-amount)))
      (map-set funding-campaigns campaign-id
        (merge campaign-data {
          raised-funding-amount: updated-funding-total,
          funding-goal-achieved: (>= updated-funding-total (get target-funding-amount campaign-data))
        })
      )
    )
    
    ;; Update contributor profile statistics
    (map-set user-profiles tx-sender
      (merge contributor-profile {
        cumulative-investment-amount: (+ (get cumulative-investment-amount contributor-profile) net-contribution-amount),
        trust-score: (+ (get trust-score contributor-profile) u5)
      })
    )
    
    (ok true)
  )
)

;; Allows campaign owner to close successful campaign and withdraw funds
(define-public (finalize-campaign (campaign-id uint))
  (let 
    (
      (campaign-data (try! (fetch-validated-campaign campaign-id)))
      (withdrawal-total (get raised-funding-amount campaign-data))
    )
    ;; Verify caller is campaign owner
    (asserts! (is-eq tx-sender (get campaign-owner campaign-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get accepting-investments campaign-data) ERR-CAMPAIGN-INACTIVE)
    (asserts! (get funding-goal-achieved campaign-data) ERR-FUNDING-GOAL-NOT-MET)
    
    ;; Transfer raised funds to campaign owner
    (try! (as-contract (stx-transfer? withdrawal-total tx-sender (get campaign-owner campaign-data))))
    
    ;; Mark campaign as closed
    (map-set funding-campaigns campaign-id
      (merge campaign-data {accepting-investments: false})
    )
    
    (ok withdrawal-total)
  )
)

;; Campaign owner initiates return distribution process
(define-public (initiate-return-distribution (campaign-id uint))
  (let 
    (
      (campaign-data (try! (fetch-validated-campaign campaign-id)))
    )
    ;; Verify authorization and campaign status
    (asserts! (is-eq tx-sender (get campaign-owner campaign-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (get accepting-investments campaign-data)) ERR-CAMPAIGN-INACTIVE)
    (asserts! (not (get profit-sharing-completed campaign-data)) ERR-FUNDS-ALREADY-CLAIMED)
    
    ;; Enable return claims for investors
    (map-set funding-campaigns campaign-id
      (merge campaign-data {profit-sharing-completed: true})
    )
    
    (ok true)
  )
)

;; Investors claim their proportional returns from successful campaign
(define-public (withdraw-investment-returns (campaign-id uint))
  (let 
    (
      (campaign-data (try! (fetch-validated-campaign campaign-id)))
      (contribution-data (unwrap! (map-get? contribution-records {contributor-address: tx-sender, campaign-identifier: campaign-id}) ERR-RESOURCE-NOT-FOUND))
      (calculated-returns (unwrap! (compute-investment-returns campaign-id (get contributed-amount contribution-data)) ERR-INVALID-TRANSFER-AMOUNT))
    )
    ;; Verify returns are available for withdrawal
    (asserts! (get profit-sharing-completed campaign-data) ERR-FUNDING-GOAL-NOT-MET)
    (asserts! (not (get returns-withdrawal-completed contribution-data)) ERR-FUNDS-ALREADY-CLAIMED)
    
    ;; Transfer calculated returns to investor
    (try! (as-contract (stx-transfer? calculated-returns tx-sender tx-sender)))
    
    ;; Mark returns as claimed
    (map-set contribution-records {contributor-address: tx-sender, campaign-identifier: campaign-id}
      (merge contribution-data {returns-withdrawal-completed: true})
    )
    
    (ok calculated-returns)
  )
)

;; Allows investors to reclaim funds if campaign fails to reach goal
(define-public (request-contribution-refund (campaign-id uint))
  (let 
    (
      (campaign-data (try! (fetch-validated-campaign campaign-id)))
      (contribution-data (unwrap! (map-get? contribution-records {contributor-address: tx-sender, campaign-identifier: campaign-id}) ERR-RESOURCE-NOT-FOUND))
      (refund-total (get contributed-amount contribution-data))
    )
    ;; Verify campaign deadline passed and goal not met
    (asserts! (> block-height (get expiration-block-height campaign-data)) ERR-TIME-LIMIT-NOT-REACHED)
    (asserts! (not (get funding-goal-achieved campaign-data)) ERR-FUNDING-GOAL-NOT-MET)
    (asserts! (not (get returns-withdrawal-completed contribution-data)) ERR-FUNDS-ALREADY-CLAIMED)
    
    ;; Transfer refund to investor
    (try! (as-contract (stx-transfer? refund-total tx-sender tx-sender)))
    
    ;; Mark contribution as refunded
    (map-set contribution-records {contributor-address: tx-sender, campaign-identifier: campaign-id}
      (merge contribution-data {returns-withdrawal-completed: true})
    )
    
    ;; Reduce campaign funding total
    (map-set funding-campaigns campaign-id
      (merge campaign-data {raised-funding-amount: (- (get raised-funding-amount campaign-data) refund-total)})
    )
    
    (ok refund-total)
  )
)

;; Administrator withdraws accumulated platform fees
(define-public (collect-platform-revenue (withdrawal-amount uint))
  (begin
    ;; Verify caller is contract administrator
    (asserts! (is-eq tx-sender CONTRACT-ADMINISTRATOR) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= withdrawal-amount (var-get accumulated-platform-fees)) ERR-INSUFFICIENT-BALANCE)
    (asserts! (> withdrawal-amount u0) ERR-ZERO-VALUE-NOT-ALLOWED)
    
    ;; Transfer fees to administrator
    (try! (as-contract (stx-transfer? withdrawal-amount tx-sender CONTRACT-ADMINISTRATOR)))
    
    ;; Deduct from platform treasury
    (var-set accumulated-platform-fees (- (var-get accumulated-platform-fees) withdrawal-amount))
    
    (ok withdrawal-amount)
  )
)

;; Emergency function to halt problematic campaign
(define-public (suspend-campaign-operations (campaign-id uint))
  (let 
    (
      (campaign-data (try! (fetch-validated-campaign campaign-id)))
    )
    ;; Verify administrator authorization
    (asserts! (is-eq tx-sender CONTRACT-ADMINISTRATOR) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get accepting-investments campaign-data) ERR-CAMPAIGN-INACTIVE)
    
    ;; Disable campaign
    (map-set funding-campaigns campaign-id
      (merge campaign-data {accepting-investments: false})
    )
    
    (ok true)
  )
)