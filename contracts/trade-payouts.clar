;; Trade Payouts Contract
;; Parametric insurance that pays when ENSO and congestion thresholds co-occur
;; Manages policy purchases, premium collection, and automated settlements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-insufficient-premium (err u301))
(define-constant err-policy-not-found (err u302))
(define-constant err-policy-expired (err u303))
(define-constant err-policy-inactive (err u304))
(define-constant err-insufficient-pool (err u305))
(define-constant err-already-claimed (err u306))
(define-constant err-conditions-not-met (err u307))
(define-constant err-invalid-coverage (err u308))
(define-constant err-unauthorized (err u309))
(define-constant err-transfer-failed (err u310))

;; Policy status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-EXPIRED u2)
(define-constant STATUS-CLAIMED u3)
(define-constant STATUS-CANCELLED u4)

;; Minimum values
(define-constant MIN-PREMIUM u1000000) ;; 1 STX in microSTX
(define-constant MIN-COVERAGE u5000000) ;; 5 STX
(define-constant PREMIUM-RATE u10) ;; 10% of coverage

;; Data structures
(define-map policies
  { policy-id: uint }
  {
    holder: principal,
    coverage-amount: uint,
    premium-paid: uint,
    start-block: uint,
    end-block: uint,
    status: uint,
    port-id: (string-ascii 20),
    oni-threshold: int,
    congestion-threshold: uint
  }
)

(define-map policy-claims
  { policy-id: uint }
  {
    claimed-at: uint,
    payout-amount: uint,
    oni-at-claim: int,
    congestion-at-claim: uint,
    claim-block: uint
  }
)

(define-map user-policies
  { holder: principal, index: uint }
  { policy-id: uint }
)

(define-map user-policy-count
  { holder: principal }
  { count: uint }
)

;; Data variables
(define-data-var next-policy-id uint u1)
(define-data-var total-premium-collected uint u0)
(define-data-var total-payouts-distributed uint u0)
(define-data-var active-policies-count uint u0)
(define-data-var premium-pool uint u0)

;; Helper function to calculate required premium
(define-private (calculate-premium (coverage uint))
  (/ (* coverage PREMIUM-RATE) u100)
)

;; Purchase policy
(define-public (purchase-policy
  (coverage-amount uint)
  (duration-blocks uint)
  (port-id (string-ascii 20))
  (oni-threshold int)
  (congestion-threshold uint)
)
  (let
    (
      (policy-id (var-get next-policy-id))
      (required-premium (calculate-premium coverage-amount))
      (holder-count (default-to { count: u0 } (map-get? user-policy-count { holder: tx-sender })))
    )
    
    (asserts! (>= coverage-amount MIN-COVERAGE) err-invalid-coverage)
    (asserts! (>= required-premium MIN-PREMIUM) err-insufficient-premium)
    
    ;; Transfer premium to contract
    (match (stx-transfer? required-premium tx-sender (as-contract tx-sender))
      success
        (begin
          ;; Store policy details
          (map-set policies
            { policy-id: policy-id }
            {
              holder: tx-sender,
              coverage-amount: coverage-amount,
              premium-paid: required-premium,
              start-block: stacks-block-height,
              end-block: (+ stacks-block-height duration-blocks),
              status: STATUS-ACTIVE,
              port-id: port-id,
              oni-threshold: oni-threshold,
              congestion-threshold: congestion-threshold
            }
          )
          
          ;; Track user policies
          (map-set user-policies
            { holder: tx-sender, index: (get count holder-count) }
            { policy-id: policy-id }
          )
          
          (map-set user-policy-count
            { holder: tx-sender }
            { count: (+ (get count holder-count) u1) }
          )
          
          ;; Update contract state
          (var-set next-policy-id (+ policy-id u1))
          (var-set total-premium-collected (+ (var-get total-premium-collected) required-premium))
          (var-set active-policies-count (+ (var-get active-policies-count) u1))
          (var-set premium-pool (+ (var-get premium-pool) required-premium))
          
          (ok {
            policy-id: policy-id,
            premium: required-premium,
            coverage: coverage-amount,
            expires-at: (+ stacks-block-height duration-blocks)
          })
        )
      error err-transfer-failed
    )
  )
)

