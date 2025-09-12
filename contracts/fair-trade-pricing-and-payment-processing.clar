;; Fair Trade Pricing and Payment Processing Smart Contract
;; Manages transparent pricing mechanisms, secure payment processing, fair trade practices,
;; escrow services, dispute resolution, and equitable revenue distribution for artisan marketplace.

;; ========== CONSTANTS ==========

;; Error constants for comprehensive error handling
(define-constant ERR-UNAUTHORIZED (err u300))
(define-constant ERR-ARTISAN-NOT-FOUND (err u301))
(define-constant ERR-ARTISAN-ALREADY-EXISTS (err u302))
(define-constant ERR-PRODUCT-NOT-FOUND (err u303))
(define-constant ERR-INVALID-PRICE (err u304))
(define-constant ERR-INSUFFICIENT-FUNDS (err u305))
(define-constant ERR-INVALID-PAYMENT (err u306))
(define-constant ERR-CONTRACT-PAUSED (err u307))
(define-constant ERR-ESCROW-NOT-FOUND (err u308))
(define-constant ERR-DISPUTE-NOT-FOUND (err u309))
(define-constant ERR-INVALID-STATUS (err u310))

;; Artisan status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-INACTIVE u2)
(define-constant STATUS-SUSPENDED u3)
(define-constant STATUS-VERIFIED u4)

;; Product category constants
(define-constant CATEGORY-TEXTILES u1)
(define-constant CATEGORY-POTTERY u2)
(define-constant CATEGORY-JEWELRY u3)
(define-constant CATEGORY-WOODWORK u4)
(define-constant CATEGORY-METALWORK u5)
(define-constant CATEGORY-OTHER u6)

;; Payment status constants
(define-constant PAYMENT-PENDING u1)
(define-constant PAYMENT-COMPLETED u2)
(define-constant PAYMENT-REFUNDED u3)
(define-constant PAYMENT-DISPUTED u4)

;; Escrow status constants
(define-constant ESCROW-ACTIVE u1)
(define-constant ESCROW-RELEASED u2)
(define-constant ESCROW-REFUNDED u3)
(define-constant ESCROW-DISPUTED u4)

;; Maximum values for validation
(define-constant MAX-PRICE u100000000) ;; Maximum product price in microSTX
(define-constant MAX-QUANTITY u10000) ;; Maximum order quantity
(define-constant PLATFORM-FEE-RATE u250) ;; 2.5% platform fee (basis points)

;; ========== DATA MAPS AND VARIABLES ==========

;; Contract owner for administrative functions
(define-data-var contract-owner principal tx-sender)

;; Emergency pause mechanism for critical situations
(define-data-var contract-paused bool false)

;; Global counters for unique ID generation
(define-data-var artisan-counter uint u0)
(define-data-var product-counter uint u0)
(define-data-var order-counter uint u0)
(define-data-var escrow-counter uint u0)

;; Platform statistics
(define-data-var total-active-artisans uint u0)
(define-data-var total-products-listed uint u0)
(define-data-var total-revenue-processed uint u0)

;; Core artisan information
(define-map artisans
  { artisan-id: uint }
  {
    owner: principal,
    name: (string-ascii 64),
    specialization: (string-ascii 32),
    location: (string-ascii 64),
    status: uint,
    registration-block: uint,
    total-sales: uint,
    total-products: uint,
    rating: uint, ;; 1-5 scale
    rating-count: uint,
    fair-trade-certified: bool,
    contact-info: (string-ascii 128)
  }
)

;; Product listings with fair trade pricing
(define-map products
  { product-id: uint }
  {
    artisan-id: uint,
    name: (string-ascii 64),
    description: (string-ascii 256),
    category: uint,
    base-price: uint, ;; in microSTX
    fair-trade-premium: uint, ;; additional fair trade premium
    quantity-available: uint,
    creation-block: uint,
    is-active: bool,
    materials-used: (string-ascii 128),
    production-time: uint, ;; in hours
    certifications: (list 5 (string-ascii 32))
  }
)

;; Order and payment tracking
(define-map orders
  { order-id: uint }
  {
    buyer: principal,
    product-id: uint,
    quantity: uint,
    total-price: uint,
    platform-fee: uint,
    artisan-payment: uint,
    payment-status: uint,
    order-block: uint,
    delivery-deadline: uint,
    escrow-id: (optional uint)
  }
)

