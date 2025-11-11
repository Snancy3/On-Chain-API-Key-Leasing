(define-non-fungible-token api-lease uint)

(define-data-var next-lease-id uint u1)
(define-data-var contract-owner principal tx-sender)

(define-map lease-data
  { lease-id: uint }
  {
    api-key-hash: (buff 32),
    lessor: principal,
    lessee: (optional principal),
    price-per-block: uint,
    max-duration: uint,
    start-block: (optional uint),
    end-block: (optional uint),
    active: bool
  }
)

(define-map active-leases
  { lessee: principal }
  { lease-id: uint }
)

(define-map api-usage
  { lease-id: uint }
  { requests-made: uint, last-request-block: uint }
)

(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-LEASE-NOT-FOUND (err u101))
(define-constant ERR-LEASE-EXPIRED (err u102))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u103))
(define-constant ERR-LEASE-ALREADY-ACTIVE (err u104))
(define-constant ERR-INVALID-DURATION (err u105))
(define-constant ERR-NOT-LEASE-OWNER (err u106))

(define-read-only (get-contract-owner)
  (var-get contract-owner)
)

(define-read-only (get-next-lease-id)
  (var-get next-lease-id)
)

(define-read-only (get-lease-info (lease-id uint))
  (map-get? lease-data { lease-id: lease-id })
)

(define-read-only (get-user-active-lease (user principal))
  (map-get? active-leases { lessee: user })
)

(define-read-only (get-api-usage (lease-id uint))
  (map-get? api-usage { lease-id: lease-id })
)

(define-read-only (is-lease-valid (lease-id uint))
  (match (map-get? lease-data { lease-id: lease-id })
    lease-info
    (and
      (get active lease-info)
      (is-some (get start-block lease-info))
      (is-some (get end-block lease-info))
      (<= (unwrap-panic (get start-block lease-info)) stacks-block-height)
      (> (unwrap-panic (get end-block lease-info)) stacks-block-height)
    )
    false
  )
)

(define-public (create-lease (api-key-hash (buff 32)) (price-per-block uint) (max-duration uint))
  (let
    ((lease-id (var-get next-lease-id)))
    (try! (nft-mint? api-lease lease-id tx-sender))
    (map-set lease-data
      { lease-id: lease-id }
      {
        api-key-hash: api-key-hash,
        lessor: tx-sender,
        lessee: none,
        price-per-block: price-per-block,
        max-duration: max-duration,
        start-block: none,
        end-block: none,
        active: false
      }
    )
    (var-set next-lease-id (+ lease-id u1))
    (ok lease-id)
  )
)

(define-public (lease-api-key (lease-id uint) (duration uint))
  (let
    (
      (lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (total-cost (* (get price-per-block lease-info) duration))
      (start-block stacks-block-height)
      (end-block (+ start-block duration))
    )
    (asserts! (not (get active lease-info)) ERR-LEASE-ALREADY-ACTIVE)
    (asserts! (<= duration (get max-duration lease-info)) ERR-INVALID-DURATION)
    (asserts! (>= (stx-get-balance tx-sender) total-cost) ERR-INSUFFICIENT-PAYMENT)
    
    (try! (stx-transfer? total-cost tx-sender (get lessor lease-info)))
    
    (map-set lease-data
      { lease-id: lease-id }
      (merge lease-info {
        lessee: (some tx-sender),
        start-block: (some start-block),
        end-block: (some end-block),
        active: true
      })
    )
    
    (map-set active-leases
      { lessee: tx-sender }
      { lease-id: lease-id }
    )
    
    (map-set api-usage
      { lease-id: lease-id }
      { requests-made: u0, last-request-block: u0 }
    )
    
    (ok true)
  )
)

(define-public (use-api (lease-id uint))
  (let
    (
      (lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (usage-info (default-to { requests-made: u0, last-request-block: u0 } 
                   (map-get? api-usage { lease-id: lease-id })))
    )
    (asserts! (is-eq (some tx-sender) (get lessee lease-info)) ERR-NOT-AUTHORIZED)
    (asserts! (is-lease-valid lease-id) ERR-LEASE-EXPIRED)
    
    (map-set api-usage
      { lease-id: lease-id }
      {
        requests-made: (+ (get requests-made usage-info) u1),
        last-request-block: stacks-block-height
      }
    )
    
    (ok (get api-key-hash lease-info))
  )
)

(define-public (end-lease (lease-id uint))
  (let
    ((lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND)))
    (asserts! (or 
      (is-eq tx-sender (get lessor lease-info))
      (is-eq (some tx-sender) (get lessee lease-info))
    ) ERR-NOT-AUTHORIZED)
    
    (match (get lessee lease-info)
      lessee-principal
      (map-delete active-leases { lessee: lessee-principal })
      true
    )
    
    (map-set lease-data
      { lease-id: lease-id }
      (merge lease-info {
        lessee: none,
        start-block: none,
        end-block: none,
        active: false
      })
    )
    
    (ok true)
  )
)

(define-public (update-lease-price (lease-id uint) (new-price uint))
  (let
    ((lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get lessor lease-info)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get active lease-info)) ERR-LEASE-ALREADY-ACTIVE)
    
    (map-set lease-data
      { lease-id: lease-id }
      (merge lease-info { price-per-block: new-price })
    )
    
    (ok true)
  )
)

