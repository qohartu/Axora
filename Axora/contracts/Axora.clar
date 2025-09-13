;; Axora Smart Contract
;; A decentralized drone fleet management and mission validation system

;; Constants
(define-constant FLEET_COMMANDER tx-sender)
(define-constant ERR_COMMANDER_ONLY (err u100))
(define-constant ERR_DRONE_NOT_FOUND (err u101))
(define-constant ERR_DRONE_EXISTS (err u102))
(define-constant ERR_INSUFFICIENT_FUEL (err u103))
(define-constant ERR_INVALID_MISSION (err u104))
(define-constant ERR_DRONE_OFFLINE (err u105))
(define-constant ERR_ACCESS_DENIED (err u106))
(define-constant ERR_INVALID_FUEL_AMOUNT (err u107))

(define-constant MIN_FUEL_DEPOSIT u1000000) ;; 1 STX in microSTX for fuel
(define-constant MISSION_REWARD u100000) ;; 0.1 STX reward per successful mission

;; Data Variables
(define-data-var next-drone-serial uint u1)
(define-data-var next-mission-code uint u1)
(define-data-var active-drones uint u0)
(define-data-var completed-missions uint u0)

;; Data Maps
(define-map drone-fleet
  { drone-serial: uint }
  {
    pilot: principal,
    fuel-reserve: uint,
    flight-score: uint,
    is-operational: bool,
    deployment-time: uint,
    last-mission: uint
  }
)

(define-map mission-logs
  { mission-code: uint }
  {
    lead-pilot: principal,
    drone-serial: uint,
    mission-hash: (buff 32),
    is-validated: bool,
    validation-count: uint,
    launch-time: uint,
    bounty-collected: bool
  }
)

(define-map pilot-registry
  { pilot: principal }
  { drone-serial: uint }
)

(define-map mission-validations
  { mission-code: uint, validator: principal }
  { validated: bool, check-time: uint }
)

(define-map fuel-reserves
  { drone-serial: uint }
  { fuel-amount: uint }
)

;; Public Functions

;; Deploy a new drone to the fleet
(define-public (deploy-drone (fuel-deposit uint))
  (let (
    (drone-serial (var-get next-drone-serial))
    (current-block burn-block-height)
  )
    (asserts! (>= fuel-deposit MIN_FUEL_DEPOSIT) ERR_INSUFFICIENT_FUEL)
    (asserts! (is-none (map-get? pilot-registry { pilot: tx-sender })) ERR_DRONE_EXISTS)
    
    ;; Transfer fuel deposit to contract
    (try! (stx-transfer? fuel-deposit tx-sender (as-contract tx-sender)))
    
    ;; Create drone record
    (map-set drone-fleet
      { drone-serial: drone-serial }
      {
        pilot: tx-sender,
        fuel-reserve: fuel-deposit,
        flight-score: u0,
        is-operational: true,
        deployment-time: current-block,
        last-mission: current-block
      }
    )
    
    ;; Register pilot
    (map-set pilot-registry
      { pilot: tx-sender }
      { drone-serial: drone-serial }
    )
    
    ;; Set fuel reserves
    (map-set fuel-reserves
      { drone-serial: drone-serial }
      { fuel-amount: fuel-deposit }
    )
    
    ;; Update counters
    (var-set next-drone-serial (+ drone-serial u1))
    (var-set active-drones (+ (var-get active-drones) u1))
    
    (ok drone-serial)
  )
)

;; Launch a mission for validation
(define-public (launch-mission (mission-hash (buff 32)))
  (let (
    (mission-code (var-get next-mission-code))
    (pilot-record (unwrap! (map-get? pilot-registry { pilot: tx-sender }) ERR_DRONE_NOT_FOUND))
    (drone-serial (get drone-serial pilot-record))
    (current-block burn-block-height)
  )
    (asserts! (get is-operational (unwrap! (map-get? drone-fleet { drone-serial: drone-serial }) ERR_DRONE_NOT_FOUND)) ERR_DRONE_OFFLINE)
    
    ;; Create mission log
    (map-set mission-logs
      { mission-code: mission-code }
      {
        lead-pilot: tx-sender,
        drone-serial: drone-serial,
        mission-hash: mission-hash,
        is-validated: false,
        validation-count: u0,
        launch-time: current-block,
        bounty-collected: false
      }
    )
    
    ;; Update drone last mission
    (map-set drone-fleet
      { drone-serial: drone-serial }
      (merge (unwrap! (map-get? drone-fleet { drone-serial: drone-serial }) ERR_DRONE_NOT_FOUND)
        { last-mission: current-block }
      )
    )
    
    ;; Update counters
    (var-set next-mission-code (+ mission-code u1))
    (var-set completed-missions (+ (var-get completed-missions) u1))
    
    (ok mission-code)
  )
)

