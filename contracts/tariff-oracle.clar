;; Tariff Oracle
;; Manages time-of-use (TOU) and real-time electricity pricing with versioning support
;; Provides reliable, verifiable pricing information for optimal charging cost calculations

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-PRICE (err u201))
(define-constant ERR-SCHEDULE-NOT-FOUND (err u202))
(define-constant ERR-INVALID-TIME-PERIOD (err u203))
(define-constant ERR-PRICE-NOT-FOUND (err u204))
(define-constant ERR-INVALID-VERSION (err u205))
(define-constant ERR-ORACLE-EXISTS (err u206))

;; Time period constants (in hours, 24-hour format)
(define-constant PERIOD-OFF-PEAK u0)
(define-constant PERIOD-MID-PEAK u1)
(define-constant PERIOD-ON-PEAK u2)
(define-constant PERIOD-SUPER-OFF-PEAK u3)

;; Data Variables
(define-data-var next-schedule-id uint u1)
(define-data-var next-price-id uint u1)
(define-data-var current-schedule-version uint u1)
(define-data-var contract-owner principal tx-sender)
(define-data-var update-interval uint u144) ;; approximately 1 day in blocks

;; Data Maps
(define-map tou-schedules
  { schedule-id: uint }
  {
    version: uint,
    effective-from: uint,
    effective-until: uint,
    off-peak-rate: uint,
    mid-peak-rate: uint,
    on-peak-rate: uint,
    super-off-peak-rate: uint,
    created-by: principal,
    created-at: uint,
    active: bool
  }
)

(define-map time-period-mappings
  { hour: uint }
  { period: uint }
)

(define-map realtime-prices
  { price-id: uint }
  {
    price-per-kwh: uint,
    timestamp: uint,
    block-number: uint,
    publisher: principal,
    verified: bool,
    data-source: (string-ascii 50)
  }
)

(define-map price-history
  { timestamp: uint }
  {
    price-id: uint,
    price: uint,
    period: uint
  }
)

(define-map authorized-publishers
  { publisher: principal }
  {
    authorized: bool,
    authorization-level: uint,
    authorized-at: uint
  }
)

;; Initialization - set default time period mappings
(define-private (initialize-time-periods)
  (begin
    ;; Super Off-Peak: 12 AM - 6 AM (hours 0-5)
    (map-set time-period-mappings { hour: u0 } { period: PERIOD-SUPER-OFF-PEAK })
    (map-set time-period-mappings { hour: u1 } { period: PERIOD-SUPER-OFF-PEAK })
    (map-set time-period-mappings { hour: u2 } { period: PERIOD-SUPER-OFF-PEAK })
    (map-set time-period-mappings { hour: u3 } { period: PERIOD-SUPER-OFF-PEAK })
    (map-set time-period-mappings { hour: u4 } { period: PERIOD-SUPER-OFF-PEAK })
    (map-set time-period-mappings { hour: u5 } { period: PERIOD-SUPER-OFF-PEAK })
    
    ;; Off-Peak: 6 AM - 11 AM and 9 PM - 12 AM (hours 6-10, 21-23)
    (map-set time-period-mappings { hour: u6 } { period: PERIOD-OFF-PEAK })
    (map-set time-period-mappings { hour: u7 } { period: PERIOD-OFF-PEAK })
    (map-set time-period-mappings { hour: u8 } { period: PERIOD-OFF-PEAK })
    (map-set time-period-mappings { hour: u9 } { period: PERIOD-OFF-PEAK })
    (map-set time-period-mappings { hour: u10 } { period: PERIOD-OFF-PEAK })
    (map-set time-period-mappings { hour: u21 } { period: PERIOD-OFF-PEAK })
    (map-set time-period-mappings { hour: u22 } { period: PERIOD-OFF-PEAK })
    (map-set time-period-mappings { hour: u23 } { period: PERIOD-OFF-PEAK })
    
    ;; Mid-Peak: 11 AM - 5 PM (hours 11-16)
    (map-set time-period-mappings { hour: u11 } { period: PERIOD-MID-PEAK })
    (map-set time-period-mappings { hour: u12 } { period: PERIOD-MID-PEAK })
    (map-set time-period-mappings { hour: u13 } { period: PERIOD-MID-PEAK })
    (map-set time-period-mappings { hour: u14 } { period: PERIOD-MID-PEAK })
    (map-set time-period-mappings { hour: u15 } { period: PERIOD-MID-PEAK })
    (map-set time-period-mappings { hour: u16 } { period: PERIOD-MID-PEAK })
    
    ;; On-Peak: 5 PM - 9 PM (hours 17-20)
    (map-set time-period-mappings { hour: u17 } { period: PERIOD-ON-PEAK })
    (map-set time-period-mappings { hour: u18 } { period: PERIOD-ON-PEAK })
    (map-set time-period-mappings { hour: u19 } { period: PERIOD-ON-PEAK })
    (map-set time-period-mappings { hour: u20 } { period: PERIOD-ON-PEAK })
    true
  )
)

