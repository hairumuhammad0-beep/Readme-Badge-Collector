;; Build Status Dramatizer Contract
;; Animates passing checks with Hollywood flair
;; No cross-contract calls, simple and clean implementation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-status (err u203))
(define-constant err-unauthorized (err u204))

;; Status message constants (using ASCII representations)
(define-constant status-spectacular-success "SPECTACULAR SUCCESS")
(define-constant status-epic-failure "EPIC FAILURE")
(define-constant status-in-production "IN PRODUCTION")
(define-constant status-legendary-streak "LEGENDARY STREAK")
(define-constant status-comeback-story "COMEBACK STORY")
(define-constant status-critical-alert "CRITICAL ALERT")

;; Build status types
(define-constant build-success u1)
(define-constant build-failure u2)
(define-constant build-in-progress u3)

;; Data structures

;; Store current build status for each user/project
(define-map build-status
  { owner: principal }
  {
    status: uint,
    dramatic-message: (string-ascii 50),
    last-updated: uint,
    total-builds: uint
  }
)

;; Build history tracking
(define-map build-history
  { owner: principal, build-number: uint }
  {
    status: uint,
    timestamp: uint,
    duration: uint,
    dramatic-message: (string-ascii 50)
  }
)

;; Streak tracking
(define-map build-streaks
  { owner: principal }
  {
    current-streak: uint,
    best-streak: uint,
    last-status: uint,
    consecutive-failures: uint
  }
)

;; Project information
(define-map project-info
  { owner: principal }
  {
    project-name: (string-ascii 100),
    description: (string-ascii 200),
    total-successes: uint,
    total-failures: uint
  }
)

;; Statistics tracking
(define-map build-statistics
  { owner: principal }
  {
    success-rate: uint,
    average-duration: uint,
    fastest-build: uint,
    slowest-build: uint
  }
)

;; Data variables
(define-data-var total-builds-global uint u0)
(define-data-var total-projects uint u0)
(define-data-var total-successes-global uint u0)
(define-data-var total-failures-global uint u0)

;; Private functions

;; Generate dramatic message based on status and context
(define-private (generate-dramatic-message (status uint) (streak uint) (consecutive-failures uint))
  (if (is-eq status build-success)
    (if (>= streak u5)
      status-legendary-streak
      (if (> consecutive-failures u3)
        status-comeback-story
        status-spectacular-success
      )
    )
    (if (is-eq status build-failure)
      (if (>= consecutive-failures u3)
        status-critical-alert
        status-epic-failure
      )
      status-in-production
    )
  )
)

;; Calculate success rate (percentage)
(define-private (calculate-success-rate (successes uint) (total uint))
  (if (is-eq total u0)
    u0
    (/ (* successes u100) total)
  )
)

;; Validate status type
(define-private (is-valid-status (status uint))
  (or (is-eq status build-success)
      (or (is-eq status build-failure)
          (is-eq status build-in-progress)))
)

;; Get current timestamp
(define-private (get-current-timestamp)
  stacks-block-height
)

;; Public functions

;; Initialize project
(define-public (initialize-project (project-name (string-ascii 100)) (description (string-ascii 200)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? project-info { owner: caller })) err-already-exists)
    
    ;; Create project info
    (map-set project-info
      { owner: caller }
      {
        project-name: project-name,
        description: description,
        total-successes: u0,
        total-failures: u0
      }
    )
    
    ;; Initialize streak tracking
    (map-set build-streaks
      { owner: caller }
      {
        current-streak: u0,
        best-streak: u0,
        last-status: u0,
        consecutive-failures: u0
      }
    )
    
    ;; Initialize statistics
    (map-set build-statistics
      { owner: caller }
      {
        success-rate: u0,
        average-duration: u0,
        fastest-build: u0,
        slowest-build: u0
      }
    )
    
    (var-set total-projects (+ (var-get total-projects) u1))
    (ok true)
  )
)

