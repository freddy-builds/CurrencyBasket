
;; title: CurrencyBasket
;; version: 1.0.0
;; summary: Synthetic Assets for Traditional Currency Exposure
;; description: A smart contract that enables users to create and manage synthetic exposure 
;;              to multiple global currencies through diversified currency baskets.

;; traits
(define-trait currency-oracle-trait
  (
    (get-price ((buff 3) uint) (response uint uint))
  )
)

;; token definitions
(define-fungible-token currency-basket-token)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_CURRENCY_NOT_FOUND (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_BASKET_NOT_FOUND (err u104))
(define-constant ERR_ORACLE_ERROR (err u105))
(define-constant ERR_INVALID_WEIGHT (err u106))

(define-constant PRECISION u1000000) ;; 6 decimal places for calculations

;; data vars
(define-data-var next-basket-id uint u0)
(define-data-var protocol-fee-rate uint u100) ;; 0.1% = 100 basis points

;; data maps
;; Currency data: symbol -> price data
(define-map currencies 
  (buff 3) 
  {
    price: uint,
    last-updated: uint,
    is-active: bool
  }
)

;; Currency baskets: basket-id -> basket data
(define-map currency-baskets
  uint
  {
    name: (string-ascii 50),
    creator: principal,
    total-supply: uint,
    creation-block: uint,
    is-active: bool
  }
)

;; Basket composition: (basket-id, currency) -> weight
(define-map basket-composition
  {basket-id: uint, currency: (buff 3)}
  {weight: uint} ;; Weight in basis points (10000 = 100%)
)

;; User positions: (user, basket-id) -> amount
(define-map user-positions
  {user: principal, basket-id: uint}
  {amount: uint}
)

;; Oracle addresses for price feeds
(define-map currency-oracles
  (buff 3)
  principal
)

;; public functions

;; Initialize supported currencies with their initial prices
(define-public (add-currency (symbol (buff 3)) (initial-price uint) (oracle principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> initial-price u0) ERR_INVALID_AMOUNT)
    (map-set currencies symbol {
      price: initial-price,
      last-updated: block-height,
      is-active: true
    })
    (map-set currency-oracles symbol oracle)
    (ok true)
  )
)

;; Create a new currency basket with specified composition
(define-public (create-basket 
  (name (string-ascii 50)) 
  (currency-list (list 10 (buff 3))) 
  (weights (list 10 uint))
)
  (let 
    (
      (basket-id (var-get next-basket-id))
      (total-weight (fold + weights u0))
    )
    (asserts! (is-eq (len currency-list) (len weights)) ERR_INVALID_WEIGHT)
    (asserts! (is-eq total-weight u10000) ERR_INVALID_WEIGHT) ;; Must sum to 100%
    (asserts! (> (len currency-list) u0) ERR_INVALID_AMOUNT)
    
    ;; Verify all currencies exist and are active
    (asserts! (verify-currencies-exist currency-list) ERR_CURRENCY_NOT_FOUND)
    
    ;; Create basket
    (map-set currency-baskets basket-id {
      name: name,
      creator: tx-sender,
      total-supply: u0,
      creation-block: block-height,
      is-active: true
    })
    
    ;; Set basket composition
    (set-basket-composition basket-id currency-list weights)
    
    ;; Increment basket counter
    (var-set next-basket-id (+ basket-id u1))
    
    (ok basket-id)
  )
)

;; Mint synthetic currency basket tokens
(define-public (mint-basket-tokens (basket-id uint) (amount uint))
  (let 
    (
      (basket-data (unwrap! (map-get? currency-baskets basket-id) ERR_BASKET_NOT_FOUND))
      (basket-value (unwrap! (calculate-basket-value basket-id) ERR_ORACLE_ERROR))
      (required-stx (* amount basket-value))
      (fee (/ (* required-stx (var-get protocol-fee-rate)) u10000))
      (net-stx (+ required-stx fee))
    )
    (asserts! (get is-active basket-data) ERR_BASKET_NOT_FOUND)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Transfer STX from user (collateral + fee)
    (try! (stx-transfer? net-stx tx-sender (as-contract tx-sender)))
    
    ;; Mint basket tokens to user
    (try! (ft-mint? currency-basket-token amount tx-sender))
    
    ;; Update user position
    (map-set user-positions 
      {user: tx-sender, basket-id: basket-id}
      {amount: (+ amount (get-user-position tx-sender basket-id))}
    )
    
    ;; Update basket total supply
    (map-set currency-baskets basket-id 
      (merge basket-data {total-supply: (+ (get total-supply basket-data) amount)})
    )
    
    (ok amount)
  )
)