;; Publisher Management
(define-public (authorize-publisher (publisher principal) (auth-level uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-publishers
      { publisher: publisher }
      {
        authorized: true,
        authorization-level: auth-level,
        authorized-at: stacks-block-height
      }
    ))
  )
)

(define-public (revoke-publisher (publisher principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (ok (map-delete authorized-publishers { publisher: publisher }))
  )
)

;; TOU Schedule Management
(define-public (publish-tou-schedule 
    (effective-from uint) 
    (effective-until uint)
    (off-peak uint)
    (mid-peak uint)
    (on-peak uint)
    (super-off-peak uint)
  )
  (let (
    (schedule-id (var-get next-schedule-id))
    (current-version (var-get current-schedule-version))
    (publisher-auth (unwrap! (map-get? authorized-publishers { publisher: tx-sender }) ERR-NOT-AUTHORIZED))
  )
    (asserts! (get authorized publisher-auth) ERR-NOT-AUTHORIZED)
    (asserts! (and (> off-peak u0) (> mid-peak u0) (> on-peak u0) (> super-off-peak u0)) ERR-INVALID-PRICE)
    (asserts! (< effective-from effective-until) ERR-INVALID-TIME-PERIOD)
    
    (map-set tou-schedules
      { schedule-id: schedule-id }
      {
        version: current-version,
        effective-from: effective-from,
        effective-until: effective-until,
        off-peak-rate: off-peak,
        mid-peak-rate: mid-peak,
        on-peak-rate: on-peak,
        super-off-peak-rate: super-off-peak,
        created-by: tx-sender,
        created-at: stacks-block-height,
        active: true
      }
    )
    
    (var-set next-schedule-id (+ schedule-id u1))
    (var-set current-schedule-version (+ current-version u1))
    (ok schedule-id)
  )
)

;; Real-time Price Updates
(define-public (update-realtime-price (price-per-kwh uint) (data-source (string-ascii 50)))
  (let (
    (price-id (var-get next-price-id))
    (publisher-auth (unwrap! (map-get? authorized-publishers { publisher: tx-sender }) ERR-NOT-AUTHORIZED))
    (current-time stacks-block-height)
  )
    (asserts! (get authorized publisher-auth) ERR-NOT-AUTHORIZED)
    (asserts! (> price-per-kwh u0) ERR-INVALID-PRICE)
    
    (map-set realtime-prices
      { price-id: price-id }
      {
        price-per-kwh: price-per-kwh,
        timestamp: current-time,
        block-number: current-time,
        publisher: tx-sender,
        verified: true,
        data-source: data-source
      }
    )
    
    (map-set price-history
      { timestamp: current-time }
      {
        price-id: price-id,
        price: price-per-kwh,
        period: (get-time-period-now)
      }
    )
    
    (var-set next-price-id (+ price-id u1))
    (ok price-id)
  )
)

;; Read-only Functions
(define-read-only (get-current-rate (hour uint))
  (let (
    (schedule-id (- (var-get next-schedule-id) u1))
    (schedule (unwrap! (map-get? tou-schedules { schedule-id: schedule-id }) ERR-SCHEDULE-NOT-FOUND))
    (period (get-time-period hour))
  )
    (asserts! (get active schedule) ERR-SCHEDULE-NOT-FOUND)
    (ok (if (is-eq period PERIOD-OFF-PEAK)
      (get off-peak-rate schedule)
      (if (is-eq period PERIOD-MID-PEAK)
        (get mid-peak-rate schedule)
        (if (is-eq period PERIOD-ON-PEAK)
          (get on-peak-rate schedule)
          (get super-off-peak-rate schedule)
        )
      )
    ))
  )
)

(define-read-only (get-tou-schedule (schedule-id uint))
  (ok (unwrap! (map-get? tou-schedules { schedule-id: schedule-id }) ERR-SCHEDULE-NOT-FOUND))
)

(define-read-only (get-realtime-price (price-id uint))
  (ok (unwrap! (map-get? realtime-prices { price-id: price-id }) ERR-PRICE-NOT-FOUND))
)

(define-read-only (get-latest-realtime-price)
  (let (
    (price-id (- (var-get next-price-id) u1))
  )
    (ok (unwrap! (map-get? realtime-prices { price-id: price-id }) ERR-PRICE-NOT-FOUND))
  )
)

(define-read-only (get-time-period (hour uint))
  (default-to PERIOD-OFF-PEAK (get period (map-get? time-period-mappings { hour: hour })))
)

(define-read-only (get-time-period-now)
  ;; Simplified - returns mid-peak as default
  PERIOD-MID-PEAK
)

(define-read-only (get-price-history (timestamp uint))
  (ok (map-get? price-history { timestamp: timestamp }))
)

(define-read-only (is-publisher-authorized (publisher principal))
  (match (map-get? authorized-publishers { publisher: publisher })
    auth-info (ok (get authorized auth-info))
    (ok false)
  )
)

(define-read-only (calculate-cost (kwh uint) (hour uint))
  (let (
    (rate (unwrap! (get-current-rate hour) ERR-SCHEDULE-NOT-FOUND))
  )
    (ok (* kwh rate))
  )
)

;; Initialize on deployment
(initialize-time-periods)

;; title: tariff-oracle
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

