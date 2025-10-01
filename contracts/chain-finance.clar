;; Supply Chain Invoice Financing Smart Contract
;; Decentralized invoice factoring with instant liquidity

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED u100)
(define-constant ERR_INVALID_AMOUNT u101)
(define-constant ERR_INVOICE_NOT_FOUND u102)
(define-constant ERR_INSUFFICIENT_FUNDS u103)
(define-constant ERR_INVALID_STATUS u104)
(define-constant ERR_EXPIRED_INVOICE u105)

;; Status Constants
(define-constant STATUS_PENDING u1)
(define-constant STATUS_VERIFIED u2)
(define-constant STATUS_FUNDED u3)
(define-constant STATUS_PAID u4)
(define-constant STATUS_DEFAULTED u5)

;; Data Variables
(define-data-var next-invoice-id uint u1)
(define-data-var total-invoices-funded uint u0)
(define-data-var total-funding-amount uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5%

;; Invoice Registry
(define-map invoices
  { invoice-id: uint }
  {
    supplier: principal,
    buyer: principal,
    invoice-amount: uint,
    discount-rate: uint,
    funding-amount: uint,
    due-date: uint,
    creation-date: uint,
    verification-date: uint,
    payment-date: uint,
    status: uint,
    invoice-hash: (string-ascii 64),
    payment-terms-days: uint
  }
)

;; Buyer Registry
(define-map buyers
  { buyer: principal }
  {
    company-name: (string-ascii 100),
    credit-rating: uint,
    payment-history-score: uint,
    total-invoices-processed: uint,
    total-amount-processed: uint,
    default-rate: uint,
    verified: bool
  }
)

;; Supplier Registry  
(define-map suppliers
  { supplier: principal }
  {
    company-name: (string-ascii 100),
    business-registration: (string-ascii 100),
    total-invoices-sold: uint,
    total-amount-received: uint,
    average-discount-rate: uint,
    reputation-score: uint,
    verified: bool
  }
)

;; Investment Pools
(define-map funding-pools
  { pool-id: uint }
  {
    pool-name: (string-ascii 100),
    total-capital: uint,
    available-capital: uint,
    target-return: uint,
    risk-tolerance: uint,
    funded-invoices: (list 100 uint),
    investors: (list 50 principal),
    performance-metrics: { total-returns: uint, default-rate: uint }
  }
)

;; Market Analytics
(define-map market-data
  { period: (string-ascii 20) }
  {
    average-discount-rate: uint,
    total-volume: uint,
    total-transactions: uint,
    average-payment-period: uint,
    default-rate: uint
  }
)

;; Read-only Functions
(define-read-only (get-invoice (invoice-id uint))
  (map-get? invoices { invoice-id: invoice-id })
)

(define-read-only (get-buyer-info (buyer principal))
  (map-get? buyers { buyer: buyer })
)

(define-read-only (get-supplier-info (supplier principal))
  (map-get? suppliers { supplier: supplier })
)

(define-read-only (get-platform-stats)
  {
    total-invoices: (- (var-get next-invoice-id) u1),
    total-funded: (var-get total-invoices-funded),
    total-volume: (var-get total-funding-amount),
    platform-fee: (var-get platform-fee-percentage)
  }
)

(define-read-only (calculate-discount-amount 
  (invoice-amount uint)
  (discount-rate uint)
  (payment-terms-days uint)
  )
  (let
    (
      (annual-rate (/ (* discount-rate u365) u10000))
      (time-factor (/ payment-terms-days u365))
      (discount-amount (/ (* (* invoice-amount annual-rate) time-factor) u100))
    )
    (- invoice-amount discount-amount)
  )
)

;; Public Functions
(define-public (register-supplier
  (company-name (string-ascii 100))
  (business-registration (string-ascii 100))
  )
  (begin
    (map-set suppliers
      { supplier: tx-sender }
      {
        company-name: company-name,
        business-registration: business-registration,
        total-invoices-sold: u0,
        total-amount-received: u0,
        average-discount-rate: u0,
        reputation-score: u100,
        verified: false
      }
    )
    (ok true)
  )
)

(define-public (register-buyer
  (company-name (string-ascii 100))
  )
  (begin
    (map-set buyers
      { buyer: tx-sender }
      {
        company-name: company-name,
        credit-rating: u750, ;; Default rating
        payment-history-score: u100,
        total-invoices-processed: u0,
        total-amount-processed: u0,
        default-rate: u0,
        verified: false
      }
    )
    (ok true)
  )
)

(define-public (create-invoice
  (buyer principal)
  (invoice-amount uint)
  (payment-terms-days uint)
  (invoice-hash (string-ascii 64))
  )
  (let
    (
      (invoice-id (var-get next-invoice-id))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (due-date (+ current-time (* payment-terms-days u86400)))
    )
    (begin
      (asserts! (> invoice-amount u0) (err ERR_INVALID_AMOUNT))
      (asserts! (> payment-terms-days u0) (err ERR_INVALID_AMOUNT))
      (asserts! (is-some (map-get? suppliers { supplier: tx-sender })) (err ERR_NOT_AUTHORIZED))
      (asserts! (is-some (map-get? buyers { buyer: buyer })) (err ERR_INVALID_STATUS))
      
      (map-set invoices
        { invoice-id: invoice-id }
        {
          supplier: tx-sender,
          buyer: buyer,
          invoice-amount: invoice-amount,
          discount-rate: u0,
          funding-amount: u0,
          due-date: due-date,
          creation-date: current-time,
          verification-date: u0,
          payment-date: u0,
          status: STATUS_PENDING,
          invoice-hash: invoice-hash,
          payment-terms-days: payment-terms-days
        }
      )
      
      (var-set next-invoice-id (+ invoice-id u1))
      (ok invoice-id)
    )
  )
)

(define-public (verify-invoice
  (invoice-id uint)
  )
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
          verification-date: current-time
        })
      )
      
      (ok true)
    )
  )
)

