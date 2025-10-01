;; Chain Finance Contract - Multi-tier Supply Chain Financing Platform
;; Provides working capital to suppliers with automated invoice verification

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED u100)
(define-constant ERR_INVALID_AMOUNT u101)
(define-constant ERR_INVOICE_NOT_FOUND u102)
(define-constant ERR_INSUFFICIENT_FUNDS u103)
(define-constant ERR_INVALID_STATUS u104)
(define-constant ERR_EXPIRED_INVOICE u105)
(define-constant ERR_SUPPLIER_NOT_FOUND u106)
(define-constant ERR_BUYER_NOT_FOUND u107)
(define-constant ERR_DELIVERY_NOT_CONFIRMED u108)
(define-constant ERR_FINANCING_LIMIT_EXCEEDED u109)

;; Invoice Status Constants
(define-constant STATUS_PENDING u1)
(define-constant STATUS_VERIFIED u2)
(define-constant STATUS_FUNDED u3)
(define-constant STATUS_DELIVERED u4)
(define-constant STATUS_PAID u5)
(define-constant STATUS_DEFAULTED u6)
(define-constant STATUS_DISPUTED u7)

;; Supplier Tier Constants
(define-constant TIER_1 u1) ;; Direct suppliers to buyers
(define-constant TIER_2 u2) ;; Suppliers to tier-1 suppliers
(define-constant TIER_3 u3) ;; Suppliers to tier-2 suppliers

;; Data Variables
(define-data-var next-invoice-id uint u1)
(define-data-var next-supplier-id uint u1)
(define-data-var next-buyer-id uint u1)
(define-data-var total-invoices-financed uint u0)
(define-data-var total-financing-volume uint u0)
(define-data-var platform-fee-rate uint u200) ;; 2.0%
(define-data-var min-financing-amount uint u1000) ;; Minimum $10 equivalent
(define-data-var max-financing-amount uint u100000000) ;; Maximum $1M equivalent

;; Multi-Tier Invoice Registry
(define-map invoices
  { invoice-id: uint }
  {
    supplier: principal,
    buyer: principal,
    invoice-amount: uint,
    financed-amount: uint,
    interest-rate: uint,
    tier-level: uint,
    due-date: uint,
    creation-timestamp: uint,
    verification-timestamp: uint,
    delivery-timestamp: uint,
    payment-timestamp: uint,
    status: uint,
    invoice-hash: (string-ascii 64),
    goods-description: (string-ascii 200),
    payment-terms-days: uint,
    upstream-supplier: (optional principal),
    delivery-confirmed: bool,
    financing-pool: (optional principal)
  }
)

;; Supply Chain Buyers Registry
(define-map buyers
  { buyer-address: principal }
  {
    company-name: (string-ascii 100),
    registration-number: (string-ascii 50),
    credit-score: uint,
    payment-reliability: uint,
    total-invoices: uint,
    total-volume-processed: uint,
    average-payment-delay: uint,
    default-count: uint,
    verified-status: bool,
    registration-timestamp: uint,
    industry-sector: (string-ascii 50)
  }
)

;; Multi-Tier Supplier Registry  
(define-map suppliers
  { supplier-address: principal }
  {
    company-name: (string-ascii 100),
    business-id: (string-ascii 50),
    supplier-tier: uint,
    total-invoices-created: uint,
    total-financing-received: uint,
    credit-utilization: uint,
    reputation-score: uint,
    verification-status: bool,
    registration-timestamp: uint,
    upstream-buyers: (list 10 principal),
    financing-limit: uint,
    current-exposure: uint
  }
)

;; Financing Pool Registry
(define-map financing-pools
  { pool-address: principal }
  {
    pool-name: (string-ascii 100),
    total-capital: uint,
    available-capital: uint,
    minimum-investment: uint,
    target-annual-return: uint,
    risk-profile: uint,
    active-financings: (list 50 uint),
    pool-investors: (list 20 principal),
    creation-timestamp: uint,
    performance-stats: { total-financed: uint, defaults: uint, returns-paid: uint }
  }
)

