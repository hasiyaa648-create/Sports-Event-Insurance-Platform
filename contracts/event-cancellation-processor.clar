;; Event Cancellation Processor Contract
;; Handles automated refunds and compensation for cancelled sporting events
;; Processes insurance claims based on weather and player injury data

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INVALID_EVENT (err u404))
(define-constant ERR_INVALID_DATA (err u400))
(define-constant ERR_INSUFFICIENT_FUNDS (err u402))
(define-constant ERR_CLAIM_EXISTS (err u409))
(define-constant ERR_CLAIM_NOT_FOUND (err u410))
(define-constant ERR_EVENT_NOT_CANCELLED (err u411))
(define-constant ERR_PAYOUT_PROCESSED (err u412))
(define-constant ERR_COVERAGE_EXPIRED (err u413))

;; Coverage types
(define-constant COVERAGE_BASIC u1)
(define-constant COVERAGE_STANDARD u2)
(define-constant COVERAGE_PREMIUM u3)
(define-constant COVERAGE_FULL u4)

;; Payout percentages (in basis points, 10000 = 100%)
(define-constant BASIC_PAYOUT_PCT u5000)     ;; 50%
(define-constant STANDARD_PAYOUT_PCT u7500)  ;; 75%
(define-constant PREMIUM_PAYOUT_PCT u9000)   ;; 90%
(define-constant FULL_PAYOUT_PCT u10000)     ;; 100%

;; Fee constants
(define-constant PLATFORM_FEE_PCT u200)      ;; 2%
(define-constant PROCESSING_FEE u100000)     ;; 0.1 STX

;; Data Variables
(define-data-var contract-admin principal CONTRACT_OWNER)
(define-data-var platform-treasury principal CONTRACT_OWNER)
(define-data-var total-pool-balance uint u0)
(define-data-var total-claims-paid uint u0)
(define-data-var next-event-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var emergency-pause bool false)

;; Event Insurance Structure
(define-map event-insurance
  { event-id: uint }
  {
    event-name: (string-ascii 50),
    event-date: uint,
    venue-id: uint,
    coverage-type: uint,
    premium-collected: uint,
    total-insured-amount: uint,
    policy-holders: uint,
    status: (string-ascii 20),
    cancellation-triggers: (list 5 (string-ascii 20)),
    created-at: uint
  }
)

;; Policy Holder Coverage
(define-map policy-coverage
  { event-id: uint, holder: principal }
  {
    coverage-amount: uint,
    premium-paid: uint,
    coverage-type: uint,
    purchase-date: uint,
    payout-claimed: bool,
    claim-amount: uint
  }
)

;; Claim Processing Structure
(define-map insurance-claims
  { claim-id: uint }
  {
    event-id: uint,
    claimant: principal,
    claim-type: (string-ascii 20),
    trigger-reason: (string-ascii 50),
    claim-amount: uint,
    evidence-hash: (buff 32),
    claim-date: uint,
    processed: bool,
    approved: bool,
    payout-amount: uint,
    processor: (optional principal)
  }
)

;; Premium Pool Management
(define-map premium-pools
  { event-id: uint }
  {
    total-premiums: uint,
    total-coverage: uint,
    pool-balance: uint,
    risk-assessment: uint,
    payout-ratio: uint,
    active-policies: uint
  }
)

;; Event Risk Factors
(define-map risk-factors
  { event-id: uint }
  {
    weather-risk: uint,
    player-injury-risk: uint,
    venue-risk: uint,
    historical-risk: uint,
    combined-risk-score: uint,
    last-updated: uint
  }
)

;; Automatic Trigger Configuration
(define-map trigger-config
  { event-id: uint }
  {
    weather-enabled: bool,
    injury-enabled: bool,
    venue-enabled: bool,
    trigger-threshold: uint,
    auto-process: bool
  }
)

;; Payout History
(define-map payout-history
  { event-id: uint, payout-id: uint }
  {
    recipient: principal,
    amount: uint,
    reason: (string-ascii 50),
    timestamp: uint,
    transaction-hash: (buff 32)
  }
)

;; Public Functions