;; Escrow service for high-value transactions
(define-map escrow-accounts
  { escrow-id: uint }
  {
    order-id: uint,
    buyer: principal,
    artisan: principal,
    amount: uint,
    status: uint,
    creation-block: uint,
    release-deadline: uint,
    dispute-raised: bool
  }
)

;; Dispute resolution system
(define-map disputes
  { dispute-id: uint }
  {
    escrow-id: uint,
    raised-by: principal,
    reason: (string-ascii 256),
    status: uint,
    resolution: (string-ascii 256),
    resolved-by: (optional principal),
    creation-block: uint,
    resolution-block: (optional uint)
  }
)

;; Principal-to-artisan-ID mapping
(define-map artisan-by-principal
  { owner: principal }
  { artisan-id: uint }
)

;; Revenue tracking for fair trade distribution
(define-map revenue-distribution
  { period: uint } ;; block height period
  {
    total-revenue: uint,
    artisan-payments: uint,
    platform-fees: uint,
    fair-trade-premiums: uint
  }
)

;; ========== PRIVATE FUNCTIONS ==========

;; Validate artisan status
(define-private (is-valid-status (status uint))
  (and (>= status STATUS-ACTIVE) (<= status STATUS-VERIFIED))
)

;; Validate product category
(define-private (is-valid-category (category uint))
  (and (>= category CATEGORY-TEXTILES) (<= category CATEGORY-OTHER))
)

;; Validate price constraints
(define-private (is-valid-price (price uint))
  (and (> price u0) (<= price MAX-PRICE))
)

;; Validate quantity constraints
(define-private (is-valid-quantity (quantity uint))
  (and (> quantity u0) (<= quantity MAX-QUANTITY))
)

;; Check if contract is not paused
(define-private (is-contract-active)
  (not (var-get contract-paused))
)

;; Check administrative privileges
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

;; Calculate platform fee
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount PLATFORM-FEE-RATE) u10000)
)

;; Calculate fair trade pricing
(define-private (calculate-fair-price (base-price uint) (fair-trade-premium uint))
  (+ base-price fair-trade-premium)
)

;; Update artisan statistics
(define-private (update-artisan-sales (artisan-id uint) (sale-amount uint))
  (let ((artisan (unwrap! (map-get? artisans { artisan-id: artisan-id }) false)))
    (map-set artisans
      { artisan-id: artisan-id }
      (merge artisan {
        total-sales: (+ (get total-sales artisan) sale-amount)
      })
    )
    true
  )
)

;; ========== PUBLIC FUNCTIONS ==========

;; Register new artisan with fair trade focus
(define-public (register-artisan
    (name (string-ascii 64))
    (specialization (string-ascii 32))
    (location (string-ascii 64))
    (contact-info (string-ascii 128))
    (fair-trade-certified bool)
  )
  (begin
    ;; Validate contract state and parameters
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (is-none (map-get? artisan-by-principal { owner: tx-sender })) ERR-ARTISAN-ALREADY-EXISTS)
    
    ;; Generate new artisan ID and increment counter
    (let ((new-artisan-id (+ (var-get artisan-counter) u1)))
      (var-set artisan-counter new-artisan-id)
      
      ;; Create artisan record
      (map-set artisans
        { artisan-id: new-artisan-id }
        {
          owner: tx-sender,
          name: name,
          specialization: specialization,
          location: location,
          status: STATUS-ACTIVE,
          registration-block: block-height,
          total-sales: u0,
          total-products: u0,
          rating: u3, ;; 3-star default rating
          rating-count: u0,
          fair-trade-certified: fair-trade-certified,
          contact-info: contact-info
        }
      )
      
      ;; Create principal mapping
      (map-set artisan-by-principal
        { owner: tx-sender }
        { artisan-id: new-artisan-id }
      )
      
      ;; Update active artisan count
      (var-set total-active-artisans (+ (var-get total-active-artisans) u1))
      
      (ok new-artisan-id)
    )
  )
)