(define-public (fund-invoice
  (invoice-id uint)
  (discount-rate uint)
  )
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) (err ERR_INVOICE_NOT_FOUND)))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (funding-amount (calculate-discount-amount 
        (get invoice-amount invoice) 
        discount-rate 
        (get payment-terms-days invoice)))
    )
    (begin
      (asserts! (is-eq (get status invoice) STATUS_VERIFIED) (err ERR_INVALID_STATUS))
      (asserts! (> funding-amount u0) (err ERR_INVALID_AMOUNT))
      (asserts! (>= (stx-get-balance tx-sender) funding-amount) (err ERR_INSUFFICIENT_FUNDS))
      
      ;; Transfer funding to supplier
      (try! (stx-transfer? funding-amount tx-sender (get supplier invoice)))
      
      ;; Update invoice status
      (map-set invoices
        { invoice-id: invoice-id }
        (merge invoice { 
          status: STATUS_FUNDED,
          discount-rate: discount-rate,
          funding-amount: funding-amount
        })
      )
      
      (var-set total-invoices-funded (+ (var-get total-invoices-funded) u1))
      (var-set total-funding-amount (+ (var-get total-funding-amount) funding-amount))
      
      (ok funding-amount)
    )
  )
)

(define-public (pay-invoice
  (invoice-id uint)
  )
  (let
    (
      (invoice (unwrap! (map-get? invoices { invoice-id: invoice-id }) (err ERR_INVOICE_NOT_FOUND)))
      (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
      (payment-amount (get invoice-amount invoice))
    )
    (begin
      (asserts! (is-eq (get buyer invoice) tx-sender) (err ERR_NOT_AUTHORIZED))
      (asserts! (is-eq (get status invoice) STATUS_FUNDED) (err ERR_INVALID_STATUS))
      (asserts! (>= (stx-get-balance tx-sender) payment-amount) (err ERR_INSUFFICIENT_FUNDS))
      
      ;; Transfer payment to contract (for investor)
      (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
      
      ;; Update invoice status
      (map-set invoices
        { invoice-id: invoice-id }
        (merge invoice { 
          status: STATUS_PAID,
          payment-date: current-time
        })
      )
      
      (ok payment-amount)
    )
  )
)
