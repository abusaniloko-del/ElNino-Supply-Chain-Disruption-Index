;; Port Logistics Contract
;; Tracks AIS vessel queue lengths and dwell time indicators
;; Monitors real-time port congestion levels across major trade hubs

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-port-id (err u201))
(define-constant err-invalid-queue-length (err u202))
(define-constant err-invalid-dwell-time (err u203))
(define-constant err-port-not-found (err u204))
(define-constant err-unauthorized (err u205))
(define-constant err-invalid-congestion-level (err u206))

;; Congestion level classifications
(define-constant CONGESTION-LOW u1)
(define-constant CONGESTION-MODERATE u2)
(define-constant CONGESTION-HIGH u3)
(define-constant CONGESTION-CRITICAL u4)

;; Threshold constants (in deciseconds for dwell time, vessel count for queue)
(define-constant QUEUE-THRESHOLD-MODERATE u10)
(define-constant QUEUE-THRESHOLD-HIGH u25)
(define-constant QUEUE-THRESHOLD-CRITICAL u50)
(define-constant DWELL-THRESHOLD-MODERATE u30) ;; 3 days in decihours
(define-constant DWELL-THRESHOLD-HIGH u50) ;; 5 days
(define-constant DWELL-THRESHOLD-CRITICAL u70) ;; 7 days

;; Data structures
(define-map port-registry
  { port-id: (string-ascii 20) }
  {
    port-name: (string-ascii 100),
    country-code: (string-ascii 3),
    active: bool,
    registered-at: uint
  }
)

(define-map port-congestion-data
  { port-id: (string-ascii 20), timestamp: uint }
  {
    vessel-queue-length: uint,
    avg-dwell-time: uint,
    congestion-level: uint,
    container-throughput: uint,
    updated-by: principal,
    data-source: (string-ascii 50)
  }
)

(define-map port-latest-data
  { port-id: (string-ascii 20) }
  {
    latest-queue: uint,
    latest-dwell: uint,
    latest-congestion: uint,
    last-update-block: uint,
    alert-triggered: bool
  }
)

(define-map authorized-data-providers principal bool)

;; Data variables
(define-data-var total-ports uint u0)
(define-data-var total-updates uint u0)
(define-data-var high-congestion-ports uint u0)

;; Authorization management
(define-public (add-data-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-data-providers provider true))
  )
)

(define-public (remove-data-provider (provider principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-data-providers provider))
  )
)

(define-read-only (is-authorized-provider (provider principal))
  (default-to false (map-get? authorized-data-providers provider))
)

;; Port registry functions
(define-public (register-port 
  (port-id (string-ascii 20))
  (port-name (string-ascii 100))
  (country-code (string-ascii 3))
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len port-id) u0) err-invalid-port-id)
    
    (map-set port-registry
      { port-id: port-id }
      {
        port-name: port-name,
        country-code: country-code,
        active: true,
        registered-at: stacks-block-height
      }
    )
    
    (var-set total-ports (+ (var-get total-ports) u1))
    (ok true)
  )
)

(define-public (deactivate-port (port-id (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let
      (
        (port-info (unwrap! (map-get? port-registry { port-id: port-id }) err-port-not-found))
      )
      (ok (map-set port-registry
        { port-id: port-id }
        (merge port-info { active: false })
      ))
    )
  )
)

;; Helper function to determine congestion level
(define-private (calculate-congestion-level (queue-length uint) (dwell-time uint))
  (if (or (>= queue-length QUEUE-THRESHOLD-CRITICAL) (>= dwell-time DWELL-THRESHOLD-CRITICAL))
    CONGESTION-CRITICAL
    (if (or (>= queue-length QUEUE-THRESHOLD-HIGH) (>= dwell-time DWELL-THRESHOLD-HIGH))
      CONGESTION-HIGH
      (if (or (>= queue-length QUEUE-THRESHOLD-MODERATE) (>= dwell-time DWELL-THRESHOLD-MODERATE))
        CONGESTION-MODERATE
        CONGESTION-LOW
      )
    )
  )
)

;; Update port congestion data
(define-public (update-port-data
  (port-id (string-ascii 20))
  (vessel-queue uint)
  (dwell-time uint)
  (throughput uint)
  (source (string-ascii 50))
)
  (begin
    (asserts! (or (is-eq tx-sender contract-owner) (is-authorized-provider tx-sender)) err-unauthorized)
    
    (let
      (
        (port-info (unwrap! (map-get? port-registry { port-id: port-id }) err-port-not-found))
        (congestion (calculate-congestion-level vessel-queue dwell-time))
        (current-block stacks-block-height)
      )
      
      (asserts! (get active port-info) err-invalid-port-id)
      (asserts! (<= vessel-queue u1000) err-invalid-queue-length)
      (asserts! (<= dwell-time u200) err-invalid-dwell-time)
      
      ;; Store timestamped data
      (map-set port-congestion-data
        { port-id: port-id, timestamp: current-block }
        {
          vessel-queue-length: vessel-queue,
          avg-dwell-time: dwell-time,
          congestion-level: congestion,
          container-throughput: throughput,
          updated-by: tx-sender,
          data-source: source
        }
      )
      
      ;; Update latest data cache
      (map-set port-latest-data
        { port-id: port-id }
        {
          latest-queue: vessel-queue,
          latest-dwell: dwell-time,
          latest-congestion: congestion,
          last-update-block: current-block,
          alert-triggered: (>= congestion CONGESTION-HIGH)
        }
      )
      
      (var-set total-updates (+ (var-get total-updates) u1))
      
      (ok {
        port: port-id,
        congestion-level: congestion,
        alert: (>= congestion CONGESTION-HIGH)
      })
    )
  )
)

;; Read functions
(define-read-only (get-port-info (port-id (string-ascii 20)))
  (map-get? port-registry { port-id: port-id })
)

(define-read-only (get-port-data (port-id (string-ascii 20)) (timestamp uint))
  (map-get? port-congestion-data { port-id: port-id, timestamp: timestamp })
)

(define-read-only (get-latest-port-data (port-id (string-ascii 20)))
  (map-get? port-latest-data { port-id: port-id })
)

(define-read-only (get-total-ports)
  (ok (var-get total-ports))
)

(define-read-only (get-total-updates)
  (ok (var-get total-updates))
)

(define-read-only (is-port-congested (port-id (string-ascii 20)))
  (match (map-get? port-latest-data { port-id: port-id })
    latest-data (ok (>= (get latest-congestion latest-data) CONGESTION-HIGH))
    err-port-not-found
  )
)

(define-read-only (check-alert-status (port-id (string-ascii 20)))
  (match (map-get? port-latest-data { port-id: port-id })
    latest-data (ok (get alert-triggered latest-data))
    err-port-not-found
  )
)

(define-read-only (get-congestion-level-name (level uint))
  (if (is-eq level CONGESTION-LOW)
    (ok "Low")
    (if (is-eq level CONGESTION-MODERATE)
      (ok "Moderate")
      (if (is-eq level CONGESTION-HIGH)
        (ok "High")
        (if (is-eq level CONGESTION-CRITICAL)
          (ok "Critical")
          err-invalid-congestion-level
        )
      )
    )
  )
)

;; Check if congestion exceeds threshold
(define-read-only (congestion-exceeds-threshold (port-id (string-ascii 20)) (threshold uint))
  (match (map-get? port-latest-data { port-id: port-id })
    latest-data (ok (>= (get latest-congestion latest-data) threshold))
    err-port-not-found
  )
)

;; Initialize contract
(map-set authorized-data-providers contract-owner true)

;; title: port-logistics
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


