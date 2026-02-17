;; title: blocker-believability-engine
;; version: 1.0.0
;; summary: Creates technical-sounding obstacles that buy you another day
;; description: A smart contract that generates believable technical blockers for standup meetings

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-voted (err u102))
(define-constant err-invalid-rating (err u103))
(define-constant err-too-soon (err u104))
(define-constant err-invalid-category (err u105))

;; data vars
(define-data-var blocker-nonce uint u0)
(define-data-var total-blockers uint u0)
(define-data-var min-cooldown-blocks uint u144) ;; Approximately 24 hours

;; data maps
(define-map blockers
  uint
  {
    content: (string-ascii 500),
    category: (string-ascii 50),
    creator: principal,
    created-at: uint,
    believability-score: uint,
    total-votes: uint,
    times-used: uint
  }
)

(define-map user-blocker-history
  { user: principal, blocker-id: uint }
  { used-at: uint, effectiveness: uint }
)

(define-map user-votes
  { user: principal, blocker-id: uint }
  { rating: uint, voted-at: uint }
)

(define-map user-stats
  principal
  {
    total-generated: uint,
    total-votes-cast: uint,
    last-generation-block: uint,
    reputation: uint
  }
)

(define-map category-stats
  (string-ascii 50)
  { count: uint, total-score: uint }
)

;; Initialize default blocker templates
(define-private (initialize-default-blockers)
  (begin
    (try! (add-blocker "The CI/CD pipeline is failing due to flaky integration tests" "testing"))
    (try! (add-blocker "Waiting on dependency upgrade that breaks backward compatibility" "dependencies"))
    (try! (add-blocker "Infrastructure team is performing emergency maintenance" "infrastructure"))
    (try! (add-blocker "Cross-team API contract needs review before proceeding" "dependencies"))
    (try! (add-blocker "Database migration script requires DBA approval" "infrastructure"))
    (ok true)
  )
)

;; private functions
(define-private (get-pseudo-random (seed uint))
  (+ (mod (+ stacks-block-height seed) u1000) u1)
)

(define-private (calculate-believability (votes uint) (total-score uint))
  (if (is-eq votes u0)
    u5
    (/ total-score votes)
  )
)

(define-private (update-category-stats (category (string-ascii 50)) (score uint))
  (let
    (
      (current-stats (default-to { count: u0, total-score: u0 } (map-get? category-stats category)))
    )
    (map-set category-stats category {
      count: (+ (get count current-stats) u1),
      total-score: (+ (get total-score current-stats) score)
    })
  )
)

;; public functions
(define-public (add-blocker (content (string-ascii 500)) (category (string-ascii 50)))
  (let
    (
      (blocker-id (var-get blocker-nonce))
      (user-info (default-to { total-generated: u0, total-votes-cast: u0, last-generation-block: u0, reputation: u0 } 
                              (map-get? user-stats tx-sender)))
    )
    (asserts! (or (is-eq tx-sender contract-owner) (>= (get reputation user-info) u10)) err-owner-only)
    (map-set blockers blocker-id {
      content: content,
      category: category,
      creator: tx-sender,
      created-at: stacks-block-height,
      believability-score: u5,
      total-votes: u0,
      times-used: u0
    })
    (var-set blocker-nonce (+ blocker-id u1))
    (var-set total-blockers (+ (var-get total-blockers) u1))
    (update-category-stats category u5)
    (ok blocker-id)
  )
)

(define-public (generate-blocker)
  (let
    (
      (user-info (default-to { total-generated: u0, total-votes-cast: u0, last-generation-block: u0, reputation: u0 } 
                              (map-get? user-stats tx-sender)))
      (blocks-since-last (- stacks-block-height (get last-generation-block user-info)))
      (random-id (mod (get-pseudo-random (var-get blocker-nonce)) (var-get total-blockers)))
      (blocker-data (unwrap! (map-get? blockers random-id) err-not-found))
    )
    (asserts! (>= blocks-since-last (var-get min-cooldown-blocks)) err-too-soon)
    (map-set blockers random-id 
      (merge blocker-data { times-used: (+ (get times-used blocker-data) u1) })
    )
    (map-set user-blocker-history { user: tx-sender, blocker-id: random-id } 
      { used-at: stacks-block-height, effectiveness: (get believability-score blocker-data) }
    )
    (map-set user-stats tx-sender {
      total-generated: (+ (get total-generated user-info) u1),
      total-votes-cast: (get total-votes-cast user-info),
      last-generation-block: stacks-block-height,
      reputation: (get reputation user-info)
    })
    (ok { blocker-id: random-id, content: (get content blocker-data), category: (get category blocker-data) })
  )
)

(define-public (vote-on-blocker (blocker-id uint) (rating uint))
  (let
    (
      (blocker-data (unwrap! (map-get? blockers blocker-id) err-not-found))
      (existing-vote (map-get? user-votes { user: tx-sender, blocker-id: blocker-id }))
      (user-info (default-to { total-generated: u0, total-votes-cast: u0, last-generation-block: u0, reputation: u0 } 
                              (map-get? user-stats tx-sender)))
    )
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (and (>= rating u1) (<= rating u10)) err-invalid-rating)
    (let
      (
        (new-total-votes (+ (get total-votes blocker-data) u1))
        (new-score (+ (* (get believability-score blocker-data) (get total-votes blocker-data)) rating))
        (new-believability (/ new-score new-total-votes))
      )
      (map-set blockers blocker-id 
        (merge blocker-data {
          total-votes: new-total-votes,
          believability-score: new-believability
        })
      )
      (map-set user-votes { user: tx-sender, blocker-id: blocker-id } 
        { rating: rating, voted-at: stacks-block-height }
      )
      (map-set user-stats tx-sender {
        total-generated: (get total-generated user-info),
        total-votes-cast: (+ (get total-votes-cast user-info) u1),
        last-generation-block: (get last-generation-block user-info),
        reputation: (+ (get reputation user-info) u1)
      })
      (ok new-believability)
    )
  )
)

(define-public (set-cooldown-period (blocks uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set min-cooldown-blocks blocks)
    (ok true)
  )
)

;; read only functions
(define-read-only (get-blocker (blocker-id uint))
  (map-get? blockers blocker-id)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

(define-read-only (get-user-blocker-history (user principal) (blocker-id uint))
  (map-get? user-blocker-history { user: user, blocker-id: blocker-id })
)

(define-read-only (get-user-vote (user principal) (blocker-id uint))
  (map-get? user-votes { user: user, blocker-id: blocker-id })
)

(define-read-only (get-category-stats (category (string-ascii 50)))
  (map-get? category-stats category)
)

(define-read-only (get-total-blockers)
  (ok (var-get total-blockers))
)

(define-read-only (get-cooldown-period)
  (ok (var-get min-cooldown-blocks))
)

(define-read-only (can-generate-blocker (user principal))
  (let
    (
      (user-info (default-to { total-generated: u0, total-votes-cast: u0, last-generation-block: u0, reputation: u0 } 
                              (map-get? user-stats user)))
      (blocks-since-last (- stacks-block-height (get last-generation-block user-info)))
    )
    (ok (>= blocks-since-last (var-get min-cooldown-blocks)))
  )
)

