;; Guard Attendance Tracker Smart Contract
;; Immutable blockchain-based attendance verification with GPS timestamps

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-checkpoint-inactive (err u105))
(define-constant err-location-mismatch (err u106))
(define-constant err-shift-not-active (err u107))
(define-constant err-duplicate-attendance (err u108))
(define-constant err-invalid-coordinates (err u109))

;; GPS coordinate precision multiplier (6 decimal places)
(define-constant coordinate-multiplier 1000000)

;; Maximum acceptable distance in meters for check-in
(define-constant max-distance-meters u100)

;; Minimum time between check-ins at same checkpoint (blocks)
(define-constant min-checkin-interval u6)

;; Data Variables
(define-data-var checkpoint-nonce uint u0)
(define-data-var attendance-nonce uint u0)
(define-data-var shift-nonce uint u0)

;; Data Maps

;; Checkpoint storage: physical locations where guards must verify attendance
(define-map checkpoints
  uint
  {
    checkpoint-id: uint,
    name: (string-ascii 100),
    description: (string-ascii 200),
    latitude: int,
    longitude: int,
    radius-meters: uint,
    is-active: bool,
    created-at: uint,
    total-checkins: uint
  }
)

;; Attendance records: immutable check-in logs with GPS verification
(define-map attendance-records
  uint
  {
    record-id: uint,
    guard: principal,
    checkpoint-id: uint,
    shift-id: uint,
    checkin-block: uint,
    latitude: int,
    longitude: int,
    verified: bool
  }
)

;; Guard shifts: duty period tracking
(define-map shifts
  uint
  {
    shift-id: uint,
    guard: principal,
    start-block: uint,
    end-block: (optional uint),
    status: (string-ascii 20),
    total-checkins: uint,
    created-by: principal
  }
)

;; Guard attendance history index
(define-map guard-attendance-index
  { guard: principal, index: uint }
  uint
)

(define-map guard-attendance-count
  principal
  uint
)

;; Checkpoint attendance index
(define-map checkpoint-attendance-index
  { checkpoint-id: uint, index: uint }
  uint
)

(define-map checkpoint-attendance-count
  uint
  uint
)

;; Last checkin tracking to prevent duplicates
(define-map last-checkin
  { guard: principal, checkpoint-id: uint }
  uint
)

;; Active shift per guard
(define-map active-guard-shift
  principal
  uint
)

;; Private Functions

;; Calculate absolute value
(define-private (abs (value int))
  (if (< value 0)
    (* value -1)
    value
  )
)

;; Calculate squared value for distance computation
(define-private (square (value int))
  (* value value)
)

;; Validate GPS coordinates (latitude: -90 to 90, longitude: -180 to 180)
(define-private (validate-coordinates (lat int) (lon int))
  (and
    (and (>= lat (* -90 coordinate-multiplier)) (<= lat (* 90 coordinate-multiplier)))
    (and (>= lon (* -180 coordinate-multiplier)) (<= lon (* 180 coordinate-multiplier)))
  )
)

;; Calculate approximate distance between two GPS points (simplified)
;; Returns distance in meters (approximate)
(define-private (calculate-gps-distance (lat1 int) (lon1 int) (lat2 int) (lon2 int))
  (let
    (
      (lat-diff (abs (- lat1 lat2)))
      (lon-diff (abs (- lon1 lon2)))
      (lat-meters (/ (* lat-diff 111320) coordinate-multiplier))
      (lon-meters (/ (* lon-diff 111320) coordinate-multiplier))
    )
    ;; Simplified Pythagorean distance - returns uint
    (to-uint (sqrti (+ (square lat-meters) (square lon-meters))))
  )
)

;; Verify if location is within acceptable checkpoint radius
(define-private (verify-location-proximity (checkpoint-id uint) (lat int) (lon int))
  (match (map-get? checkpoints checkpoint-id)
    checkpoint
    (let
      (
        (distance (calculate-gps-distance 
                    (get latitude checkpoint)
                    (get longitude checkpoint)
                    lat
                    lon))
      )
      (<= distance (get radius-meters checkpoint))
    )
    false
  )
)

;; Public Functions

