(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_FUNDS (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_LOAN_NOT_FOUND (err u103))
(define-constant ERR_ALREADY_EXISTS (err u104))
(define-constant ERR_LOAN_OVERDUE (err u105))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u106))

(define-constant ERR_RATE_CALCULATION_FAILED (err u107))

(define-constant BASE_RATE u300)
(define-constant RATE_TIER_1_THRESHOLD u30)
(define-constant RATE_TIER_2_THRESHOLD u60)
(define-constant RATE_TIER_3_THRESHOLD u80)
(define-constant RATE_TIER_1_MULTIPLIER u100)
(define-constant RATE_TIER_2_MULTIPLIER u150)
(define-constant RATE_TIER_3_MULTIPLIER u200)
(define-constant RATE_TIER_4_MULTIPLIER u300)

(define-constant EARLY_REPAY_TIER_1_THRESHOLD u10)
(define-constant EARLY_REPAY_TIER_2_THRESHOLD u25)
(define-constant EARLY_REPAY_TIER_3_THRESHOLD u50)
(define-constant EARLY_REPAY_TIER_4_THRESHOLD u75)
(define-constant EARLY_REPAY_TIER_1_DISCOUNT u40)
(define-constant EARLY_REPAY_TIER_2_DISCOUNT u25)
(define-constant EARLY_REPAY_TIER_3_DISCOUNT u15)
(define-constant EARLY_REPAY_TIER_4_DISCOUNT u10)

(define-data-var loan-id-nonce uint u0)
(define-data-var inventory-id-nonce uint u0)
(define-data-var total-pool-value uint u0)
(define-data-var total-loans-outstanding uint u0)

(define-map shops principal {
    name: (string-ascii 50),
    verified: bool,
    total-inventory-value: uint
})

(define-map inventory-items uint {
    shop: principal,
    name: (string-ascii 100),
    value: uint,
    deposited-at: uint,
    status: (string-ascii 10)
})

(define-map loans uint {
    borrower: principal,
    amount: uint,
    collateral-value: uint,
    interest-rate: uint,
    term-blocks: uint,
    issued-at: uint,
    repaid: uint,
    status: (string-ascii 10)
})

(define-public (register-shop (name (string-ascii 50)))
    (let ((shop tx-sender))
        (asserts! (is-none (map-get? shops shop)) ERR_ALREADY_EXISTS)
        (ok (map-set shops shop {
            name: name,
            verified: false,
            total-inventory-value: u0
        }))
    )
)

(define-public (verify-shop (shop principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (match (map-get? shops shop)
            shop-data (ok (map-set shops shop (merge shop-data {verified: true})))
            ERR_LOAN_NOT_FOUND
        )
    )
)

(define-public (deposit-inventory (name (string-ascii 100)) (value uint))
    (let (
        (shop tx-sender)
        (inventory-id (+ (var-get inventory-id-nonce) u1))
    )
        (asserts! (> value u0) ERR_INVALID_AMOUNT)
        (match (map-get? shops shop)
            shop-data (begin
                (asserts! (get verified shop-data) ERR_UNAUTHORIZED)
                (map-set inventory-items inventory-id {
                    shop: shop,
                    name: name,
                    value: value,
                    deposited-at: stacks-block-height,
                    status: "active"
                })
                (map-set shops shop (merge shop-data {
                    total-inventory-value: (+ (get total-inventory-value shop-data) value)
                }))
                (var-set inventory-id-nonce inventory-id)
                (var-set total-pool-value (+ (var-get total-pool-value) value))
                (ok inventory-id)
            )
            ERR_UNAUTHORIZED
        )
    )
)

(define-public (request-loan (amount uint) (term-blocks uint))
    (let (
        (borrower tx-sender)
        (loan-id (+ (var-get loan-id-nonce) u1))
        (required-collateral (* amount u150))
        (available-collateral (get-available-collateral))
        (interest-rate u500)
    )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= available-collateral required-collateral) ERR_INSUFFICIENT_COLLATERAL)
        (asserts! (<= (+ (var-get total-loans-outstanding) amount) (/ (var-get total-pool-value) u2)) ERR_INSUFFICIENT_FUNDS)
        (map-set loans loan-id {
            borrower: borrower,
            amount: amount,
            collateral-value: required-collateral,
            interest-rate: interest-rate,
            term-blocks: term-blocks,
            issued-at: stacks-block-height,
            repaid: u0,
            status: "active"
        })
        (var-set loan-id-nonce loan-id)
        (var-set total-loans-outstanding (+ (var-get total-loans-outstanding) amount))
        (ok loan-id)
    )
)