;; Validate a launched mission
(define-public (validate-mission (mission-code uint) (mission-success bool))
  (let (
    (mission-data (unwrap! (map-get? mission-logs { mission-code: mission-code }) ERR_DRONE_NOT_FOUND))
    (validator-record (unwrap! (map-get? pilot-registry { pilot: tx-sender }) ERR_DRONE_NOT_FOUND))
    (validator-serial (get drone-serial validator-record))
    (current-block burn-block-height)
  )
    ;; Ensure validator has operational drone
    (asserts! (get is-operational (unwrap! (map-get? drone-fleet { drone-serial: validator-serial }) ERR_DRONE_NOT_FOUND)) ERR_DRONE_OFFLINE)
    
    ;; Ensure validator is not the mission lead
    (asserts! (not (is-eq tx-sender (get lead-pilot mission-data))) ERR_ACCESS_DENIED)
    
    ;; Check if already validated by this pilot
    (asserts! (is-none (map-get? mission-validations { mission-code: mission-code, validator: tx-sender })) ERR_DRONE_EXISTS)
    
    ;; Record validation
    (map-set mission-validations
      { mission-code: mission-code, validator: tx-sender }
      { validated: mission-success, check-time: current-block }
    )
    
    ;; Update mission validation count
    (map-set mission-logs
      { mission-code: mission-code }
      (merge mission-data
        { validation-count: (+ (get validation-count mission-data) u1) }
      )
    )
    
    ;; Update validator drone activity
    (map-set drone-fleet
      { drone-serial: validator-serial }
      (merge (unwrap! (map-get? drone-fleet { drone-serial: validator-serial }) ERR_DRONE_NOT_FOUND)
        { last-mission: current-block }
      )
    )
    
    ;; If mission gets 3 validations, mark as validated
    (if (>= (+ (get validation-count mission-data) u1) u3)
      (map-set mission-logs
        { mission-code: mission-code }
        (merge (unwrap! (map-get? mission-logs { mission-code: mission-code }) ERR_DRONE_NOT_FOUND)
          { is-validated: true }
        )
      )
      true
    )
    
    (ok true)
  )
)

;; Collect bounty for validated mission
(define-public (collect-bounty (mission-code uint))
  (let (
    (mission-data (unwrap! (map-get? mission-logs { mission-code: mission-code }) ERR_DRONE_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get lead-pilot mission-data)) ERR_ACCESS_DENIED)
    (asserts! (get is-validated mission-data) ERR_INVALID_MISSION)
    (asserts! (not (get bounty-collected mission-data)) ERR_DRONE_EXISTS)
    
    ;; Transfer bounty
    (try! (as-contract (stx-transfer? MISSION_REWARD tx-sender (get lead-pilot mission-data))))
    
    ;; Mark bounty as collected
    (map-set mission-logs
      { mission-code: mission-code }
      (merge mission-data { bounty-collected: true })
    )
    
    ;; Update pilot's flight score
    (let (
      (drone-serial (get drone-serial mission-data))
      (drone-data (unwrap! (map-get? drone-fleet { drone-serial: drone-serial }) ERR_DRONE_NOT_FOUND))
    )
      (map-set drone-fleet
        { drone-serial: drone-serial }
        (merge drone-data
          { flight-score: (+ (get flight-score drone-data) u10) }
        )
      )
    )
    
    (ok true)
  )
)

;; Refuel existing drone
(define-public (refuel-drone (additional-fuel uint))
  (let (
    (pilot-record (unwrap! (map-get? pilot-registry { pilot: tx-sender }) ERR_DRONE_NOT_FOUND))
    (drone-serial (get drone-serial pilot-record))
    (current-fuel (get fuel-reserve (unwrap! (map-get? drone-fleet { drone-serial: drone-serial }) ERR_DRONE_NOT_FOUND)))
  )
    (asserts! (> additional-fuel u0) ERR_INVALID_FUEL_AMOUNT)
    
    ;; Transfer additional fuel
    (try! (stx-transfer? additional-fuel tx-sender (as-contract tx-sender)))
    
    ;; Update drone fuel
    (map-set drone-fleet
      { drone-serial: drone-serial }
      (merge (unwrap! (map-get? drone-fleet { drone-serial: drone-serial }) ERR_DRONE_NOT_FOUND)
        { fuel-reserve: (+ current-fuel additional-fuel) }
      )
    )
    
    ;; Update fuel reserves
    (map-set fuel-reserves
      { drone-serial: drone-serial }
      { fuel-amount: (+ current-fuel additional-fuel) }
    )
    
    (ok true)
  )
)

;; Ground drone (emergency function)
(define-public (ground-drone (drone-serial uint))
  (let (
    (drone-data (unwrap! (map-get? drone-fleet { drone-serial: drone-serial }) ERR_DRONE_NOT_FOUND))
  )
    (asserts! (or (is-eq tx-sender FLEET_COMMANDER) (is-eq tx-sender (get pilot drone-data))) ERR_ACCESS_DENIED)
    
    (map-set drone-fleet
      { drone-serial: drone-serial }
      (merge drone-data { is-operational: false })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get drone information by serial
(define-read-only (get-drone-info (drone-serial uint))
  (map-get? drone-fleet { drone-serial: drone-serial })
)

;; Get drone by pilot
(define-read-only (get-pilot-drone (pilot principal))
  (match (map-get? pilot-registry { pilot: pilot })
    pilot-record (map-get? drone-fleet { drone-serial: (get drone-serial pilot-record) })
    none
  )
)

;; Get mission information
(define-read-only (get-mission-info (mission-code uint))
  (map-get? mission-logs { mission-code: mission-code })
)

;; Get mission validation
(define-read-only (get-mission-validation (mission-code uint) (validator principal))
  (map-get? mission-validations { mission-code: mission-code, validator: validator })
)

;; Get fleet statistics
(define-read-only (get-fleet-stats)
  {
    active-drones: (var-get active-drones),
    completed-missions: (var-get completed-missions),
    next-drone-serial: (var-get next-drone-serial),
    next-mission-code: (var-get next-mission-code)
  }
)

;; Get drone fuel reserves
(define-read-only (get-fuel-reserves (drone-serial uint))
  (map-get? fuel-reserves { drone-serial: drone-serial })
)

;; Check if mission is validated
(define-read-only (is-mission-validated (mission-code uint))
  (match (map-get? mission-logs { mission-code: mission-code })
    mission-data (get is-validated mission-data)
    false
  )
)