(define-public (transfer-lease-ownership (lease-id uint) (new-owner principal))
  (let
    ((lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get lessor lease-info)) ERR-NOT-AUTHORIZED)
    
    (try! (nft-transfer? api-lease lease-id tx-sender new-owner))
    
    (map-set lease-data
      { lease-id: lease-id }
      (merge lease-info { lessor: new-owner })
    )
    
    (ok true)
  )
)

(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
    (var-set contract-owner new-owner)
    (ok true)
  )
)


(define-constant ERR-INVALID-RATING (err u107))
(define-constant ERR-ALREADY-RATED (err u108))
(define-constant ERR-LEASE-STILL-ACTIVE (err u109))
(define-constant MIN-RATING u1)
(define-constant MAX-RATING u5)

(define-map lease-ratings
  { lease-id: uint }
  { rating: uint, feedback-hash: (optional (buff 32)), rated-at: uint }
)

(define-map lessor-reputation
  { lessor: principal }
  { total-rating-sum: uint, total-reviews: uint, last-updated: uint }
)

(define-read-only (get-lease-rating (lease-id uint))
  (map-get? lease-ratings { lease-id: lease-id })
)

(define-read-only (get-lessor-reputation (lessor principal))
  (map-get? lessor-reputation { lessor: lessor })
)

(define-read-only (get-lessor-average-rating (lessor principal))
  (match (map-get? lessor-reputation { lessor: lessor })
    reputation-data
    (if (> (get total-reviews reputation-data) u0)
      (some (/ (get total-rating-sum reputation-data) (get total-reviews reputation-data)))
      none
    )
    none
  )
)

