;; title: yesterday-recap-vagueness-optimizer
;; version: 1.0.0
;; summary: Converts 'browsed Reddit' into 'researched solutions architecture'
;; description: Transforms casual activities into professional-sounding status updates

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-input (err u202))
(define-constant err-already-optimized (err u203))
(define-constant err-insufficient-reputation (err u204))

;; data vars
(define-data-var transformation-nonce uint u0)
(define-data-var total-transformations uint u0)
(define-data-var optimization-fee uint u0)

;; data maps
(define-map transformations
  uint
  {
    original-phrase: (string-ascii 200),
    optimized-phrase: (string-ascii 200),
    context-type: (string-ascii 50),
    creator: principal,
    created-at: uint,
    believability-score: uint,
    usage-count: uint,
    avg-rating: uint,
    total-ratings: uint
  }
)

(define-map user-transformation-history
  { user: principal, transformation-id: uint }
  { 
    used-at: uint,
    was-successful: bool,
    context: (string-ascii 100)
  }
)

(define-map phrase-mapping
  (string-ascii 200)
  { transformation-id: uint, times-matched: uint }
)

(define-map user-optimization-stats
  principal
  {
    total-optimizations: uint,
    successful-uses: uint,
    reputation-score: uint,
    last-optimization: uint,
    contribution-points: uint
  }
)

(define-map context-categories
  (string-ascii 50)
  {
    total-phrases: uint,
    avg-effectiveness: uint,
    most-used-id: uint
  }
)

;; Initialize default transformation templates
(define-private (initialize-default-transformations)
  (begin
    (try! (add-transformation "browsed Reddit" "researched solutions architecture" "research"))
    (try! (add-transformation "fixed bugs" "resolved critical production issues" "development"))
    (try! (add-transformation "talked to people" "conducted stakeholder alignment sessions" "communication"))
    (try! (add-transformation "read documentation" "performed deep-dive technical analysis" "research"))
    (try! (add-transformation "tried different things" "explored multiple implementation strategies" "development"))
    (try! (add-transformation "waited for response" "coordinated cross-functional dependencies" "coordination"))
    (ok true)
  )
)

;; private functions
(define-private (calculate-optimization-quality (original (string-ascii 200)) (optimized (string-ascii 200)))
  (let
    (
      (length-diff (- (len optimized) (len original)))
    )
    (if (> length-diff u20)
      u8
      u5
    )
  )
)

(define-private (get-random-transformation (seed uint))
  (mod (+ stacks-block-height seed) (var-get total-transformations))
)

(define-private (update-context-stats (context (string-ascii 50)) (transformation-id uint) (effectiveness uint))
  (let
    (
      (current-stats (default-to { total-phrases: u0, avg-effectiveness: u5, most-used-id: u0 } 
                                  (map-get? context-categories context)))
    )
    (map-set context-categories context {
      total-phrases: (+ (get total-phrases current-stats) u1),
      avg-effectiveness: (/ (+ (* (get avg-effectiveness current-stats) (get total-phrases current-stats)) effectiveness)
                            (+ (get total-phrases current-stats) u1)),
      most-used-id: transformation-id
    })
  )
)

;; public functions
(define-public (add-transformation 
    (original (string-ascii 200)) 
    (optimized (string-ascii 200)) 
    (context (string-ascii 50)))
  (let
    (
      (transformation-id (var-get transformation-nonce))
      (user-stats (default-to { total-optimizations: u0, successful-uses: u0, reputation-score: u0, 
                                last-optimization: u0, contribution-points: u0 }
                              (map-get? user-optimization-stats tx-sender)))
      (quality-score (calculate-optimization-quality original optimized))
    )
    (asserts! (> (len original) u5) err-invalid-input)
    (asserts! (> (len optimized) (len original)) err-invalid-input)
    (map-set transformations transformation-id {
      original-phrase: original,
      optimized-phrase: optimized,
      context-type: context,
      creator: tx-sender,
      created-at: stacks-block-height,
      believability-score: quality-score,
      usage-count: u0,
      avg-rating: u0,
      total-ratings: u0
    })
    (map-set phrase-mapping original { transformation-id: transformation-id, times-matched: u0 })
    (var-set transformation-nonce (+ transformation-id u1))
    (var-set total-transformations (+ (var-get total-transformations) u1))
    (map-set user-optimization-stats tx-sender
      (merge user-stats { contribution-points: (+ (get contribution-points user-stats) u10) })
    )
    (update-context-stats context transformation-id quality-score)
    (ok transformation-id)
  )
)

