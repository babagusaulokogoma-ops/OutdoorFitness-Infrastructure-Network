;; OutdoorFitness Equipment Registry Contract
;; Comprehensive system for managing outdoor fitness equipment catalog and operations

;; =================
;; CONSTANTS
;; =================

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-PARAMS (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-INACTIVE-EQUIPMENT (err u105))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-EQUIPMENT-NAME-LENGTH u50)
(define-constant MAX-LOCATION-LENGTH u100)
(define-constant MIN-INSPECTION-INTERVAL u86400) ;; 24 hours in seconds
(define-constant REWARD-AMOUNT u100)

;; Equipment status codes
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-MAINTENANCE u2)
(define-constant STATUS-OUT-OF-ORDER u3)
(define-constant STATUS-RETIRED u4)

;; =================
;; DATA VARIABLES
;; =================

(define-data-var next-equipment-id uint u1)
(define-data-var total-equipment-count uint u0)
(define-data-var total-active-equipment uint u0)
(define-data-var contract-paused bool false)

;; =================
;; DATA MAPS
;; =================

;; Main equipment registry
(define-map equipment-registry 
  uint ;; equipment-id
  {
    equipment-name: (string-ascii 50),
    equipment-type: (string-ascii 30),
    location: (string-ascii 100),
    installation-date: uint,
    last-inspection: uint,
    next-inspection: uint,
    status: uint,
    usage-count: uint,
    maintenance-score: uint,
    accessibility-rating: uint,
    registered-by: principal
  }
)

;; Equipment ownership and management
(define-map equipment-managers
  uint ;; equipment-id
  principal ;; manager address
)

;; Location-based equipment mapping
(define-map location-equipment
  (string-ascii 100) ;; location
  (list 20 uint) ;; list of equipment IDs
)

;; Equipment usage tracking
(define-map equipment-usage
  uint ;; equipment-id
  {
    daily-usage: uint,
    weekly-usage: uint,
    monthly-usage: uint,
    last-usage-update: uint,
    peak-usage-time: uint
  }
)

;; User interaction tracking
(define-map user-equipment-interactions
  { user: principal, equipment-id: uint }
  {
    total-uses: uint,
    last-used: uint,
    feedback-score: uint,
    reported-issues: uint
  }
)

;; Equipment specifications and features
(define-map equipment-specifications
  uint ;; equipment-id
  {
    max-weight-capacity: uint,
    dimensions: (string-ascii 50),
    material: (string-ascii 30),
    accessibility-features: (string-ascii 100),
    safety-certifications: (string-ascii 100)
  }
)

;; =================
;; PUBLIC FUNCTIONS
;; =================

;; Register new fitness equipment
(define-public (register-equipment 
  (equipment-name (string-ascii 50))
  (equipment-type (string-ascii 30))
  (location (string-ascii 100))
  (max-weight-capacity uint)
  (accessibility-features (string-ascii 100))
  )
  (let (
    (equipment-id (var-get next-equipment-id))
    (current-block-height stacks-block-height)
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (> (len equipment-name) u0) ERR-INVALID-PARAMS)
    (asserts! (> (len location) u0) ERR-INVALID-PARAMS)
    (asserts! (> max-weight-capacity u0) ERR-INVALID-PARAMS)
    
    ;; Register equipment
    (map-set equipment-registry equipment-id {
      equipment-name: equipment-name,
      equipment-type: equipment-type,
      location: location,
      installation-date: current-block-height,
      last-inspection: current-block-height,
      next-inspection: (+ current-block-height u1440), ;; 10 days
      status: STATUS-ACTIVE,
      usage-count: u0,
      maintenance-score: u100,
      accessibility-rating: u5,
      registered-by: tx-sender
    })
    
    ;; Set equipment specifications
    (map-set equipment-specifications equipment-id {
      max-weight-capacity: max-weight-capacity,
      dimensions: "",
      material: "Steel",
      accessibility-features: accessibility-features,
      safety-certifications: "CE Certified"
    })
    
    ;; Set manager
    (map-set equipment-managers equipment-id tx-sender)
    
    ;; Initialize usage tracking
    (map-set equipment-usage equipment-id {
      daily-usage: u0,
      weekly-usage: u0,
      monthly-usage: u0,
      last-usage-update: current-block-height,
      peak-usage-time: u12 ;; 12:00 PM
    })
    
    ;; Update counters
    (var-set next-equipment-id (+ equipment-id u1))
    (var-set total-equipment-count (+ (var-get total-equipment-count) u1))
    (var-set total-active-equipment (+ (var-get total-active-equipment) u1))
    
    (ok equipment-id)
  )
)