;; Initialize a new checkpoint location
(define-public (initialize-checkpoint 
                (name (string-ascii 100))
                (description (string-ascii 200))
                (latitude int)
                (longitude int)
                (radius-meters uint))
  (let
    (
      (new-checkpoint-id (+ (var-get checkpoint-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (validate-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (> radius-meters u0) err-invalid-input)
    
    (map-set checkpoints new-checkpoint-id
      {
        checkpoint-id: new-checkpoint-id,
        name: name,
        description: description,
        latitude: latitude,
        longitude: longitude,
        radius-meters: radius-meters,
        is-active: true,
        created-at: stacks-block-height,
        total-checkins: u0
      }
    )
    
    (var-set checkpoint-nonce new-checkpoint-id)
    (ok new-checkpoint-id)
  )
)

;; Update checkpoint active status
(define-public (update-checkpoint-status (checkpoint-id uint) (is-active bool))
  (let
    (
      (checkpoint (unwrap! (map-get? checkpoints checkpoint-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set checkpoints checkpoint-id
      (merge checkpoint { is-active: is-active })
    )
    
    (ok true)
  )
)

;; Create a new shift for a guard
(define-public (create-shift (guard principal))
  (let
    (
      (new-shift-id (+ (var-get shift-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set shifts new-shift-id
      {
        shift-id: new-shift-id,
        guard: guard,
        start-block: stacks-block-height,
        end-block: none,
        status: "active",
        total-checkins: u0,
        created-by: tx-sender
      }
    )
    
    (map-set active-guard-shift guard new-shift-id)
    (var-set shift-nonce new-shift-id)
    (ok new-shift-id)
  )
)

;; End an active shift
(define-public (end-shift (shift-id uint))
  (let
    (
      (shift (unwrap! (map-get? shifts shift-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status shift) "active") err-shift-not-active)
    
    (map-set shifts shift-id
      (merge shift 
        { 
          status: "completed",
          end-block: (some stacks-block-height)
        }
      )
    )
    
    (map-delete active-guard-shift (get guard shift))
    (ok true)
  )
)

;; Record guard attendance at checkpoint with GPS verification
(define-public (record-attendance (checkpoint-id uint) (latitude int) (longitude int))
  (let
    (
      (checkpoint (unwrap! (map-get? checkpoints checkpoint-id) err-not-found))
      (shift-id (unwrap! (map-get? active-guard-shift tx-sender) err-shift-not-active))
      (shift (unwrap! (map-get? shifts shift-id) err-not-found))
      (new-record-id (+ (var-get attendance-nonce) u1))
      (last-checkin-block (default-to u0 (map-get? last-checkin { guard: tx-sender, checkpoint-id: checkpoint-id })))
      (guard-count (default-to u0 (map-get? guard-attendance-count tx-sender)))
      (checkpoint-count (default-to u0 (map-get? checkpoint-attendance-count checkpoint-id)))
    )
    ;; Validations
    (asserts! (get is-active checkpoint) err-checkpoint-inactive)
    (asserts! (validate-coordinates latitude longitude) err-invalid-coordinates)
    (asserts! (> (- stacks-block-height last-checkin-block) min-checkin-interval) err-duplicate-attendance)
    
    ;; Verify location proximity
    (asserts! (verify-location-proximity checkpoint-id latitude longitude) err-location-mismatch)
    
    ;; Create attendance record
    (map-set attendance-records new-record-id
      {
        record-id: new-record-id,
        guard: tx-sender,
        checkpoint-id: checkpoint-id,
        shift-id: shift-id,
        checkin-block: stacks-block-height,
        latitude: latitude,
        longitude: longitude,
        verified: true
      }
    )
    
    ;; Update indices
    (map-set guard-attendance-index 
      { guard: tx-sender, index: guard-count }
      new-record-id
    )
    (map-set guard-attendance-count tx-sender (+ guard-count u1))
    
    (map-set checkpoint-attendance-index
      { checkpoint-id: checkpoint-id, index: checkpoint-count }
      new-record-id
    )
    (map-set checkpoint-attendance-count checkpoint-id (+ checkpoint-count u1))
    
    ;; Update last checkin
    (map-set last-checkin 
      { guard: tx-sender, checkpoint-id: checkpoint-id }
      stacks-block-height
    )
    
    ;; Update checkpoint and shift totals
    (map-set checkpoints checkpoint-id
      (merge checkpoint { total-checkins: (+ (get total-checkins checkpoint) u1) })
    )
    
    (map-set shifts shift-id
      (merge shift { total-checkins: (+ (get total-checkins shift) u1) })
    )
    
    (var-set attendance-nonce new-record-id)
    (ok new-record-id)
  )
)

;; Read-only Functions

;; Get checkpoint details
(define-read-only (get-checkpoint-details (checkpoint-id uint))
  (ok (unwrap! (map-get? checkpoints checkpoint-id) err-not-found))
)

;; Get attendance record
(define-read-only (get-attendance-record (record-id uint))
  (ok (unwrap! (map-get? attendance-records record-id) err-not-found))
)

;; Get shift details
(define-read-only (get-shift-details (shift-id uint))
  (ok (unwrap! (map-get? shifts shift-id) err-not-found))
)

;; Get guard's active shift
(define-read-only (get-guard-active-shift (guard principal))
  (ok (map-get? active-guard-shift guard))
)

;; Get total attendance count for a guard
(define-read-only (get-guard-attendance-count (guard principal))
  (ok (default-to u0 (map-get? guard-attendance-count guard)))
)

;; Get attendance record ID by guard and index
(define-read-only (get-guard-attendance-by-index (guard principal) (index uint))
  (ok (map-get? guard-attendance-index { guard: guard, index: index }))
)

;; Get checkpoint attendance count
(define-read-only (get-checkpoint-attendance-count (checkpoint-id uint))
  (ok (default-to u0 (map-get? checkpoint-attendance-count checkpoint-id)))
)

;; Get attendance record ID by checkpoint and index
(define-read-only (get-checkpoint-attendance-by-index (checkpoint-id uint) (index uint))
  (ok (map-get? checkpoint-attendance-index { checkpoint-id: checkpoint-id, index: index }))
)

;; Get last checkin block for guard at checkpoint
(define-read-only (get-last-checkin (guard principal) (checkpoint-id uint))
  (ok (map-get? last-checkin { guard: guard, checkpoint-id: checkpoint-id }))
)

;; Get current checkpoint nonce
(define-read-only (get-checkpoint-nonce)
  (ok (var-get checkpoint-nonce))
)

;; Get current attendance nonce
(define-read-only (get-attendance-nonce)
  (ok (var-get attendance-nonce))
)

;; Get current shift nonce
(define-read-only (get-shift-nonce)
  (ok (var-get shift-nonce))
)

;; Calculate distance between two coordinates
(define-read-only (calculate-distance (lat1 int) (lon1 int) (lat2 int) (lon2 int))
  (ok (calculate-gps-distance lat1 lon1 lat2 lon2))
)

;; Verify if coordinates are within checkpoint radius
(define-read-only (verify-checkpoint-location (checkpoint-id uint) (lat int) (lon int))
  (ok (verify-location-proximity checkpoint-id lat lon))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: guard-attendance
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

