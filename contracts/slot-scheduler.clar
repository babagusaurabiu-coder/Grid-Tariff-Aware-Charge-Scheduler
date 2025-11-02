;; Slot Scheduler
;; Implements fair allocation algorithms and congestion avoidance mechanisms
;; Coordinates charging requests to prevent grid overload while ensuring equitable access

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-SLOT-NOT-FOUND (err u301))
(define-constant ERR-INVALID-TIME (err u302))
(define-constant ERR-SLOT-UNAVAILABLE (err u303))
(define-constant ERR-RESERVATION-EXISTS (err u304))
(define-constant ERR-INSUFFICIENT-CAPACITY (err u305))
(define-constant ERR-INVALID-DURATION (err u306))
(define-constant ERR-FEEDER-OVERLOAD (err u307))
(define-constant ERR-SLOT-EXPIRED (err u308))
(define-constant ERR-ALREADY-CONFIRMED (err u309))

;; Reservation status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-CONFIRMED u1)
(define-constant STATUS-ACTIVE u2)
(define-constant STATUS-COMPLETED u3)
(define-constant STATUS-CANCELLED u4)

;; Priority levels
(define-constant PRIORITY-LOW u0)
(define-constant PRIORITY-NORMAL u1)
(define-constant PRIORITY-HIGH u2)
(define-constant PRIORITY-CRITICAL u3)

;; Data Variables
(define-data-var next-reservation-id uint u1)
(define-data-var next-slot-id uint u1)
(define-data-var max-concurrent-slots uint u10)
(define-data-var slot-duration-blocks uint u144) ;; ~1 day
(define-data-var congestion-threshold uint u80) ;; 80% utilization

;; Data Maps
(define-map reservations
  { reservation-id: uint }
  {
    user: principal,
    feeder-id: uint,
    slot-id: uint,
    start-time: uint,
    end-time: uint,
    duration: uint,
    power-requirement: uint,
    priority: uint,
    status: uint,
    created-at: uint,
    confirmed-at: (optional uint),
    estimated-cost: uint
  }
)

(define-map charging-slots
  { slot-id: uint }
  {
    feeder-id: uint,
    start-block: uint,
    end-block: uint,
    allocated-capacity: uint,
    available-capacity: uint,
    active: bool,
    reservation-count: uint
  }
)

(define-map feeder-schedule
  { feeder-id: uint, time-block: uint }
  {
    total-allocated: uint,
    available-capacity: uint,
    reservation-ids: (list 10 uint)
  }
)

(define-map user-reservations
  { user: principal }
  {
    active-reservations: uint,
    total-reservations: uint,
    cancelled-count: uint,
    completed-count: uint
  }
)

(define-map priority-queue
  { feeder-id: uint, priority: uint }
  {
    queue-length: uint,
    next-available-slot: uint
  }
)

;; Private Functions
(define-private (check-feeder-capacity (feeder-id uint) (time-block uint) (power-req uint))
  (match (map-get? feeder-schedule { feeder-id: feeder-id, time-block: time-block })
    schedule (>= (get available-capacity schedule) power-req)
    true ;; No existing schedule means capacity available
  )
)

(define-private (update-user-stats (user principal) (increment bool))
  (let (
    (current-stats (default-to 
      { active-reservations: u0, total-reservations: u0, cancelled-count: u0, completed-count: u0 }
      (map-get? user-reservations { user: user })
    ))
  )
    (map-set user-reservations
      { user: user }
      (if increment
        (merge current-stats { 
          active-reservations: (+ (get active-reservations current-stats) u1),
          total-reservations: (+ (get total-reservations current-stats) u1)
        })
        (merge current-stats {
          active-reservations: (if (> (get active-reservations current-stats) u0)
            (- (get active-reservations current-stats) u1)
            u0
          )
        })
      )
    )
  )
)

;; Public Functions
(define-public (request-slot 
    (feeder-id uint) 
    (start-time uint) 
    (duration uint) 
    (power-requirement uint)
    (priority uint)
  )
  (let (
    (reservation-id (var-get next-reservation-id))
    (end-time (+ start-time duration))
  )
    (asserts! (> duration u0) ERR-INVALID-DURATION)
    (asserts! (> power-requirement u0) ERR-INVALID-DURATION)
    (asserts! (>= start-time stacks-block-height) ERR-INVALID-TIME)
    (asserts! (<= priority PRIORITY-CRITICAL) ERR-NOT-AUTHORIZED)
    (asserts! (check-feeder-capacity feeder-id start-time power-requirement) ERR-INSUFFICIENT-CAPACITY)
    
    ;; Create reservation
    (map-set reservations
      { reservation-id: reservation-id }
      {
        user: tx-sender,
        feeder-id: feeder-id,
        slot-id: u0, ;; Will be assigned on confirmation
        start-time: start-time,
        end-time: end-time,
        duration: duration,
        power-requirement: power-requirement,
        priority: priority,
        status: STATUS-PENDING,
        created-at: stacks-block-height,
        confirmed-at: none,
        estimated-cost: u0 ;; Will be calculated
      }
    )
    
    ;; Update user stats
    (update-user-stats tx-sender true)
    
    (var-set next-reservation-id (+ reservation-id u1))
    (ok reservation-id)
  )
)