;; Goods Delivery Tracking
(define-map delivery-confirmations
  { invoice-id: uint }
  {
    delivery-status: uint,
    delivery-timestamp: uint,
    confirmation-party: principal,
    delivery-location: (string-ascii 100),
    goods-condition: uint,
    delivery-notes: (string-ascii 200)
  }
)

;; Supply Chain Network Mapping
(define-map supply-chain-links
  { upstream: principal, downstream: principal }
  {
    relationship-type: uint,
    total-transactions: uint,
    average-transaction-value: uint,
    payment-history: uint,
    established-date: uint
  }
)

;; Platform Analytics
(define-map platform-metrics
  { metric-period: (string-ascii 20) }
  {
    total-invoices-processed: uint,
    total-financing-volume: uint,
    average-financing-rate: uint,
    supplier-adoption-count: uint,
    buyer-adoption-count: uint,
    default-rate-percentage: uint,
    average-payment-cycle: uint
  }
)

;; Read-Only Functions for Data Retrieval
(define-read-only (get-invoice-details (invoice-id uint))
  (map-get? invoices { invoice-id: invoice-id })
)

(define-read-only (get-buyer-profile (buyer-address principal))
  (map-get? buyers { buyer-address: buyer-address })
)

(define-read-only (get-supplier-profile (supplier-address principal))
  (map-get? suppliers { supplier-address: supplier-address })
)

(define-read-only (get-financing-pool-info (pool-address principal))
  (map-get? financing-pools { pool-address: pool-address })
)

(define-read-only (get-delivery-status (invoice-id uint))
  (map-get? delivery-confirmations { invoice-id: invoice-id })
)

(define-read-only (get-supply-chain-relationship (upstream principal) (downstream principal))
  (map-get? supply-chain-links { upstream: upstream, downstream: downstream })
)

(define-read-only (get-platform-statistics)
  {
    total-invoices: (- (var-get next-invoice-id) u1),
    total-suppliers: (- (var-get next-supplier-id) u1),
    total-buyers: (- (var-get next-buyer-id) u1),
    total-financed: (var-get total-invoices-financed),
    total-volume: (var-get total-financing-volume),
    platform-fee-rate: (var-get platform-fee-rate),
    min-amount: (var-get min-financing-amount),
    max-amount: (var-get max-financing-amount)
  }
)

(define-read-only (calculate-financing-amount 
  (invoice-amount uint)
  (interest-rate uint)
  (financing-days uint)
  )
  (let
    (
      (daily-rate (/ interest-rate u36500)) ;; Convert annual rate to daily
      (interest-amount (/ (* (* invoice-amount daily-rate) financing-days) u10000))
      (financing-fee (/ (* invoice-amount (var-get platform-fee-rate)) u10000))
    )
    (- invoice-amount (+ interest-amount financing-fee))
  )
)

(define-read-only (assess-supplier-creditworthiness (supplier-address principal))
  (match (map-get? suppliers { supplier-address: supplier-address })
    supplier-data
      (let
        (
          (reputation (get reputation-score supplier-data))
          (utilization (get credit-utilization supplier-data))
          (tier-level (get supplier-tier supplier-data))
        )
        {
          credit-score: (+ reputation (- u1000 utilization)),
          recommended-limit: (/ (* (get financing-limit supplier-data) reputation) u100),
          risk-level: (if (> utilization u800) u3 (if (> utilization u500) u2 u1))
        }
      )
    { credit-score: u0, recommended-limit: u0, risk-level: u5 }
  )
)

;; Public Functions for Supply Chain Operations

;; Register Multi-Tier Supplier
(define-public (register-supplier
  (company-name (string-ascii 100))
  (business-id (string-ascii 50))
  (tier-level uint)
  (financing-limit uint)
  (industry-sector (string-ascii 50))
  )
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (supplier-id (var-get next-supplier-id))
    )
    (begin
      (asserts! (<= tier-level TIER_3) (err ERR_INVALID_AMOUNT))
      (asserts! (> financing-limit u0) (err ERR_INVALID_AMOUNT))
      
      (map-set suppliers
        { supplier-address: tx-sender }
        {
          company-name: company-name,
          business-id: business-id,
          supplier-tier: tier-level,
          total-invoices-created: u0,
          total-financing-received: u0,
          credit-utilization: u0,
          reputation-score: u100,
          verification-status: false,
          registration-timestamp: current-time,
          upstream-buyers: (list),
          financing-limit: financing-limit,
          current-exposure: u0
        }
      )
      
      (var-set next-supplier-id (+ supplier-id u1))
      (ok supplier-id)
    )
  )
)