;; Create new event insurance offering
(define-public (create-event-insurance
    (event-name (string-ascii 50))
    (event-date uint)
    (venue-id uint)
    (coverage-types (list 4 uint))
    (base-premium uint)
  )
  (let
    (
      (event-id (var-get next-event-id))
    )
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (asserts! (not (var-get emergency-pause)) ERR_UNAUTHORIZED)
    (asserts! (> event-date stacks-block-height) ERR_INVALID_DATA)
    (asserts! (> base-premium u0) ERR_INVALID_DATA)
    
    (map-set event-insurance
      { event-id: event-id }
      {
        event-name: event-name,
        event-date: event-date,
        venue-id: venue-id,
        coverage-type: COVERAGE_STANDARD,
        premium-collected: u0,
        total-insured-amount: u0,
        policy-holders: u0,
        status: "active",
        cancellation-triggers: (list "weather" "injury" "venue"),
        created-at: stacks-block-height
      }
    )
    
    ;; Initialize premium pool
    (map-set premium-pools
      { event-id: event-id }
      {
        total-premiums: u0,
        total-coverage: u0,
        pool-balance: u0,
        risk-assessment: (calculate-initial-risk venue-id),
        payout-ratio: u0,
        active-policies: u0
      }
    )
    
    ;; Set default trigger configuration
    (map-set trigger-config
      { event-id: event-id }
      {
        weather-enabled: true,
        injury-enabled: true,
        venue-enabled: true,
        trigger-threshold: u70,
        auto-process: true
      }
    )
    
    (var-set next-event-id (+ event-id u1))
    (ok event-id)
  )
)

;; Purchase insurance coverage for an event
(define-public (purchase-coverage
    (event-id uint)
    (coverage-amount uint)
    (coverage-type uint)
  )
  (let
    (
      (event-data (unwrap! (map-get? event-insurance { event-id: event-id }) ERR_INVALID_EVENT))
      (premium-amount (calculate-premium event-id coverage-amount coverage-type))
      (pool-data (unwrap! (map-get? premium-pools { event-id: event-id }) ERR_INVALID_EVENT))
    )
    (asserts! (not (var-get emergency-pause)) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status event-data) "active") ERR_INVALID_EVENT)
    (asserts! (< stacks-block-height (get event-date event-data)) ERR_COVERAGE_EXPIRED)
    (asserts! (and (>= coverage-type COVERAGE_BASIC) (<= coverage-type COVERAGE_FULL)) ERR_INVALID_DATA)
    (asserts! (> coverage-amount u0) ERR_INVALID_DATA)
    
    ;; Transfer premium from buyer
    (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))
    
    ;; Record policy coverage
    (map-set policy-coverage
      { event-id: event-id, holder: tx-sender }
      {
        coverage-amount: coverage-amount,
        premium-paid: premium-amount,
        coverage-type: coverage-type,
        purchase-date: stacks-block-height,
        payout-claimed: false,
        claim-amount: u0
      }
    )
    
    ;; Update event insurance totals
    (map-set event-insurance
      { event-id: event-id }
      (merge event-data {
        premium-collected: (+ (get premium-collected event-data) premium-amount),
        total-insured-amount: (+ (get total-insured-amount event-data) coverage-amount),
        policy-holders: (+ (get policy-holders event-data) u1)
      })
    )
    
    ;; Update premium pool
    (map-set premium-pools
      { event-id: event-id }
      (merge pool-data {
        total-premiums: (+ (get total-premiums pool-data) premium-amount),
        total-coverage: (+ (get total-coverage pool-data) coverage-amount),
        pool-balance: (+ (get pool-balance pool-data) premium-amount),
        active-policies: (+ (get active-policies pool-data) u1)
      })
    )
    
    ;; Update total pool balance
    (var-set total-pool-balance (+ (var-get total-pool-balance) premium-amount))
    
    (ok true)
  )
)