(define-public (confirm-reservation (reservation-id uint))
  (let (
    (reservation (unwrap! (map-get? reservations { reservation-id: reservation-id }) ERR-SLOT-NOT-FOUND))
    (slot-id (var-get next-slot-id))
  )
    (asserts! (is-eq tx-sender (get user reservation)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status reservation) STATUS-PENDING) ERR-ALREADY-CONFIRMED)
    (asserts! (>= (get start-time reservation) stacks-block-height) ERR-SLOT-EXPIRED)
    
    ;; Create slot
    (map-set charging-slots
      { slot-id: slot-id }
      {
        feeder-id: (get feeder-id reservation),
        start-block: (get start-time reservation),
        end-block: (get end-time reservation),
        allocated-capacity: (get power-requirement reservation),
        available-capacity: u0,
        active: true,
        reservation-count: u1
      }
    )
    
    ;; Update reservation
    (map-set reservations
      { reservation-id: reservation-id }
      (merge reservation {
        slot-id: slot-id,
        status: STATUS-CONFIRMED,
        confirmed-at: (some stacks-block-height)
      })
    )
    
    ;; Update feeder schedule
    (map-set feeder-schedule
      { feeder-id: (get feeder-id reservation), time-block: (get start-time reservation) }
      {
        total-allocated: (get power-requirement reservation),
        available-capacity: u0,
        reservation-ids: (list reservation-id)
      }
    )
    
    (var-set next-slot-id (+ slot-id u1))
    (ok slot-id)
  )
)

(define-public (cancel-slot (reservation-id uint))
  (let (
    (reservation (unwrap! (map-get? reservations { reservation-id: reservation-id }) ERR-SLOT-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get user reservation)) ERR-NOT-AUTHORIZED)
    (asserts! (or 
      (is-eq (get status reservation) STATUS-PENDING)
      (is-eq (get status reservation) STATUS-CONFIRMED)
    ) ERR-NOT-AUTHORIZED)
    
    ;; Update reservation status
    (map-set reservations
      { reservation-id: reservation-id }
      (merge reservation { status: STATUS-CANCELLED })
    )
    
    ;; Update user stats
    (update-user-stats tx-sender false)
    
    (ok true)
  )
)

(define-public (start-charging (reservation-id uint))
  (let (
    (reservation (unwrap! (map-get? reservations { reservation-id: reservation-id }) ERR-SLOT-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get user reservation)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status reservation) STATUS-CONFIRMED) ERR-NOT-AUTHORIZED)
    (asserts! (>= stacks-block-height (get start-time reservation)) ERR-INVALID-TIME)
    
    (ok (map-set reservations
      { reservation-id: reservation-id }
      (merge reservation { status: STATUS-ACTIVE })
    ))
  )
)

(define-public (complete-charging (reservation-id uint))
  (let (
    (reservation (unwrap! (map-get? reservations { reservation-id: reservation-id }) ERR-SLOT-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get user reservation)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status reservation) STATUS-ACTIVE) ERR-NOT-AUTHORIZED)
    
    (map-set reservations
      { reservation-id: reservation-id }
      (merge reservation { status: STATUS-COMPLETED })
    )
    
    ;; Update user stats
    (let (
      (user-stats (unwrap! (map-get? user-reservations { user: tx-sender }) ERR-NOT-AUTHORIZED))
    )
      (map-set user-reservations
        { user: tx-sender }
        (merge user-stats {
          active-reservations: (if (> (get active-reservations user-stats) u0)
            (- (get active-reservations user-stats) u1)
            u0
          ),
          completed-count: (+ (get completed-count user-stats) u1)
        })
      )
    )
    
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-reservation (reservation-id uint))
  (ok (unwrap! (map-get? reservations { reservation-id: reservation-id }) ERR-SLOT-NOT-FOUND))
)

(define-read-only (get-slot-info (slot-id uint))
  (ok (unwrap! (map-get? charging-slots { slot-id: slot-id }) ERR-SLOT-NOT-FOUND))
)

(define-read-only (get-feeder-schedule-info (feeder-id uint) (time-block uint))
  (ok (map-get? feeder-schedule { feeder-id: feeder-id, time-block: time-block }))
)

(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-reservations { user: user }))
)

(define-read-only (check-slot-availability (feeder-id uint) (time-block uint) (power-req uint))
  (ok (check-feeder-capacity feeder-id time-block power-req))
)

(define-read-only (get-congestion-level (feeder-id uint) (time-block uint))
  (match (map-get? feeder-schedule { feeder-id: feeder-id, time-block: time-block })
    schedule (ok (get total-allocated schedule))
    (ok u0)
  )
)

(define-read-only (is-slot-available (feeder-id uint) (time-block uint))
  (match (map-get? feeder-schedule { feeder-id: feeder-id, time-block: time-block })
    schedule (ok (> (get available-capacity schedule) u0))
    (ok true)
  )
)

;; title: slot-scheduler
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