(define-public (repay-loan (loan-id uint) (amount uint))
    (let ((borrower tx-sender))
        (match (map-get? loans loan-id)
            loan-data (begin
                (asserts! (is-eq (get borrower loan-data) borrower) ERR_UNAUTHORIZED)
                (asserts! (is-eq (get status loan-data) "active") ERR_LOAN_NOT_FOUND)
                (let (
                    (total-owed (calculate-total-owed loan-data))
                    (new-repaid (+ (get repaid loan-data) amount))
                    (new-status (if (>= new-repaid total-owed) "repaid" "active"))
                )
                    (map-set loans loan-id (merge loan-data {
                        repaid: new-repaid,
                        status: new-status
                    }))
                    (if (is-eq new-status "repaid")
                        (var-set total-loans-outstanding (- (var-get total-loans-outstanding) (get amount loan-data)))
                        true
                    )
                    (ok new-repaid)
                )
            )
            ERR_LOAN_NOT_FOUND
        )
    )
)

(define-public (liquidate-overdue-loan (loan-id uint))
    (match (map-get? loans loan-id)
        loan-data (begin
            (asserts! (is-loan-overdue loan-data) ERR_LOAN_NOT_FOUND)
            (map-set loans loan-id (merge loan-data {status: "liquidated"}))
            (var-set total-loans-outstanding (- (var-get total-loans-outstanding) (get amount loan-data)))
            (ok true)
        )
        ERR_LOAN_NOT_FOUND
    )
)

(define-public (withdraw-inventory (inventory-id uint))
    (let ((shop tx-sender))
        (match (map-get? inventory-items inventory-id)
            item-data (begin
                (asserts! (is-eq (get shop item-data) shop) ERR_UNAUTHORIZED)
                (asserts! (is-eq (get status item-data) "active") ERR_LOAN_NOT_FOUND)
                (asserts! (>= (get-available-collateral) (get value item-data)) ERR_INSUFFICIENT_COLLATERAL)
                (map-set inventory-items inventory-id (merge item-data {status: "withdrawn"}))
                (match (map-get? shops shop)
                    shop-data (map-set shops shop (merge shop-data {
                        total-inventory-value: (- (get total-inventory-value shop-data) (get value item-data))
                    }))
                    false
                )
                (var-set total-pool-value (- (var-get total-pool-value) (get value item-data)))
                (ok true)
            )
            ERR_LOAN_NOT_FOUND
        )
    )
)

(define-private (calculate-total-owed (loan-data {borrower: principal, amount: uint, collateral-value: uint, interest-rate: uint, term-blocks: uint, issued-at: uint, repaid: uint, status: (string-ascii 10)}))
    (let (
        (principal-amount (get amount loan-data))
        (interest (/ (* principal-amount (get interest-rate loan-data)) u10000))
    )
        (+ principal-amount interest)
    )
)

(define-private (is-loan-overdue (loan-data {borrower: principal, amount: uint, collateral-value: uint, interest-rate: uint, term-blocks: uint, issued-at: uint, repaid: uint, status: (string-ascii 10)}))
    (and 
        (is-eq (get status loan-data) "active")
        (> stacks-block-height (+ (get issued-at loan-data) (get term-blocks loan-data)))
        (< (get repaid loan-data) (calculate-total-owed loan-data))
    )
)

(define-read-only (get-available-collateral)
    (- (var-get total-pool-value) (* (var-get total-loans-outstanding) u150))
)

(define-read-only (get-shop-info (shop principal))
    (map-get? shops shop)
)

(define-read-only (get-inventory-item (inventory-id uint))
    (map-get? inventory-items inventory-id)
)

(define-read-only (get-loan-info (loan-id uint))
    (map-get? loans loan-id)
)

(define-read-only (get-pool-stats)
    {
        total-pool-value: (var-get total-pool-value),
        total-loans-outstanding: (var-get total-loans-outstanding),
        available-collateral: (get-available-collateral),
        utilization-ratio: (if (> (var-get total-pool-value) u0) (/ (* (var-get total-loans-outstanding) u100) (var-get total-pool-value)) u0)
    }
)


(define-private (calculate-dynamic-interest-rate)
    (let (
        (pool-value (var-get total-pool-value))
        (outstanding-loans (var-get total-loans-outstanding))
        (utilization-ratio (if (> pool-value u0) 
            (/ (* outstanding-loans u100) pool-value) 
            u0
        ))
        (rate-multiplier (if (<= utilization-ratio RATE_TIER_1_THRESHOLD)
            RATE_TIER_1_MULTIPLIER
            (if (<= utilization-ratio RATE_TIER_2_THRESHOLD)
                RATE_TIER_2_MULTIPLIER
                (if (<= utilization-ratio RATE_TIER_3_THRESHOLD)
                    RATE_TIER_3_MULTIPLIER
                    RATE_TIER_4_MULTIPLIER
                )
            )
        ))
    )
        (/ (* BASE_RATE rate-multiplier) u100)
    )
)

(define-public (request-loan-dynamic (amount uint) (term-blocks uint))
    (let (
        (borrower tx-sender)
        (loan-id (+ (var-get loan-id-nonce) u1))
        (required-collateral (* amount u150))
        (available-collateral (get-available-collateral))
        (dynamic-rate (calculate-dynamic-interest-rate))
    )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= available-collateral required-collateral) ERR_INSUFFICIENT_COLLATERAL)
        (asserts! (<= (+ (var-get total-loans-outstanding) amount) (/ (var-get total-pool-value) u2)) ERR_INSUFFICIENT_FUNDS)
        (map-set loans loan-id {
            borrower: borrower,
            amount: amount,
            collateral-value: required-collateral,
            interest-rate: dynamic-rate,
            term-blocks: term-blocks,
            issued-at: stacks-block-height,
            repaid: u0,
            status: "active"
        })
        (var-set loan-id-nonce loan-id)
        (var-set total-loans-outstanding (+ (var-get total-loans-outstanding) amount))
        (ok {loan-id: loan-id, applied-rate: dynamic-rate})
    )
)