(define-public (optimize-phrase (vague-phrase (string-ascii 200)))
  (let
    (
      (user-stats (default-to { total-optimizations: u0, successful-uses: u0, reputation-score: u0, 
                                last-optimization: u0, contribution-points: u0 }
                              (map-get? user-optimization-stats tx-sender)))
      (mapped-phrase (map-get? phrase-mapping vague-phrase))
    )
    (match mapped-phrase
      phrase-data
        (let
          (
            (transformation-id (get transformation-id phrase-data))
            (transformation (unwrap! (map-get? transformations transformation-id) err-not-found))
          )
          (map-set transformations transformation-id
            (merge transformation { usage-count: (+ (get usage-count transformation) u1) })
          )
          (map-set phrase-mapping vague-phrase
            (merge phrase-data { times-matched: (+ (get times-matched phrase-data) u1) })
          )
          (map-set user-transformation-history { user: tx-sender, transformation-id: transformation-id }
            { used-at: stacks-block-height, was-successful: true, context: (get context-type transformation) }
          )
          (map-set user-optimization-stats tx-sender
            (merge user-stats {
              total-optimizations: (+ (get total-optimizations user-stats) u1),
              successful-uses: (+ (get successful-uses user-stats) u1),
              last-optimization: stacks-block-height,
              reputation-score: (+ (get reputation-score user-stats) u2)
            })
          )
          (ok (get optimized-phrase transformation))
        )
      ;; No direct match, return a random professional transformation
      (let
        (
          (random-id (get-random-transformation (var-get transformation-nonce)))
          (random-transformation (unwrap! (map-get? transformations random-id) err-not-found))
        )
        (map-set user-optimization-stats tx-sender
          (merge user-stats {
            total-optimizations: (+ (get total-optimizations user-stats) u1),
            last-optimization: stacks-block-height
          })
        )
        (ok (get optimized-phrase random-transformation))
      )
    )
  )
)

(define-public (rate-transformation (transformation-id uint) (rating uint))
  (let
    (
      (transformation (unwrap! (map-get? transformations transformation-id) err-not-found))
      (user-stats (default-to { total-optimizations: u0, successful-uses: u0, reputation-score: u0, 
                                last-optimization: u0, contribution-points: u0 }
                              (map-get? user-optimization-stats tx-sender)))
    )
    (asserts! (and (>= rating u1) (<= rating u10)) err-invalid-input)
    (let
      (
        (new-total-ratings (+ (get total-ratings transformation) u1))
        (new-avg (/ (+ (* (get avg-rating transformation) (get total-ratings transformation)) rating) new-total-ratings))
      )
      (map-set transformations transformation-id
        (merge transformation {
          avg-rating: new-avg,
          total-ratings: new-total-ratings,
          believability-score: (/ (+ (get believability-score transformation) new-avg) u2)
        })
      )
      (map-set user-optimization-stats tx-sender
        (merge user-stats { reputation-score: (+ (get reputation-score user-stats) u1) })
      )
      (ok new-avg)
    )
  )
)

(define-public (set-optimization-fee (fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set optimization-fee fee)
    (ok true)
  )
)

;; read only functions
(define-read-only (get-transformation (transformation-id uint))
  (map-get? transformations transformation-id)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-optimization-stats user)
)

(define-read-only (get-phrase-mapping (phrase (string-ascii 200)))
  (map-get? phrase-mapping phrase)
)

(define-read-only (get-user-history (user principal) (transformation-id uint))
  (map-get? user-transformation-history { user: user, transformation-id: transformation-id })
)

(define-read-only (get-context-stats (context (string-ascii 50)))
  (map-get? context-categories context)
)

(define-read-only (get-total-transformations)
  (ok (var-get total-transformations))
)

(define-read-only (get-optimization-fee)
  (ok (var-get optimization-fee))
)

(define-read-only (get-top-transformation-by-context (context (string-ascii 50)))
  (match (map-get? context-categories context)
    stats (ok (get most-used-id stats))
    err-not-found
  )
)