;; Submit insurance claim for cancelled event
(define-public (submit-claim
    (event-id uint)
    (claim-type (string-ascii 20))
    (trigger-reason (string-ascii 50))
    (evidence-hash (buff 32))
  )
  (let
    (
      (claim-id (var-get next-claim-id))
      (policy-data (unwrap! (map-get? policy-coverage { event-id: event-id, holder: tx-sender }) ERR_INVALID_EVENT))
      (event-data (unwrap! (map-get? event-insurance { event-id: event-id }) ERR_INVALID_EVENT))
    )
    (asserts! (not (var-get emergency-pause)) ERR_UNAUTHORIZED)
    (asserts! (not (get payout-claimed policy-data)) ERR_PAYOUT_PROCESSED)
    (asserts! (>= stacks-block-height (get event-date event-data)) ERR_INVALID_DATA)
    
    ;; Verify cancellation triggers are met
    (asserts! (is-cancellation-triggered event-id) ERR_EVENT_NOT_CANCELLED)
    
    ;; Calculate claim amount based on coverage type
    (let
      (
        (claim-amount (calculate-claim-payout 
                        (get coverage-amount policy-data) 
                        (get coverage-type policy-data)
                        claim-type))
      )
      
      (map-set insurance-claims
        { claim-id: claim-id }
        {
          event-id: event-id,
          claimant: tx-sender,
          claim-type: claim-type,
          trigger-reason: trigger-reason,
          claim-amount: claim-amount,
          evidence-hash: evidence-hash,
          claim-date: stacks-block-height,
          processed: false,
          approved: false,
          payout-amount: u0,
          processor: none
        }
      )
      
      ;; Auto-process if enabled
      (if (get-auto-process-enabled event-id)
        (try! (process-claim claim-id))
        u0
      )
      
      (var-set next-claim-id (+ claim-id u1))
      (ok claim-id)
    )
  )
)

;; Process insurance claim (admin function)
(define-public (process-claim (claim-id uint))
  (let
    (
      (claim-data (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR_CLAIM_NOT_FOUND))
      (policy-data (unwrap! (map-get? policy-coverage 
                              { event-id: (get event-id claim-data), holder: (get claimant claim-data) }) 
                            ERR_INVALID_EVENT))
      (pool-data (unwrap! (map-get? premium-pools { event-id: (get event-id claim-data) }) ERR_INVALID_EVENT))
    )
    (asserts! (or (is-eq tx-sender (var-get contract-admin)) 
                  (get-auto-process-enabled (get event-id claim-data))) ERR_UNAUTHORIZED)
    (asserts! (not (get processed claim-data)) ERR_PAYOUT_PROCESSED)
    (asserts! (<= (get claim-amount claim-data) (get pool-balance pool-data)) ERR_INSUFFICIENT_FUNDS)
    
    ;; Verify triggers are still valid
    (asserts! (is-cancellation-triggered (get event-id claim-data)) ERR_EVENT_NOT_CANCELLED)
    
    ;; Process payout
    (try! (as-contract (stx-transfer? (get claim-amount claim-data) tx-sender (get claimant claim-data))))
    
    ;; Update claim status
    (map-set insurance-claims
      { claim-id: claim-id }
      (merge claim-data {
        processed: true,
        approved: true,
        payout-amount: (get claim-amount claim-data),
        processor: (some tx-sender)
      })
    )
    
    ;; Update policy coverage
    (map-set policy-coverage
      { event-id: (get event-id claim-data), holder: (get claimant claim-data) }
      (merge policy-data {
        payout-claimed: true,
        claim-amount: (get claim-amount claim-data)
      })
    )
    
    ;; Update pool balance
    (map-set premium-pools
      { event-id: (get event-id claim-data) }
      (merge pool-data {
        pool-balance: (- (get pool-balance pool-data) (get claim-amount claim-data))
      })
    )
    
    ;; Update totals
    (var-set total-pool-balance (- (var-get total-pool-balance) (get claim-amount claim-data)))
    (var-set total-claims-paid (+ (var-get total-claims-paid) (get claim-amount claim-data)))
    
    ;; Record payout history
    (map-set payout-history
      { event-id: (get event-id claim-data), payout-id: claim-id }
      {
        recipient: (get claimant claim-data),
        amount: (get claim-amount claim-data),
        reason: (get trigger-reason claim-data),
        timestamp: stacks-block-height,
        transaction-hash: 0x00
      }
    )
    
    (ok (get claim-amount claim-data))
  )
)

;; Update event status (admin function)
(define-public (update-event-status (event-id uint) (new-status (string-ascii 20)))
  (let
    (
      (event-data (unwrap! (map-get? event-insurance { event-id: event-id }) ERR_INVALID_EVENT))
    )
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    
    (map-set event-insurance
      { event-id: event-id }
      (merge event-data { status: new-status })
    )
    
    (ok true)
  )
)

;; Emergency pause function
(define-public (set-emergency-pause (pause bool))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_UNAUTHORIZED)
    (var-set emergency-pause pause)
    (ok pause)
  )
)

;; Read-Only Functions

;; Get event insurance details
(define-read-only (get-event-insurance (event-id uint))
  (map-get? event-insurance { event-id: event-id })
)