(define-read-only (preview-loan-rate (amount uint))
    (let (
        (current-pool-value (var-get total-pool-value))
        (current-outstanding (var-get total-loans-outstanding))
        (projected-outstanding (+ current-outstanding amount))
        (projected-utilization (if (> current-pool-value u0)
            (/ (* projected-outstanding u100) current-pool-value)
            u0
        ))
        (rate-multiplier (if (<= projected-utilization RATE_TIER_1_THRESHOLD)
            RATE_TIER_1_MULTIPLIER
            (if (<= projected-utilization RATE_TIER_2_THRESHOLD)
                RATE_TIER_2_MULTIPLIER
                (if (<= projected-utilization RATE_TIER_3_THRESHOLD)
                    RATE_TIER_3_MULTIPLIER
                    RATE_TIER_4_MULTIPLIER
                )
            )
        ))
    )
        (ok {
            projected-rate: (/ (* BASE_RATE rate-multiplier) u100),
            projected-utilization: projected-utilization,
            current-utilization: (if (> current-pool-value u0) (/ (* current-outstanding u100) current-pool-value) u0)
        })
    )
)


(define-read-only (calculate-early-repayment-discount (loan-id uint))
    (match (map-get? loans loan-id)
        loan-data
            (let (
                (blocks-elapsed (- stacks-block-height (get issued-at loan-data)))
                (total-term (get term-blocks loan-data))
                (percentage-elapsed (if (> total-term u0) (/ (* blocks-elapsed u100) total-term) u100))
            )
                (if (<= percentage-elapsed EARLY_REPAY_TIER_1_THRESHOLD)
                    (ok EARLY_REPAY_TIER_1_DISCOUNT)
                    (if (<= percentage-elapsed EARLY_REPAY_TIER_2_THRESHOLD)
                        (ok EARLY_REPAY_TIER_2_DISCOUNT)
                        (if (<= percentage-elapsed EARLY_REPAY_TIER_3_THRESHOLD)
                            (ok EARLY_REPAY_TIER_3_DISCOUNT)
                            (if (<= percentage-elapsed EARLY_REPAY_TIER_4_THRESHOLD)
                                (ok EARLY_REPAY_TIER_4_DISCOUNT)
                                (ok u0)
                            )
                        )
                    )
                )
            )
        ERR_LOAN_NOT_FOUND
    )
)

(define-public (repay-loan-with-discount (loan-id uint) (amount uint))
    (let ((borrower tx-sender))
        (match (map-get? loans loan-id)
            loan-data (begin
                (asserts! (is-eq (get borrower loan-data) borrower) ERR_UNAUTHORIZED)
                (asserts! (is-eq (get status loan-data) "active") ERR_LOAN_NOT_FOUND)
                (let (
                    (principal-amount (get amount loan-data))
                    (base-interest (/ (* principal-amount (get interest-rate loan-data)) u10000))
                    (discount-percent (unwrap! (calculate-early-repayment-discount loan-id) ERR_RATE_CALCULATION_FAILED))
                    (discount-amount (/ (* base-interest discount-percent) u100))
                    (discounted-interest (- base-interest discount-amount))
                    (total-owed (+ principal-amount discounted-interest))
                    (new-repaid (+ (get repaid loan-data) amount))
                    (new-status (if (>= new-repaid total-owed) "repaid" "active"))
                )
                    (map-set loans loan-id (merge loan-data {
                        repaid: new-repaid,
                        status: new-status
                    }))
                    (if (is-eq new-status "repaid")
                        (var-set total-loans-outstanding (- (var-get total-loans-outstanding) principal-amount))
                        true
                    )
                    (ok {repaid-amount: new-repaid, discount-applied: discount-amount, savings-percent: discount-percent})
                )
            )
            ERR_LOAN_NOT_FOUND
        )
    )
)

(define-read-only (preview-early-repayment-savings (loan-id uint))
    (match (map-get? loans loan-id)
        loan-data
            (let (
                (principal-amount (get amount loan-data))
                (base-interest (/ (* principal-amount (get interest-rate loan-data)) u10000))
                (discount-percent (unwrap! (calculate-early-repayment-discount loan-id) ERR_RATE_CALCULATION_FAILED))
                (discount-amount (/ (* base-interest discount-percent) u100))
                (final-interest (- base-interest discount-amount))
            )
                (ok {
                    base-interest: base-interest,
                    discount-percent: discount-percent,
                    discount-amount: discount-amount,
                    final-interest: final-interest,
                    total-owed: (+ principal-amount final-interest)
                })
            )
        ERR_LOAN_NOT_FOUND
    )
)