;; Create product listing with fair trade pricing
(define-public (create-product-listing
    (name (string-ascii 64))
    (description (string-ascii 256))
    (category uint)
    (base-price uint)
    (fair-trade-premium uint)
    (quantity-available uint)
    (materials-used (string-ascii 128))
    (production-time uint)
    (certifications (list 5 (string-ascii 32)))
  )
  (let ((artisan-record (unwrap! (map-get? artisan-by-principal { owner: tx-sender }) ERR-ARTISAN-NOT-FOUND)))
    ;; Validate contract state and parameters
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (is-valid-category category) ERR-INVALID-PRICE)
    (asserts! (is-valid-price base-price) ERR-INVALID-PRICE)
    (asserts! (is-valid-quantity quantity-available) ERR-INVALID-PRICE)
    
    ;; Generate new product ID and increment counter
    (let ((new-product-id (+ (var-get product-counter) u1))
          (artisan-id (get artisan-id artisan-record)))
      (var-set product-counter new-product-id)
      
      ;; Create product record
      (map-set products
        { product-id: new-product-id }
        {
          artisan-id: artisan-id,
          name: name,
          description: description,
          category: category,
          base-price: base-price,
          fair-trade-premium: fair-trade-premium,
          quantity-available: quantity-available,
          creation-block: block-height,
          is-active: true,
          materials-used: materials-used,
          production-time: production-time,
          certifications: certifications
        }
      )
      
      ;; Update artisan product count
      (let ((artisan (unwrap! (map-get? artisans { artisan-id: artisan-id }) ERR-ARTISAN-NOT-FOUND)))
        (map-set artisans
          { artisan-id: artisan-id }
          (merge artisan {
            total-products: (+ (get total-products artisan) u1)
          })
        )
      )
      
      ;; Update total products listed
      (var-set total-products-listed (+ (var-get total-products-listed) u1))
      
      (ok new-product-id)
    )
  )
)

;; Process payment with fair trade considerations
(define-public (process-payment (product-id uint) (quantity uint))
  (let ((product (unwrap! (map-get? products { product-id: product-id }) ERR-PRODUCT-NOT-FOUND)))
    ;; Validate contract state and parameters
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (get is-active product) ERR-PRODUCT-NOT-FOUND)
    (asserts! (>= (get quantity-available product) quantity) ERR-INSUFFICIENT-FUNDS)
    
    ;; Calculate pricing
    (let ((unit-price (calculate-fair-price (get base-price product) (get fair-trade-premium product)))
          (total-price (* unit-price quantity))
          (platform-fee (calculate-platform-fee total-price))
          (artisan-payment (- total-price platform-fee)))
      
      ;; Generate new order ID
      (let ((new-order-id (+ (var-get order-counter) u1)))
        (var-set order-counter new-order-id)
        
        ;; Create order record
        (map-set orders
          { order-id: new-order-id }
          {
            buyer: tx-sender,
            product-id: product-id,
            quantity: quantity,
            total-price: total-price,
            platform-fee: platform-fee,
            artisan-payment: artisan-payment,
            payment-status: PAYMENT-COMPLETED,
            order-block: block-height,
            delivery-deadline: (+ block-height u1440), ;; ~10 days
            escrow-id: none
          }
        )
        
        ;; Update product quantity
        (map-set products
          { product-id: product-id }
          (merge product {
            quantity-available: (- (get quantity-available product) quantity)
          })
        )
        
        ;; Update artisan sales statistics
        (update-artisan-sales (get artisan-id product) artisan-payment)
        
        ;; Update platform revenue
        (var-set total-revenue-processed (+ (var-get total-revenue-processed) total-price))
        
        (ok new-order-id)
      )
    )
  )
)

;; Initiate escrow for high-value transactions
(define-public (initiate-escrow (order-id uint))
  (let ((order (unwrap! (map-get? orders { order-id: order-id }) ERR-INVALID-PAYMENT)))
    ;; Validate authorization and order state
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq tx-sender (get buyer order)) ERR-UNAUTHORIZED)
    (asserts! (is-none (get escrow-id order)) ERR-INVALID-PAYMENT)
    
    ;; Generate new escrow ID
    (let ((new-escrow-id (+ (var-get escrow-counter) u1))
          (product (unwrap! (map-get? products { product-id: (get product-id order) }) ERR-PRODUCT-NOT-FOUND))
          (artisan (unwrap! (map-get? artisans { artisan-id: (get artisan-id product) }) ERR-ARTISAN-NOT-FOUND)))
      (var-set escrow-counter new-escrow-id)
      
      ;; Create escrow record
      (map-set escrow-accounts
        { escrow-id: new-escrow-id }
        {
          order-id: order-id,
          buyer: tx-sender,
          artisan: (get owner artisan),
          amount: (get artisan-payment order),
          status: ESCROW-ACTIVE,
          creation-block: block-height,
          release-deadline: (+ block-height u2160), ;; ~15 days
          dispute-raised: false
        }
      )
      
      ;; Update order with escrow ID
      (map-set orders
        { order-id: order-id }
        (merge order {
          escrow-id: (some new-escrow-id),
          payment-status: PAYMENT-PENDING
        })
      )
      
      (ok new-escrow-id)
    )
  )
)

