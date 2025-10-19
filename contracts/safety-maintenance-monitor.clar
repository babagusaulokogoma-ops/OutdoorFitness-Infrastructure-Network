;; OutdoorFitness Safety & Maintenance Monitor Contract
;; Comprehensive system for safety monitoring and maintenance coordination

;; =================
;; CONSTANTS
;; =================

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-EXISTS (err u202))
(define-constant ERR-INVALID-PARAMS (err u203))
(define-constant ERR-INSUFFICIENT-FUNDS (err u204))
(define-constant ERR-INVALID-PRIORITY (err u205))
(define-constant ERR-MAINTENANCE-LOCKED (err u206))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-ISSUE-DESCRIPTION-LENGTH u200)
(define-constant MAX-MAINTENANCE-NOTES-LENGTH u300)
(define-constant EMERGENCY-PRIORITY u1)
(define-constant HIGH-PRIORITY u2)
(define-constant MEDIUM-PRIORITY u3)
(define-constant LOW-PRIORITY u4)

;; Safety issue types
(define-constant SAFETY-STRUCTURAL u1)
(define-constant SAFETY-VANDALISM u2)
(define-constant SAFETY-WEAR u3)
(define-constant SAFETY-ENVIRONMENTAL u4)
(define-constant SAFETY-ACCESSIBILITY u5)

;; Maintenance status codes
(define-constant MAINTENANCE-PENDING u1)
(define-constant MAINTENANCE-IN-PROGRESS u2)
(define-constant MAINTENANCE-COMPLETED u3)
(define-constant MAINTENANCE-CANCELLED u4)

;; =================
;; DATA VARIABLES
;; =================

(define-data-var next-issue-id uint u1)
(define-data-var next-maintenance-id uint u1)
(define-data-var total-safety-issues uint u0)
(define-data-var total-maintenance-requests uint u0)
(define-data-var emergency-response-time uint u3600) ;; 1 hour in seconds
(define-data-var contract-paused bool false)

;; =================
;; DATA MAPS
;; =================

;; Safety issue tracking
(define-map safety-issues
  uint ;; issue-id
  {
    equipment-id: uint,
    reporter: principal,
    issue-type: uint,
    priority-level: uint,
    description: (string-ascii 200),
    report-date: uint,
    resolved-date: (optional uint),
    resolver: (optional principal),
    status: uint,
    verification-required: bool,
    estimated-cost: uint
  }
)

;; Maintenance request tracking
(define-map maintenance-requests
  uint ;; maintenance-id
  {
    equipment-id: uint,
    requester: principal,
    maintenance-type: (string-ascii 50),
    priority: uint,
    scheduled-date: uint,
    completion-date: (optional uint),
    assigned-technician: (optional principal),
    status: uint,
    notes: (string-ascii 300),
    cost: uint,
    parts-needed: (string-ascii 100)
  }
)

;; Equipment maintenance history
(define-map maintenance-history
  uint ;; equipment-id
  {
    last-maintenance: uint,
    maintenance-count: uint,
    total-maintenance-cost: uint,
    avg-maintenance-interval: uint,
    reliability-score: uint,
    next-scheduled-maintenance: uint
  }
)

;; Safety inspector registry
(define-map safety-inspectors
  principal ;; inspector address
  {
    certified: bool,
    certification-date: uint,
    inspections-completed: uint,
    specializations: (list 5 uint),
    active: bool
  }
)

;; Maintenance technician registry
(define-map maintenance-technicians
  principal ;; technician address
  {
    certified: bool,
    certification-level: uint,
    specializations: (list 10 (string-ascii 30)),
    jobs-completed: uint,
    average-rating: uint,
    active: bool
  }
)

;; Emergency response tracking
(define-map emergency-responses
  uint ;; issue-id
  {
    response-team: principal,
    response-time: uint,
    actions-taken: (string-ascii 200),
    equipment-secured: bool,
    follow-up-required: bool
  }
)

