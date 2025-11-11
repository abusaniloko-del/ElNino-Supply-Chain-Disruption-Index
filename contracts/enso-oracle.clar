;; ENSO Oracle Contract
;; Manages El Nino Southern Oscillation data including Nino 3.4 Index and ONI
;; Provides probabilistic outlooks and historical data storage

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-oni (err u101))
(define-constant err-invalid-probability (err u102))
(define-constant err-data-not-found (err u103))
(define-constant err-invalid-month (err u104))
(define-constant err-unauthorized (err u105))

;; ENSO phase classifications
(define-constant PHASE-EL-NINO u1)
(define-constant PHASE-LA-NINA u2)
(define-constant PHASE-NEUTRAL u3)

;; Data maps
(define-map enso-monthly-data
  { year: uint, month: uint }
  {
    oni: int,
    nino34-index: int,
    phase: uint,
    updated-at: uint,
    data-source: (string-ascii 50)
  }
)

(define-map probabilistic-outlooks
  { forecast-month: uint, forecast-year: uint }
  {
    el-nino-probability: uint,
    la-nina-probability: uint,
    neutral-probability: uint,
    confidence-level: uint,
    issued-at: uint
  }
)

(define-map authorized-updaters principal bool)

;; Data variables
(define-data-var latest-oni int 0)
(define-data-var latest-phase uint PHASE-NEUTRAL)
(define-data-var latest-update-block uint u0)
(define-data-var total-updates uint u0)

;; Authorization functions
(define-public (add-authorized-updater (updater principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-updaters updater true))
  )
)

(define-public (remove-authorized-updater (updater principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-updaters updater))
  )
)

(define-read-only (is-authorized (updater principal))
  (default-to false (map-get? authorized-updaters updater))
)

;; Helper function to classify ENSO phase based on ONI
(define-private (classify-phase (oni-value int))
  (if (>= oni-value 50)
    PHASE-EL-NINO
    (if (<= oni-value -50)
      PHASE-LA-NINA
      PHASE-NEUTRAL
    )
  )
)

;; Update monthly ENSO data
(define-public (update-monthly-data 
  (year uint) 
  (month uint) 
  (oni int) 
  (nino34 int) 
  (source (string-ascii 50))
)
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized tx-sender)) err-unauthorized)
    (asserts! (and (>= month u1) (<= month u12)) err-invalid-month)
    (asserts! (and (>= oni -300) (<= oni 300)) err-invalid-oni)
    
    (let
      (
        (phase (classify-phase oni))
      )
      (map-set enso-monthly-data
        { year: year, month: month }
        {
          oni: oni,
          nino34-index: nino34,
          phase: phase,
          updated-at: stacks-block-height,
          data-source: source
        }
      )
      
      (var-set latest-oni oni)
      (var-set latest-phase phase)
      (var-set latest-update-block stacks-block-height)
      (var-set total-updates (+ (var-get total-updates) u1))
      
      (ok { oni: oni, phase: phase, block: stacks-block-height })
    )
  )
)

;; Update probabilistic outlook
(define-public (update-outlook
  (forecast-month uint)
  (forecast-year uint)
  (el-nino-prob uint)
  (la-nina-prob uint)
  (neutral-prob uint)
  (confidence uint)
)
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized tx-sender)) err-unauthorized)
    (asserts! (and (>= forecast-month u1) (<= forecast-month u12)) err-invalid-month)
    (asserts! (<= el-nino-prob u100) err-invalid-probability)
    (asserts! (<= la-nina-prob u100) err-invalid-probability)
    (asserts! (<= neutral-prob u100) err-invalid-probability)
    (asserts! (is-eq (+ (+ el-nino-prob la-nina-prob) neutral-prob) u100) err-invalid-probability)
    (asserts! (<= confidence u100) err-invalid-probability)
    
    (ok (map-set probabilistic-outlooks
      { forecast-month: forecast-month, forecast-year: forecast-year }
      {
        el-nino-probability: el-nino-prob,
        la-nina-probability: la-nina-prob,
        neutral-probability: neutral-prob,
        confidence-level: confidence,
        issued-at: stacks-block-height
      }
    ))
  )
)

;; Read functions
(define-read-only (get-monthly-data (year uint) (month uint))
  (map-get? enso-monthly-data { year: year, month: month })
)

(define-read-only (get-outlook (forecast-month uint) (forecast-year uint))
  (map-get? probabilistic-outlooks { forecast-month: forecast-month, forecast-year: forecast-year })
)

(define-read-only (get-latest-oni)
  (ok (var-get latest-oni))
)

(define-read-only (get-latest-phase)
  (ok (var-get latest-phase))
)

(define-read-only (get-latest-update-block)
  (ok (var-get latest-update-block))
)

(define-read-only (get-total-updates)
  (ok (var-get total-updates))
)

(define-read-only (is-el-nino-active)
  (ok (is-eq (var-get latest-phase) PHASE-EL-NINO))
)

(define-read-only (is-la-nina-active)
  (ok (is-eq (var-get latest-phase) PHASE-LA-NINA))
)

(define-read-only (is-neutral-phase)
  (ok (is-eq (var-get latest-phase) PHASE-NEUTRAL))
)

;; Check if ONI exceeds threshold (for trade disruption assessment)
(define-read-only (oni-exceeds-threshold (threshold int))
  (ok (or (>= (var-get latest-oni) threshold) (<= (var-get latest-oni) (* threshold -1))))
)

;; Get phase name as string
(define-read-only (get-phase-name (phase uint))
  (if (is-eq phase PHASE-EL-NINO)
    (ok "El Nino")
    (if (is-eq phase PHASE-LA-NINA)
      (ok "La Nina")
      (if (is-eq phase PHASE-NEUTRAL)
        (ok "Neutral")
        err-data-not-found
      )
    )
  )
)

;; Initialize contract with owner as authorized updater
(map-set authorized-updaters contract-owner true)

;; title: enso-oracle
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