;; Update equipment status
(define-public (update-equipment-status (equipment-id uint) (new-status uint))
  (let (
    (equipment-data (unwrap! (map-get? equipment-registry equipment-id) ERR-NOT-FOUND))
    (current-status (get status equipment-data))
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (<= new-status STATUS-RETIRED) ERR-INVALID-PARAMS)
    
    ;; Update active equipment counter
    (if (and (is-eq current-status STATUS-ACTIVE) (not (is-eq new-status STATUS-ACTIVE)))
      (var-set total-active-equipment (- (var-get total-active-equipment) u1))
      (if (and (not (is-eq current-status STATUS-ACTIVE)) (is-eq new-status STATUS-ACTIVE))
        (var-set total-active-equipment (+ (var-get total-active-equipment) u1))
        true
      )
    )
    
    ;; Update equipment status
    (map-set equipment-registry equipment-id 
      (merge equipment-data { status: new-status })
    )
    
    (ok true)
  )
)

;; Record equipment usage
(define-public (record-equipment-usage (equipment-id uint))
  (let (
    (equipment-data (unwrap! (map-get? equipment-registry equipment-id) ERR-NOT-FOUND))
    (usage-data (unwrap! (map-get? equipment-usage equipment-id) ERR-NOT-FOUND))
    (user-interaction (default-to 
      { total-uses: u0, last-used: u0, feedback-score: u5, reported-issues: u0 }
      (map-get? user-equipment-interactions { user: tx-sender, equipment-id: equipment-id })
    ))
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status equipment-data) STATUS-ACTIVE) ERR-INACTIVE-EQUIPMENT)
    
    ;; Update equipment usage count
    (map-set equipment-registry equipment-id
      (merge equipment-data { usage-count: (+ (get usage-count equipment-data) u1) })
    )
    
    ;; Update usage tracking
    (map-set equipment-usage equipment-id
      (merge usage-data {
        daily-usage: (+ (get daily-usage usage-data) u1),
        weekly-usage: (+ (get weekly-usage usage-data) u1),
        monthly-usage: (+ (get monthly-usage usage-data) u1),
        last-usage-update: stacks-block-height
      })
    )
    
    ;; Update user interaction
    (map-set user-equipment-interactions
      { user: tx-sender, equipment-id: equipment-id }
      (merge user-interaction {
        total-uses: (+ (get total-uses user-interaction) u1),
        last-used: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Update inspection date
(define-public (update-inspection-date (equipment-id uint) (inspection-date uint))
  (let (
    (equipment-data (unwrap! (map-get? equipment-registry equipment-id) ERR-NOT-FOUND))
    (manager (unwrap! (map-get? equipment-managers equipment-id) ERR-NOT-FOUND))
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender manager) ERR-UNAUTHORIZED)
    (asserts! (> inspection-date (get last-inspection equipment-data)) ERR-INVALID-PARAMS)
    
    (map-set equipment-registry equipment-id
      (merge equipment-data {
        last-inspection: inspection-date,
        next-inspection: (+ inspection-date u1440) ;; 10 days later
      })
    )
    
    (ok true)
  )
)

;; =================
;; READ-ONLY FUNCTIONS
;; =================

;; Get equipment details
(define-read-only (get-equipment-details (equipment-id uint))
  (map-get? equipment-registry equipment-id)
)

;; Get equipment specifications
(define-read-only (get-equipment-specifications (equipment-id uint))
  (map-get? equipment-specifications equipment-id)
)

;; Get equipment usage data
(define-read-only (get-equipment-usage (equipment-id uint))
  (map-get? equipment-usage equipment-id)
)

;; Get user interaction data
(define-read-only (get-user-interaction (user principal) (equipment-id uint))
  (map-get? user-equipment-interactions { user: user, equipment-id: equipment-id })
)

;; Get total equipment count
(define-read-only (get-total-equipment-count)
  (var-get total-equipment-count)
)

;; Get active equipment count
(define-read-only (get-active-equipment-count)
  (var-get total-active-equipment)
)

;; Check if equipment needs inspection
(define-read-only (needs-inspection (equipment-id uint))
  (match (map-get? equipment-registry equipment-id)
    equipment-data (> stacks-block-height (get next-inspection equipment-data))
    false
  )
)

;; Get equipment manager
(define-read-only (get-equipment-manager (equipment-id uint))
  (map-get? equipment-managers equipment-id)
)

;; =================
;; PRIVATE FUNCTIONS
;; =================

;; Validate equipment parameters
(define-private (is-valid-equipment-params 
  (equipment-name (string-ascii 50))
  (location (string-ascii 100))
  )
  (and
    (<= (len equipment-name) MAX-EQUIPMENT-NAME-LENGTH)
    (<= (len location) MAX-LOCATION-LENGTH)
    (> (len equipment-name) u0)
    (> (len location) u0)
  )
)