;; =================
;; PUBLIC FUNCTIONS
;; =================

;; Report safety issue
(define-public (report-safety-issue 
  (equipment-id uint)
  (issue-type uint)
  (priority-level uint)
  (description (string-ascii 200))
  )
  (let (
    (issue-id (var-get next-issue-id))
    (current-block-height stacks-block-height)
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (<= priority-level LOW-PRIORITY) ERR-INVALID-PRIORITY)
    (asserts! (<= issue-type SAFETY-ACCESSIBILITY) ERR-INVALID-PARAMS)
    (asserts! (> (len description) u0) ERR-INVALID-PARAMS)
    
    ;; Create safety issue record
    (map-set safety-issues issue-id {
      equipment-id: equipment-id,
      reporter: tx-sender,
      issue-type: issue-type,
      priority-level: priority-level,
      description: description,
      report-date: current-block-height,
      resolved-date: none,
      resolver: none,
      status: MAINTENANCE-PENDING,
      verification-required: (is-eq priority-level EMERGENCY-PRIORITY),
      estimated-cost: u0
    })
    
    ;; If emergency, create automatic response record
    (if (is-eq priority-level EMERGENCY-PRIORITY)
      (map-set emergency-responses issue-id {
        response-team: CONTRACT-OWNER,
        response-time: current-block-height,
        actions-taken: "Emergency response initiated",
        equipment-secured: false,
        follow-up-required: true
      })
      true
    )
    
    ;; Update counters
    (var-set next-issue-id (+ issue-id u1))
    (var-set total-safety-issues (+ (var-get total-safety-issues) u1))
    
    (ok issue-id)
  )
)

;; Schedule maintenance
(define-public (schedule-maintenance
  (equipment-id uint)
  (maintenance-type (string-ascii 50))
  (priority uint)
  (scheduled-date uint)
  (notes (string-ascii 300))
  )
  (let (
    (maintenance-id (var-get next-maintenance-id))
    (current-block-height stacks-block-height)
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (<= priority LOW-PRIORITY) ERR-INVALID-PRIORITY)
    (asserts! (> scheduled-date current-block-height) ERR-INVALID-PARAMS)
    (asserts! (> (len maintenance-type) u0) ERR-INVALID-PARAMS)
    
    ;; Create maintenance request
    (map-set maintenance-requests maintenance-id {
      equipment-id: equipment-id,
      requester: tx-sender,
      maintenance-type: maintenance-type,
      priority: priority,
      scheduled-date: scheduled-date,
      completion-date: none,
      assigned-technician: none,
      status: MAINTENANCE-PENDING,
      notes: notes,
      cost: u0,
      parts-needed: ""
    })
    
    ;; Update maintenance history
    (let (
      (history (default-to 
        { last-maintenance: u0, maintenance-count: u0, total-maintenance-cost: u0, 
          avg-maintenance-interval: u0, reliability-score: u100, next-scheduled-maintenance: u0 }
        (map-get? maintenance-history equipment-id)
      ))
    )
      (map-set maintenance-history equipment-id
        (merge history {
          next-scheduled-maintenance: scheduled-date,
          maintenance-count: (+ (get maintenance-count history) u1)
        })
      )
    )
    
    ;; Update counters
    (var-set next-maintenance-id (+ maintenance-id u1))
    (var-set total-maintenance-requests (+ (var-get total-maintenance-requests) u1))
    
    (ok maintenance-id)
  )
)