;; Register Supply Chain Buyer
(define-public (register-buyer
  (company-name (string-ascii 100))
  (registration-number (string-ascii 50))
  (industry-sector (string-ascii 50))
  )
  (let
    (
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (buyer-id (var-get next-buyer-id))
    )
    (begin
      (map-set buyers
        { buyer-address: tx-sender }
        {
          company-name: company-name,
          registration-number: registration-number,
          credit-score: u750,
          payment-reliability: u100,
          total-invoices: u0,
          total-volume-processed: u0,
          average-payment-delay: u0,
          default-count: u0,
          verified-status: false,
          registration-timestamp: current-time,
          industry-sector: industry-sector
        }
      )
      
      (var-set next-buyer-id (+ buyer-id u1))
      (ok buyer-id)
    )
  )
)

;; Create Multi-Tier Supply Chain Invoice
(define-public (create-invoice
  (buyer principal)
  (invoice-amount uint)
  (payment-terms-days uint)
  (invoice-hash (string-ascii 64))
  (goods-description (string-ascii 200))
  (tier-level uint)
  (upstream-supplier (optional principal))
  )
  (let
    (
      (invoice-id (var-get next-invoice-id))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (due-date (+ current-time (* payment-terms-days u86400)))
      (supplier-data (unwrap! (map-get? suppliers { supplier-address: tx-sender }) (err ERR_SUPPLIER_NOT_FOUND)))
    )
    (begin
      (asserts! (>= invoice-amount (var-get min-financing-amount)) (err ERR_INVALID_AMOUNT))
      (asserts! (<= invoice-amount (var-get max-financing-amount)) (err ERR_INVALID_AMOUNT))
      (asserts! (> payment-terms-days u0) (err ERR_INVALID_AMOUNT))
      (asserts! (is-some (map-get? buyers { buyer-address: buyer })) (err ERR_BUYER_NOT_FOUND))
      (asserts! (<= tier-level TIER_3) (err ERR_INVALID_AMOUNT))
      
      (map-set invoices
        { invoice-id: invoice-id }
        {
          supplier: tx-sender,
          buyer: buyer,
          invoice-amount: invoice-amount,
          financed-amount: u0,
          interest-rate: u0,
          tier-level: tier-level,
          due-date: due-date,
          creation-timestamp: current-time,
          verification-timestamp: u0,
          delivery-timestamp: u0,
          payment-timestamp: u0,
          status: STATUS_PENDING,
          invoice-hash: invoice-hash,
          goods-description: goods-description,
          payment-terms-days: payment-terms-days,
          upstream-supplier: upstream-supplier,
          delivery-confirmed: false,
          financing-pool: none
        }
      )
      
      ;; Update supplier stats
      (map-set suppliers
        { supplier-address: tx-sender }
        (merge supplier-data { total-invoices-created: (+ (get total-invoices-created supplier-data) u1) })
      )
      
      (var-set next-invoice-id (+ invoice-id u1))
      (ok invoice-id)
    )
  )
)

;; Verify Invoice by Buyer
(define-public (verify-invoice (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) (err ERR_INVOICE_NOT_FOUND)))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (begin
      (asserts! (is-eq (get buyer invoice) tx-sender) (err ERR_NOT_AUTHORIZED))
      (asserts! (is-eq (get status invoice) STATUS_PENDING) (err ERR_INVALID_STATUS))
      
      (map-set invoices
        { invoice-id: invoice-id }
        (merge invoice { 
          status: STATUS_VERIFIED,
          verification-timestamp: current-time
        })
      )
      
      (ok true)
    )
  )
)