(define-public (rate-lease (lease-id uint) (rating uint) (feedback-hash (optional (buff 32))))
  (let
    (
      (lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (lessor (get lessor lease-info))
      (current-reputation (default-to { total-rating-sum: u0, total-reviews: u0, last-updated: u0 }
                          (map-get? lessor-reputation { lessor: lessor })))
    )
    (asserts! (is-eq (some tx-sender) (get lessee lease-info)) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= rating MIN-RATING) (<= rating MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (not (is-lease-valid lease-id)) ERR-LEASE-STILL-ACTIVE)
    (asserts! (is-none (map-get? lease-ratings { lease-id: lease-id })) ERR-ALREADY-RATED)

    (map-set lease-ratings
      { lease-id: lease-id }
      { rating: rating, feedback-hash: feedback-hash, rated-at: stacks-block-height }
    )

    (map-set lessor-reputation
      { lessor: lessor }
      {
        total-rating-sum: (+ (get total-rating-sum current-reputation) rating),
        total-reviews: (+ (get total-reviews current-reputation) u1),
        last-updated: stacks-block-height
      }
    )

    (ok true)
  )
)

(define-constant ERR-CANNOT-EXTEND (err u110))
(define-constant ERR-EXTENSION-TOO-LONG (err u111))

(define-constant LOYALTY-TIER-1-REQUESTS u50)
(define-constant LOYALTY-TIER-2-REQUESTS u200)
(define-constant LOYALTY-TIER-1-DISCOUNT u5)
(define-constant LOYALTY-TIER-2-DISCOUNT u15)
(define-constant MAX-DISCOUNT u20)

(define-map extension-history
  { lease-id: uint }
  { extensions-count: uint, total-blocks-extended: uint }
)

(define-read-only (get-extension-history (lease-id uint))
  (map-get? extension-history { lease-id: lease-id })
)

(define-read-only (calculate-loyalty-discount (lease-id uint))
  (let
    (
      (usage (default-to { requests-made: u0, last-request-block: u0 }
              (map-get? api-usage { lease-id: lease-id })))
      (requests (get requests-made usage))
    )
    (if (>= requests LOYALTY-TIER-2-REQUESTS)
      LOYALTY-TIER-2-DISCOUNT
      (if (>= requests LOYALTY-TIER-1-REQUESTS)
        LOYALTY-TIER-1-DISCOUNT
        u0
      )
    )
  )
)

(define-public (extend-lease (lease-id uint) (additional-blocks uint))
  (let
    (
      (lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (current-end (unwrap! (get end-block lease-info) ERR-CANNOT-EXTEND))
      (new-end (+ current-end additional-blocks))
      (total-duration (- new-end (unwrap-panic (get start-block lease-info))))
      (base-cost (* (get price-per-block lease-info) additional-blocks))
      (discount-percentage (calculate-loyalty-discount lease-id))
      (discount-amount (/ (* base-cost discount-percentage) u100))
      (final-cost (- base-cost discount-amount))
      (ext-history (default-to { extensions-count: u0, total-blocks-extended: u0 }
                    (map-get? extension-history { lease-id: lease-id })))
    )
    (asserts! (is-eq (some tx-sender) (get lessee lease-info)) ERR-NOT-AUTHORIZED)
    (asserts! (get active lease-info) ERR-CANNOT-EXTEND)
    (asserts! (> current-end stacks-block-height) ERR-LEASE-EXPIRED)
    (asserts! (<= total-duration (get max-duration lease-info)) ERR-EXTENSION-TOO-LONG)
    
    (try! (stx-transfer? final-cost tx-sender (get lessor lease-info)))
    
    (map-set lease-data
      { lease-id: lease-id }
      (merge lease-info { end-block: (some new-end) })
    )
    
    (map-set extension-history
      { lease-id: lease-id }
      {
        extensions-count: (+ (get extensions-count ext-history) u1),
        total-blocks-extended: (+ (get total-blocks-extended ext-history) additional-blocks)
      }
    )
    
    (ok { cost-paid: final-cost, discount-applied: discount-amount })
  )
)

(define-constant ERR-INVALID-SHARE (err u112))
(define-constant ERR-TOO-MANY-PARTNERS (err u113))
(define-constant ERR-SHARE-OVERFLOW (err u114))
(define-constant MAX-PARTNERS u3)
(define-constant MAX-TOTAL-SHARE u40)

(define-map revenue-partners
  { lease-id: uint, partner: principal }
  { share-percentage: uint }
)

(define-map lease-partner-count
  { lease-id: uint }
  { count: uint }
)

(define-read-only (get-partner-share (lease-id uint) (partner principal))
  (map-get? revenue-partners { lease-id: lease-id, partner: partner })
)

(define-read-only (get-partner-count (lease-id uint))
  (default-to { count: u0 } (map-get? lease-partner-count { lease-id: lease-id }))
)

(define-public (configure-revenue-partner (lease-id uint) (partner principal) (share-percentage uint))
  (let
    (
      (lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (current-count (get count (get-partner-count lease-id)))
      (is-new-partner (is-none (get-partner-share lease-id partner)))
    )
    (asserts! (is-eq tx-sender (get lessor lease-info)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get active lease-info)) ERR-LEASE-ALREADY-ACTIVE)
    (asserts! (and (> share-percentage u0) (<= share-percentage MAX-TOTAL-SHARE)) ERR-INVALID-SHARE)
    (asserts! (or (not is-new-partner) (< current-count MAX-PARTNERS)) ERR-TOO-MANY-PARTNERS)
    
    (map-set revenue-partners
      { lease-id: lease-id, partner: partner }
      { share-percentage: share-percentage }
    )
    
    (if is-new-partner
      (map-set lease-partner-count
        { lease-id: lease-id }
        { count: (+ current-count u1) }
      )
      true
    )
    
    (ok true)
  )
)

(define-public (remove-revenue-partner (lease-id uint) (partner principal))
  (let
    (
      (lease-info (unwrap! (map-get? lease-data { lease-id: lease-id }) ERR-LEASE-NOT-FOUND))
      (current-count (get count (get-partner-count lease-id)))
    )
    (asserts! (is-eq tx-sender (get lessor lease-info)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get active lease-info)) ERR-LEASE-ALREADY-ACTIVE)
    (asserts! (is-some (get-partner-share lease-id partner)) ERR-LEASE-NOT-FOUND)
    
    (map-delete revenue-partners { lease-id: lease-id, partner: partner })
    (map-set lease-partner-count
      { lease-id: lease-id }
      { count: (- current-count u1) }
    )
    
    (ok true)
  )
)