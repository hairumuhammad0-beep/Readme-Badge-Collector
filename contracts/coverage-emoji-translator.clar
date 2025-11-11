;; Coverage Emoji Translator Contract
;; Turns coverage percentages into celebratory icons
;; No cross-contract calls, simple and clean implementation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-percentage (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))

;; Emoji level constants (using ASCII representations)
(define-constant emoji-excellent "FIRE")
(define-constant emoji-great "STAR")
(define-constant emoji-good "THUMBS-UP")
(define-constant emoji-needs-improvement "WARNING")
(define-constant emoji-critical "SKULL")

;; Data structures
;; Store coverage data for each repository/user
(define-map coverage-data
  { owner: principal }
  {
    percentage: uint,
    emoji: (string-ascii 10),
    last-updated: uint,
    update-count: uint
  }
)

;; Historical coverage tracking
(define-map coverage-history
  { owner: principal, index: uint }
  {
    percentage: uint,
    timestamp: uint,
    emoji: (string-ascii 10)
  }
)

;; Track history count per owner
(define-map history-count
  { owner: principal }
  { count: uint }
)

;; Repository metadata
(define-map repo-metadata
  { owner: principal }
  {
    repo-name: (string-ascii 100),
    description: (string-ascii 200),
    is-active: bool
  }
)

;; Data variables
(define-data-var total-repositories uint u0)
(define-data-var total-updates uint u0)

;; Private functions

;; Convert percentage to emoji
(define-private (percentage-to-emoji (percentage uint))
  (if (>= percentage u90)
    emoji-excellent
    (if (>= percentage u75)
      emoji-great
      (if (>= percentage u60)
        emoji-good
        (if (>= percentage u40)
          emoji-needs-improvement
          emoji-critical
        )
      )
    )
  )
)

;; Validate percentage range
(define-private (is-valid-percentage (percentage uint))
  (<= percentage u100)
)

;; Get current block height for timestamps
(define-private (get-current-timestamp)
  stacks-block-height
)

;; Public functions

;; Initialize repository with metadata
(define-public (initialize-repo (repo-name (string-ascii 100)) (description (string-ascii 200)))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? repo-metadata { owner: caller })) err-already-exists)
    (map-set repo-metadata
      { owner: caller }
      {
        repo-name: repo-name,
        description: description,
        is-active: true
      }
    )
    (var-set total-repositories (+ (var-get total-repositories) u1))
    (ok true)
  )
)

;; Set coverage percentage and automatically calculate emoji
(define-public (set-coverage (percentage uint))
  (let
    (
      (caller tx-sender)
      (emoji (percentage-to-emoji percentage))
      (timestamp (get-current-timestamp))
      (existing-data (map-get? coverage-data { owner: caller }))
      (current-history-count (default-to u0 (get count (map-get? history-count { owner: caller }))))
    )
    ;; Validate percentage
    (asserts! (is-valid-percentage percentage) err-invalid-percentage)
    
    ;; Store in history
    (map-set coverage-history
      { owner: caller, index: current-history-count }
      {
        percentage: percentage,
        timestamp: timestamp,
        emoji: emoji
      }
    )
    
    ;; Update history count
    (map-set history-count
      { owner: caller }
      { count: (+ current-history-count u1) }
    )
    
    ;; Update or create coverage data
    (map-set coverage-data
      { owner: caller }
      {
        percentage: percentage,
        emoji: emoji,
        last-updated: timestamp,
        update-count: (+ (default-to u0 (get update-count existing-data)) u1)
      }
    )
    
    (var-set total-updates (+ (var-get total-updates) u1))
    (ok { percentage: percentage, emoji: emoji, timestamp: timestamp })
  )
)

;; Update repository status
(define-public (set-repo-status (is-active bool))
  (let
    (
      (caller tx-sender)
      (metadata (unwrap! (map-get? repo-metadata { owner: caller }) err-not-found))
    )
    (map-set repo-metadata
      { owner: caller }
      (merge metadata { is-active: is-active })
    )
    (ok true)
  )
)

;; Read-only functions

;; Get coverage data for a specific owner
(define-read-only (get-coverage (owner principal))
  (ok (map-get? coverage-data { owner: owner }))
)

;; Get just the emoji for an owner
(define-read-only (get-coverage-emoji (owner principal))
  (ok (get emoji (map-get? coverage-data { owner: owner })))
)

;; Get coverage percentage for an owner
(define-read-only (get-coverage-percentage (owner principal))
  (ok (get percentage (map-get? coverage-data { owner: owner })))
)

;; Get historical coverage entry
(define-read-only (get-coverage-history-entry (owner principal) (index uint))
  (ok (map-get? coverage-history { owner: owner, index: index }))
)

;; Get total history count for owner
(define-read-only (get-history-count (owner principal))
  (ok (default-to u0 (get count (map-get? history-count { owner: owner }))))
)

;; Get repository metadata
(define-read-only (get-repo-metadata (owner principal))
  (ok (map-get? repo-metadata { owner: owner }))
)

;; Preview emoji for a given percentage without saving
(define-read-only (preview-emoji (percentage uint))
  (begin
    (asserts! (is-valid-percentage percentage) err-invalid-percentage)
    (ok (percentage-to-emoji percentage))
  )
)

;; Get global statistics
(define-read-only (get-total-repositories)
  (ok (var-get total-repositories))
)

(define-read-only (get-total-updates)
  (ok (var-get total-updates))
)

;; Get recent coverage entries for manual averaging
;; Returns the last entry's percentage as a simple metric
(define-read-only (get-latest-coverage-percentage (owner principal))
  (let
    (
      (total-count (default-to u0 (get count (map-get? history-count { owner: owner }))))
    )
    (if (is-eq total-count u0)
      (ok u0)
      (let
        (
          (last-entry (map-get? coverage-history { owner: owner, index: (- total-count u1) }))
        )
        (ok (default-to u0 (get percentage last-entry)))
      )
    )
  )
)

;; Check if coverage improved from last entry
(define-read-only (has-coverage-improved (owner principal))
  (let
    (
      (total-count (default-to u0 (get count (map-get? history-count { owner: owner }))))
    )
    (if (< total-count u2)
      (ok false)
      (let
        (
          (current-entry (unwrap! (map-get? coverage-history { owner: owner, index: (- total-count u1) }) err-not-found))
          (previous-entry (unwrap! (map-get? coverage-history { owner: owner, index: (- total-count u2) }) err-not-found))
        )
        (ok (> (get percentage current-entry) (get percentage previous-entry)))
      )
    )
  )
)

;; title: coverage-emoji-translator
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