;; Finance Invoice with Automated Terms
(define-public (finance-invoice
  (invoice-id uint)
  (interest-rate uint)
  (financing-pool-address (optional principal))
  )
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) (err ERR_INVOICE_NOT_FOUND)))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (supplier-data (unwrap! (map-get? suppliers { supplier-address: (get supplier invoice) }) (err ERR_SUPPLIER_NOT_FOUND)))
      (financing-amount (calculate-financing-amount 
        (get invoice-amount invoice) 
        interest-rate 
        (get payment-terms-days invoice)))
    )
    (begin
      (asserts! (is-eq (get status invoice) STATUS_VERIFIED) (err ERR_INVALID_STATUS))
      (asserts! (> financing-amount u0) (err ERR_INVALID_AMOUNT))
      (asserts! (>= (stx-get-balance tx-sender) financing-amount) (err ERR_INSUFFICIENT_FUNDS))
      (asserts! (<= (+ (get current-exposure supplier-data) financing-amount) 
                    (get financing-limit supplier-data)) (err ERR_FINANCING_LIMIT_EXCEEDED))
      
      ;; Transfer financing to supplier
      (try! (stx-transfer? financing-amount tx-sender (get supplier invoice)))
      
      ;; Update invoice with financing details
      (map-set invoices
        { invoice-id: invoice-id }
        (merge invoice { 
          status: STATUS_FUNDED,
          financed-amount: financing-amount,
          interest-rate: interest-rate,
          financing-pool: financing-pool-address
        })
      )
      
      ;; Update supplier exposure and stats
      (map-set suppliers
        { supplier-address: (get supplier invoice) }
        (merge supplier-data { 
          current-exposure: (+ (get current-exposure supplier-data) financing-amount),
          total-financing-received: (+ (get total-financing-received supplier-data) financing-amount)
        })
      )
      
      ;; Update platform statistics
      (var-set total-invoices-financed (+ (var-get total-invoices-financed) u1))
      (var-set total-financing-volume (+ (var-get total-financing-volume) financing-amount))
      
      (ok financing-amount)
    )
  )
)

;; Confirm Goods Delivery
(define-public (confirm-delivery
  (invoice-id uint)
  (delivery-location (string-ascii 100))
  (goods-condition uint)
  (delivery-notes (string-ascii 200))
  )
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) (err ERR_INVOICE_NOT_FOUND)))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
    )
    (begin
      (asserts! (is-eq (get buyer invoice) tx-sender) (err ERR_NOT_AUTHORIZED))
      (asserts! (is-eq (get status invoice) STATUS_FUNDED) (err ERR_INVALID_STATUS))
      
      ;; Record delivery confirmation
      (map-set delivery-confirmations
        { invoice-id: invoice-id }
        {
          delivery-status: u1,
          delivery-timestamp: current-time,
          confirmation-party: tx-sender,
          delivery-location: delivery-location,
          goods-condition: goods-condition,
          delivery-notes: delivery-notes
        }
      )
      
      ;; Update invoice status
      (map-set invoices
        { invoice-id: invoice-id }
        (merge invoice { 
          status: STATUS_DELIVERED,
          delivery-timestamp: current-time,
          delivery-confirmed: true
        })
      )
      
      (ok true)
    )
  )
)

;; Process Final Payment
(define-public (process-payment (invoice-id uint))
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) (err ERR_INVOICE_NOT_FOUND)))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (payment-amount (get invoice-amount invoice))
      (supplier-data (unwrap! (map-get? suppliers { supplier-address: (get supplier invoice) }) (err ERR_SUPPLIER_NOT_FOUND)))
    )
    (begin
      (asserts! (is-eq (get buyer invoice) tx-sender) (err ERR_NOT_AUTHORIZED))
      (asserts! (is-eq (get status invoice) STATUS_DELIVERED) (err ERR_INVALID_STATUS))
      (asserts! (>= (stx-get-balance tx-sender) payment-amount) (err ERR_INSUFFICIENT_FUNDS))
      
      ;; Transfer payment to financing pool or contract
      (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
      
      ;; Update invoice to paid status
      (map-set invoices
        { invoice-id: invoice-id }
        (merge invoice { 
          status: STATUS_PAID,
          payment-timestamp: current-time
        })
      )
      
      ;; Reduce supplier exposure
      (map-set suppliers
        { supplier-address: (get supplier invoice) }
        (merge supplier-data { 
          current-exposure: (- (get current-exposure supplier-data) (get financed-amount invoice))
        })
      )
      
      (ok payment-amount)
    )
  )
)