;; Claim payout when conditions are met
(define-public (claim-payout
  (policy-id uint)
  (current-oni int)
  (current-congestion uint)
)
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-policy-not-found))
      (payout-amount (get coverage-amount policy))
    )
    
    ;; Validate policy status
    (asserts! (is-eq (get status policy) STATUS-ACTIVE) err-policy-inactive)
    (asserts! (is-eq (get holder policy) tx-sender) err-unauthorized)
    (asserts! (<= stacks-block-height (get end-block policy)) err-policy-expired)
    
    ;; Check if already claimed
    (asserts! (is-none (map-get? policy-claims { policy-id: policy-id })) err-already-claimed)
    
    ;; Verify trigger conditions
    (asserts! 
      (or 
        (>= current-oni (get oni-threshold policy))
        (<= current-oni (* (get oni-threshold policy) -1))
      )
      err-conditions-not-met
    )
    (asserts! (>= current-congestion (get congestion-threshold policy)) err-conditions-not-met)
    
    ;; Check pool has sufficient funds
    (asserts! (>= (var-get premium-pool) payout-amount) err-insufficient-pool)
    
    ;; Process payout
    (match (as-contract (stx-transfer? payout-amount tx-sender (get holder policy)))
      success
        (begin
          ;; Record claim
          (map-set policy-claims
            { policy-id: policy-id }
            {
              claimed-at: stacks-block-height,
              payout-amount: payout-amount,
              oni-at-claim: current-oni,
              congestion-at-claim: current-congestion,
              claim-block: stacks-block-height
            }
          )
          
          ;; Update policy status
          (map-set policies
            { policy-id: policy-id }
            (merge policy { status: STATUS-CLAIMED })
          )
          
          ;; Update contract state
          (var-set total-payouts-distributed (+ (var-get total-payouts-distributed) payout-amount))
          (var-set premium-pool (- (var-get premium-pool) payout-amount))
          (var-set active-policies-count (- (var-get active-policies-count) u1))
          
          (ok {
            policy-id: policy-id,
            payout: payout-amount,
            oni: current-oni,
            congestion: current-congestion
          })
        )
      error err-transfer-failed
    )
  )
)

;; Cancel expired policy
(define-public (expire-policy (policy-id uint))
  (let
    (
      (policy (unwrap! (map-get? policies { policy-id: policy-id }) err-policy-not-found))
    )
    
    (asserts! (is-eq (get status policy) STATUS-ACTIVE) err-policy-inactive)
    (asserts! (> stacks-block-height (get end-block policy)) err-policy-not-found)
    
    (map-set policies
      { policy-id: policy-id }
      (merge policy { status: STATUS-EXPIRED })
    )
    
    (var-set active-policies-count (- (var-get active-policies-count) u1))
    
    (ok true)
  )
)

;; Read functions
(define-read-only (get-policy (policy-id uint))
  (map-get? policies { policy-id: policy-id })
)

(define-read-only (get-claim (policy-id uint))
  (map-get? policy-claims { policy-id: policy-id })
)

(define-read-only (get-user-policy-by-index (holder principal) (index uint))
  (map-get? user-policies { holder: holder, index: index })
)

(define-read-only (get-user-policy-count (holder principal))
  (default-to { count: u0 } (map-get? user-policy-count { holder: holder }))
)

(define-read-only (get-premium-pool-balance)
  (ok (var-get premium-pool))
)

(define-read-only (get-total-premium-collected)
  (ok (var-get total-premium-collected))
)

(define-read-only (get-total-payouts-distributed)
  (ok (var-get total-payouts-distributed))
)

(define-read-only (get-active-policies-count)
  (ok (var-get active-policies-count))
)

(define-read-only (calculate-required-premium (coverage uint))
  (ok (calculate-premium coverage))
)

(define-read-only (is-policy-active (policy-id uint))
  (match (map-get? policies { policy-id: policy-id })
    policy (ok (and 
      (is-eq (get status policy) STATUS-ACTIVE)
      (<= stacks-block-height (get end-block policy))
    ))
    err-policy-not-found
  )
)

(define-read-only (check-claim-eligibility
  (policy-id uint)
  (current-oni int)
  (current-congestion uint)
)
  (match (map-get? policies { policy-id: policy-id })
    policy
      (ok (and
        (is-eq (get status policy) STATUS-ACTIVE)
        (<= stacks-block-height (get end-block policy))
        (or 
          (>= current-oni (get oni-threshold policy))
          (<= current-oni (* (get oni-threshold policy) -1))
        )
        (>= current-congestion (get congestion-threshold policy))
      ))
    err-policy-not-found
  )
)

;; title: trade-payouts
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;