;; Get policy coverage details
(define-read-only (get-policy-coverage (event-id uint) (holder principal))
  (map-get? policy-coverage { event-id: event-id, holder: holder })
)

;; Get claim details
(define-read-only (get-claim-details (claim-id uint))
  (map-get? insurance-claims { claim-id: claim-id })
)

;; Get premium pool status
(define-read-only (get-premium-pool (event-id uint))
  (map-get? premium-pools { event-id: event-id })
)

;; Check if cancellation is triggered for an event
(define-read-only (is-cancellation-triggered (event-id uint))
  (let
    (
      (trigger-config-data (unwrap! (map-get? trigger-config { event-id: event-id }) false))
    )
    (or
      ;; Check weather trigger (placeholder - would call weather oracle)
      (and (get weather-enabled trigger-config-data) 
           (check-weather-cancellation event-id))
      ;; Check injury trigger (placeholder - would call injury tracker)
      (and (get injury-enabled trigger-config-data) 
           (check-injury-cancellation event-id))
      ;; Check venue trigger
      (and (get venue-enabled trigger-config-data) 
           (check-venue-cancellation event-id))
    )
  )
)

;; Calculate premium for coverage
(define-read-only (calculate-premium (event-id uint) (coverage-amount uint) (coverage-type uint))
  (let
    (
      (base-rate (get-base-premium-rate event-id))
      (risk-multiplier (get-risk-multiplier coverage-type))
      (coverage-multiplier (/ coverage-amount u1000000)) ;; Per 1M STX
    )
    (+ (* base-rate risk-multiplier coverage-multiplier) PROCESSING_FEE)
  )
)

;; Get total platform statistics
(define-read-only (get-platform-stats)
  {
    total-pool-balance: (var-get total-pool-balance),
    total-claims-paid: (var-get total-claims-paid),
    total-events: (- (var-get next-event-id) u1),
    total-claims: (- (var-get next-claim-id) u1),
    emergency-pause: (var-get emergency-pause)
  }
)

;; Private Functions

;; Calculate initial risk assessment
(define-private (calculate-initial-risk (venue-id uint))
  ;; Base risk calculation - would integrate with venue and historical data
  (+ u50 (mod venue-id u30)) ;; Returns 50-79
)

;; Get base premium rate for event
(define-private (get-base-premium-rate (event-id uint))
  (match (map-get? risk-factors { event-id: event-id })
    risk-data (+ u50000 (* (get combined-risk-score risk-data) u1000))
    u100000 ;; Default rate
  )
)

;; Get risk multiplier based on coverage type
(define-private (get-risk-multiplier (coverage-type uint))
  (if (is-eq coverage-type COVERAGE_BASIC)
    u1
    (if (is-eq coverage-type COVERAGE_STANDARD)
      u2
      (if (is-eq coverage-type COVERAGE_PREMIUM)
        u3
        u4 ;; COVERAGE_FULL
      )
    )
  )
)

;; Calculate claim payout based on coverage type
(define-private (calculate-claim-payout (coverage-amount uint) (coverage-type uint) (claim-type (string-ascii 20)))
  (let
    (
      (payout-percentage (get-payout-percentage coverage-type claim-type))
    )
    (/ (* coverage-amount payout-percentage) u10000)
  )
)

;; Get payout percentage based on coverage and claim type
(define-private (get-payout-percentage (coverage-type uint) (claim-type (string-ascii 20)))
  (if (is-eq coverage-type COVERAGE_BASIC)
    BASIC_PAYOUT_PCT
    (if (is-eq coverage-type COVERAGE_STANDARD)
      STANDARD_PAYOUT_PCT
      (if (is-eq coverage-type COVERAGE_PREMIUM)
        PREMIUM_PAYOUT_PCT
        FULL_PAYOUT_PCT
      )
    )
  )
)

;; Check if auto-processing is enabled
(define-private (get-auto-process-enabled (event-id uint))
  (match (map-get? trigger-config { event-id: event-id })
    config (get auto-process config)
    false
  )
)

;; Placeholder functions for oracle integration
(define-private (check-weather-cancellation (event-id uint))
  ;; Would integrate with weather-venue-oracle contract
  false
)

(define-private (check-injury-cancellation (event-id uint))
  ;; Would integrate with player-injury-tracker contract
  false
)

(define-private (check-venue-cancellation (event-id uint))
  ;; Would check venue operational status
  false
)