;; Complete maintenance work
(define-public (complete-maintenance 
  (maintenance-id uint)
  (completion-notes (string-ascii 300))
  (total-cost uint)
  )
  (let (
    (maintenance-data (unwrap! (map-get? maintenance-requests maintenance-id) ERR-NOT-FOUND))
    (current-block-height stacks-block-height)
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status maintenance-data) MAINTENANCE-IN-PROGRESS) ERR-INVALID-PARAMS)
    
    ;; Update maintenance request
    (map-set maintenance-requests maintenance-id
      (merge maintenance-data {
        completion-date: (some current-block-height),
        status: MAINTENANCE-COMPLETED,
        notes: completion-notes,
        cost: total-cost
      })
    )
    
    ;; Update maintenance history
    (let (
      (equipment-id (get equipment-id maintenance-data))
      (history (unwrap! (map-get? maintenance-history equipment-id) ERR-NOT-FOUND))
    )
      (map-set maintenance-history equipment-id
        (merge history {
          last-maintenance: current-block-height,
          total-maintenance-cost: (+ (get total-maintenance-cost history) total-cost),
          reliability-score: (if (> total-cost u500) 
            (if (> (get reliability-score history) u10) (- (get reliability-score history) u10) u0)
            (if (< (get reliability-score history) u95) (+ (get reliability-score history) u5) u100)
          )
        })
      )
    )
    
    (ok true)
  )
)

;; Resolve safety issue
(define-public (resolve-safety-issue 
  (issue-id uint)
  (resolution-notes (string-ascii 200))
  )
  (let (
    (issue-data (unwrap! (map-get? safety-issues issue-id) ERR-NOT-FOUND))
    (current-block-height stacks-block-height)
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status issue-data) MAINTENANCE-PENDING) ERR-INVALID-PARAMS)
    
    ;; Update issue status
    (map-set safety-issues issue-id
      (merge issue-data {
        resolved-date: (some current-block-height),
        resolver: (some tx-sender),
        status: MAINTENANCE-COMPLETED
      })
    )
    
    (ok true)
  )
)

;; Register safety inspector
(define-public (register-safety-inspector 
  (inspector principal)
  (specializations (list 5 uint))
  )
  (begin
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set safety-inspectors inspector {
      certified: true,
      certification-date: stacks-block-height,
      inspections-completed: u0,
      specializations: specializations,
      active: true
    })
    
    (ok true)
  )
)

;; =================
;; READ-ONLY FUNCTIONS
;; =================

;; Get safety issue details
(define-read-only (get-safety-issue (issue-id uint))
  (map-get? safety-issues issue-id)
)

;; Get maintenance request details
(define-read-only (get-maintenance-request (maintenance-id uint))
  (map-get? maintenance-requests maintenance-id)
)

;; Get equipment maintenance history
(define-read-only (get-maintenance-history (equipment-id uint))
  (map-get? maintenance-history equipment-id)
)

;; Get safety inspector info
(define-read-only (get-safety-inspector (inspector principal))
  (map-get? safety-inspectors inspector)
)

;; Get total safety issues count
(define-read-only (get-total-safety-issues)
  (var-get total-safety-issues)
)

;; Get total maintenance requests count
(define-read-only (get-total-maintenance-requests)
  (var-get total-maintenance-requests)
)

;; Check if issue is emergency
(define-read-only (is-emergency-issue (issue-id uint))
  (match (map-get? safety-issues issue-id)
    issue-data (is-eq (get priority-level issue-data) EMERGENCY-PRIORITY)
    false
  )
)

;; Get emergency response details
(define-read-only (get-emergency-response (issue-id uint))
  (map-get? emergency-responses issue-id)
)

;; =================
;; PRIVATE FUNCTIONS
;; =================

;; Calculate maintenance priority score
(define-private (calculate-priority-score (issue-type uint) (equipment-age uint))
  (let (
    (base-score (if (is-eq issue-type SAFETY-STRUCTURAL) u10
                (if (is-eq issue-type SAFETY-VANDALISM) u8
                (if (is-eq issue-type SAFETY-WEAR) u6
                (if (is-eq issue-type SAFETY-ENVIRONMENTAL) u4 u2)))))
    (age-factor (/ equipment-age u365)) ;; years
  )
    (+ base-score age-factor)
  )
)