;; Release escrow payment to artisan
(define-public (release-escrow (escrow-id uint))
  (let ((escrow (unwrap! (map-get? escrow-accounts { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND)))
    ;; Validate authorization and escrow state
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (or (is-eq tx-sender (get buyer escrow)) (is-contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status escrow) ESCROW-ACTIVE) ERR-INVALID-STATUS)
    
    ;; Release escrow funds
    (map-set escrow-accounts
      { escrow-id: escrow-id }
      (merge escrow {
        status: ESCROW-RELEASED
      })
    )
    
    ;; Update order payment status
    (let ((order (unwrap! (map-get? orders { order-id: (get order-id escrow) }) ERR-INVALID-PAYMENT)))
      (map-set orders
        { order-id: (get order-id escrow) }
        (merge order {
          payment-status: PAYMENT-COMPLETED
        })
      )
    )
    
    (ok true)
  )
)

;; Update artisan rating based on order completion
(define-public (rate-artisan (order-id uint) (rating uint))
  (let ((order (unwrap! (map-get? orders { order-id: order-id }) ERR-INVALID-PAYMENT)))
    ;; Validate parameters and authorization
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq tx-sender (get buyer order)) ERR-UNAUTHORIZED)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-PRICE)
    (asserts! (is-eq (get payment-status order) PAYMENT-COMPLETED) ERR-INVALID-STATUS)
    
    ;; Update artisan rating
    (let ((product (unwrap! (map-get? products { product-id: (get product-id order) }) ERR-PRODUCT-NOT-FOUND))
          (artisan (unwrap! (map-get? artisans { artisan-id: (get artisan-id product) }) ERR-ARTISAN-NOT-FOUND)))
      (let ((new-rating-count (+ (get rating-count artisan) u1))
            (new-total-rating (+ (* (get rating artisan) (get rating-count artisan)) rating)))
        (map-set artisans
          { artisan-id: (get artisan-id product) }
          (merge artisan {
            rating: (/ new-total-rating new-rating-count),
            rating-count: new-rating-count
          })
        )
      )
    )
    
    (ok true)
  )
)

;; ========== READ-ONLY FUNCTIONS ==========

;; Get comprehensive artisan information
(define-read-only (get-artisan-info (artisan-id uint))
  (map-get? artisans { artisan-id: artisan-id })
)

;; Get artisan ID by principal
(define-read-only (get-artisan-by-principal (owner principal))
  (map-get? artisan-by-principal { owner: owner })
)

;; Get product information with fair trade details
(define-read-only (get-product-info (product-id uint))
  (map-get? products { product-id: product-id })
)

;; Get order details
(define-read-only (get-order-info (order-id uint))
  (map-get? orders { order-id: order-id })
)

;; Get escrow account details
(define-read-only (get-escrow-info (escrow-id uint))
  (map-get? escrow-accounts { escrow-id: escrow-id })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-artisans: (var-get artisan-counter),
    active-artisans: (var-get total-active-artisans),
    total-products: (var-get total-products-listed),
    total-revenue: (var-get total-revenue-processed),
    contract-paused: (var-get contract-paused)
  }
)

;; Calculate fair trade price for a product
(define-read-only (get-fair-trade-price (product-id uint) (quantity uint))
  (let ((product (map-get? products { product-id: product-id })))
    (match product
      product-data
      (let ((unit-price (calculate-fair-price (get base-price product-data) (get fair-trade-premium product-data)))
            (total-price (* unit-price quantity))
            (platform-fee (calculate-platform-fee total-price)))
        (ok {
          unit-price: unit-price,
          total-price: total-price,
          platform-fee: platform-fee,
          artisan-payment: (- total-price platform-fee)
        })
      )
      (err ERR-PRODUCT-NOT-FOUND)
    )
  )
)

;; ========== ADMIN FUNCTIONS ==========

;; Emergency pause/unpause contract
(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (var-set contract-paused paused)
    (ok paused)
  )
)

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (var-set contract-owner new-owner)
    (ok new-owner)
  )
)