;; Redeem synthetic currency basket tokens for STX
(define-public (redeem-basket-tokens (basket-id uint) (amount uint))
  (let 
    (
      (basket-data (unwrap! (map-get? currency-baskets basket-id) ERR_BASKET_NOT_FOUND))
      (user-position (get-user-position tx-sender basket-id))
      (basket-value (unwrap! (calculate-basket-value basket-id) ERR_ORACLE_ERROR))
      (redemption-value (* amount basket-value))
      (fee (/ (* redemption-value (var-get protocol-fee-rate)) u10000))
      (net-redemption (- redemption-value fee))
    )
    (asserts! (get is-active basket-data) ERR_BASKET_NOT_FOUND)
    (asserts! (>= user-position amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Burn basket tokens from user
    (try! (ft-burn? currency-basket-token amount tx-sender))
    
    ;; Transfer STX to user (minus fee)
    (try! (as-contract (stx-transfer? net-redemption tx-sender tx-sender)))
    
    ;; Update user position
    (map-set user-positions 
      {user: tx-sender, basket-id: basket-id}
      {amount: (- user-position amount)}
    )
    
    ;; Update basket total supply
    (map-set currency-baskets basket-id 
      (merge basket-data {total-supply: (- (get total-supply basket-data) amount)})
    )
    
    (ok net-redemption)
  )
)

;; Update currency price (called by oracle or owner)
(define-public (update-currency-price (symbol (buff 3)) (new-price uint))
  (let ((currency-data (unwrap! (map-get? currencies symbol) ERR_CURRENCY_NOT_FOUND)))
    (asserts! 
      (or 
        (is-eq tx-sender CONTRACT_OWNER)
        (is-eq tx-sender (unwrap! (map-get? currency-oracles symbol) ERR_ORACLE_ERROR))
      ) 
      ERR_UNAUTHORIZED
    )
    (asserts! (> new-price u0) ERR_INVALID_AMOUNT)
    (asserts! (get is-active currency-data) ERR_CURRENCY_NOT_FOUND)
    
    (map-set currencies symbol 
      (merge currency-data {
        price: new-price,
        last-updated: block-height
      })
    )
    (ok true)
  )
)

;; read only functions

;; Get currency price and data
(define-read-only (get-currency-data (symbol (buff 3)))
  (map-get? currencies symbol)
)

;; Get basket information
(define-read-only (get-basket-info (basket-id uint))
  (map-get? currency-baskets basket-id)
)

;; Get basket composition
(define-read-only (get-basket-composition (basket-id uint) (currency (buff 3)))
  (map-get? basket-composition {basket-id: basket-id, currency: currency})
)

;; Get user position in a basket
(define-read-only (get-user-position (user principal) (basket-id uint))
  (default-to u0 
    (get amount 
      (map-get? user-positions {user: user, basket-id: basket-id})
    )
  )
)

;; Calculate the value of a basket in STX
(define-read-only (calculate-basket-value (basket-id uint))
  (let ((basket-data (map-get? currency-baskets basket-id)))
    (match basket-data
      basket (some (calculate-weighted-value basket-id))
      none
    )
  )
)

;; Get protocol fee rate
(define-read-only (get-protocol-fee-rate)
  (var-get protocol-fee-rate)
)

;; Get total number of baskets created
(define-read-only (get-total-baskets)
  (var-get next-basket-id)
)

;; private functions

;; Verify that all currencies in the list exist and are active
(define-private (verify-currencies-exist (currency-list (list 10 (buff 3))))
  (is-eq (len currency-list) 
    (len (filter verify-single-currency currency-list))
  )
)

;; Helper function to verify a single currency exists and is active
(define-private (verify-single-currency (currency (buff 3)))
  (match (map-get? currencies currency)
    currency-data (get is-active currency-data)
    false
  )
)

;; Set basket composition for multiple currencies
(define-private (set-basket-composition 
  (basket-id uint) 
  (currency-list (list 10 (buff 3))) 
  (weights (list 10 uint))
)
  (map set-single-composition 
    (map make-composition-entry 
      (map make-pair currency-list weights)
      (list basket-id basket-id basket-id basket-id basket-id basket-id basket-id basket-id basket-id basket-id)
    )
  )
)

;; Helper to create composition entry
(define-private (make-composition-entry (currency-weight {currency: (buff 3), weight: uint}) (basket-id uint))
  {
    key: {basket-id: basket-id, currency: (get currency currency-weight)},
    value: {weight: (get weight currency-weight)}
  }
)

;; Helper to set single composition
(define-private (set-single-composition (entry {key: {basket-id: uint, currency: (buff 3)}, value: {weight: uint}}))
  (map-set basket-composition (get key entry) (get value entry))
)

;; Helper to create currency-weight pairs
(define-private (make-pair (currency (buff 3)) (weight uint))
  {currency: currency, weight: weight}
)

;; Calculate weighted value for a basket (simplified - would need full implementation)
(define-private (calculate-weighted-value (basket-id uint))
  ;; This is a simplified version - in practice, you'd iterate through all currencies
  ;; in the basket and calculate the weighted average price
  PRECISION ;; Placeholder - return base precision for now
)