;; Record a build result
(define-public (record-build (success bool) (duration uint))
  (let
    (
      (caller tx-sender)
      (status (if success build-success build-failure))
      (timestamp (get-current-timestamp))
      (current-build-data (map-get? build-status { owner: caller }))
      (total-builds (default-to u0 (get total-builds current-build-data)))
      (streak-data (default-to 
        { current-streak: u0, best-streak: u0, last-status: u0, consecutive-failures: u0 }
        (map-get? build-streaks { owner: caller })))
      (project-data (unwrap! (map-get? project-info { owner: caller }) err-not-found))
      (stats-data (default-to
        { success-rate: u0, average-duration: u0, fastest-build: u0, slowest-build: u0 }
        (map-get? build-statistics { owner: caller })))
    )
    
    ;; Update streak information
    (let
      (
        (new-streak (if success
          (if (is-eq (get last-status streak-data) build-success)
            (+ (get current-streak streak-data) u1)
            u1)
          u0))
        (new-best-streak (if (> new-streak (get best-streak streak-data))
          new-streak
          (get best-streak streak-data)))
        (new-consecutive-failures (if success
          u0
          (+ (get consecutive-failures streak-data) u1)))
        (dramatic-msg (generate-dramatic-message status new-streak new-consecutive-failures))
      )
      
      ;; Update streak data
      (map-set build-streaks
        { owner: caller }
        {
          current-streak: new-streak,
          best-streak: new-best-streak,
          last-status: status,
          consecutive-failures: new-consecutive-failures
        }
      )
      
      ;; Store in build history
      (map-set build-history
        { owner: caller, build-number: total-builds }
        {
          status: status,
          timestamp: timestamp,
          duration: duration,
          dramatic-message: dramatic-msg
        }
      )
      
      ;; Update current build status
      (map-set build-status
        { owner: caller }
        {
          status: status,
          dramatic-message: dramatic-msg,
          last-updated: timestamp,
          total-builds: (+ total-builds u1)
        }
      )
      
      ;; Update project info
      (map-set project-info
        { owner: caller }
        (merge project-data {
          total-successes: (if success (+ (get total-successes project-data) u1) (get total-successes project-data)),
          total-failures: (if (not success) (+ (get total-failures project-data) u1) (get total-failures project-data))
        })
      )
      
      ;; Update statistics
      (let
        (
          (new-total (+ total-builds u1))
          (new-successes (if success (+ (get total-successes project-data) u1) (get total-successes project-data)))
          (new-success-rate (calculate-success-rate new-successes new-total))
          (new-fastest (if (or (is-eq (get fastest-build stats-data) u0) (< duration (get fastest-build stats-data)))
            duration
            (get fastest-build stats-data)))
          (new-slowest (if (> duration (get slowest-build stats-data))
            duration
            (get slowest-build stats-data)))
        )
        (map-set build-statistics
          { owner: caller }
          {
            success-rate: new-success-rate,
            average-duration: (/ (+ (* (get average-duration stats-data) total-builds) duration) new-total),
            fastest-build: new-fastest,
            slowest-build: new-slowest
          }
        )
      )
      
      ;; Update global counters
      (var-set total-builds-global (+ (var-get total-builds-global) u1))
      (if success
        (var-set total-successes-global (+ (var-get total-successes-global) u1))
        (var-set total-failures-global (+ (var-get total-failures-global) u1))
      )
      
      (ok { status: status, message: dramatic-msg, streak: new-streak, timestamp: timestamp })
    )
  )
)

;; Mark build as in progress
(define-public (start-build)
  (let
    (
      (caller tx-sender)
      (timestamp (get-current-timestamp))
      (current-data (map-get? build-status { owner: caller }))
    )
    (map-set build-status
      { owner: caller }
      {
        status: build-in-progress,
        dramatic-message: status-in-production,
        last-updated: timestamp,
        total-builds: (default-to u0 (get total-builds current-data))
      }
    )
    (ok true)
  )
)

;; Read-only functions

;; Get current build status
(define-read-only (get-build-status (owner principal))
  (ok (map-get? build-status { owner: owner }))
)

;; Get dramatic status message
(define-read-only (get-dramatic-status (owner principal))
  (ok (get dramatic-message (map-get? build-status { owner: owner })))
)

;; Get build history entry
(define-read-only (get-build-history-entry (owner principal) (build-number uint))
  (ok (map-get? build-history { owner: owner, build-number: build-number }))
)

;; Get streak information
(define-read-only (get-streak-info (owner principal))
  (ok (map-get? build-streaks { owner: owner }))
)

;; Get project information
(define-read-only (get-project-info (owner principal))
  (ok (map-get? project-info { owner: owner }))
)

;; Get build statistics
(define-read-only (get-build-statistics (owner principal))
  (ok (map-get? build-statistics { owner: owner }))
)

;; Get success rate
(define-read-only (get-success-rate (owner principal))
  (ok (get success-rate (map-get? build-statistics { owner: owner })))
)

;; Get current streak
(define-read-only (get-current-streak (owner principal))
  (ok (get current-streak (map-get? build-streaks { owner: owner })))
)

;; Get best streak
(define-read-only (get-best-streak (owner principal))
  (ok (get best-streak (map-get? build-streaks { owner: owner })))
)

;; Global statistics
(define-read-only (get-total-builds)
  (ok (var-get total-builds-global))
)

(define-read-only (get-total-projects)
  (ok (var-get total-projects))
)

(define-read-only (get-global-success-rate)
  (let
    (
      (total (var-get total-builds-global))
      (successes (var-get total-successes-global))
    )
    (ok (calculate-success-rate successes total))
  )
)

;; Check if project is on a hot streak (5+ consecutive successes)
(define-read-only (is-on-hot-streak (owner principal))
  (let
    (
      (streak-data (map-get? build-streaks { owner: owner }))
    )
    (ok (>= (default-to u0 (get current-streak streak-data)) u5))
  )
)

;; Check if project needs attention (3+ consecutive failures)
(define-read-only (needs-attention (owner principal))
  (let
    (
      (streak-data (map-get? build-streaks { owner: owner }))
    )
    (ok (>= (default-to u0 (get consecutive-failures streak-data)) u3))
  )
)

;; title: build-status-dramatizer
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

