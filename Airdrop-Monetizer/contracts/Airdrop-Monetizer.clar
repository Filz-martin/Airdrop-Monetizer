;; Airdrop Monetizer - Sell Call Options on Airdropped Tokens
;; Recipients can lock in guaranteed profits by selling call options

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-balance (err u103))
(define-constant err-expired (err u104))
(define-constant err-not-expired (err u105))
(define-constant err-invalid-params (err u106))
(define-constant err-unauthorized (err u107))

;; Data Variables
(define-data-var option-nonce uint u0)

;; Data Maps
(define-map options
  uint
  {
    seller: principal,
    buyer: (optional principal),
    token-amount: uint,
    strike-price: uint,
    premium: uint,
    expiry-block: uint,
    is-exercised: bool,
    is-active: bool
  }
)

(define-map user-options principal (list 100 uint))
(define-map token-balances principal uint)

;; Read-only functions
(define-read-only (get-option (option-id uint))
  (map-get? options option-id)
)

(define-read-only (get-user-options (user principal))
  (default-to (list) (map-get? user-options user))
)

(define-read-only (get-token-balance (user principal))
  (default-to u0 (map-get? token-balances user))
)

(define-read-only (get-option-nonce)
  (var-get option-nonce)
)

;; Private functions
(define-private (add-to-user-options (user principal) (option-id uint))
  (let ((current-options (default-to (list) (map-get? user-options user))))
    (map-set user-options user (unwrap-panic (as-max-len? (append current-options option-id) u100)))
  )
)

;; Public functions

;; Deposit airdropped tokens into the contract
(define-public (deposit-tokens (amount uint))
  (let ((current-balance (get-token-balance tx-sender)))
    (asserts! (> amount u0) err-invalid-params)
    (map-set token-balances tx-sender (+ current-balance amount))
    (ok true)
  )
)

;; Withdraw tokens (only unlocked tokens)
(define-public (withdraw-tokens (amount uint))
  (let ((current-balance (get-token-balance tx-sender)))
    (asserts! (>= current-balance amount) err-insufficient-balance)
    (map-set token-balances tx-sender (- current-balance amount))
    (ok true)
  )
)

;; Create a call option (seller locks tokens and sets terms)
(define-public (create-call-option (token-amount uint) (strike-price uint) (premium uint) (expiry-blocks uint))
  (let 
    (
      (option-id (var-get option-nonce))
      (seller-balance (get-token-balance tx-sender))
      (expiry-block (+ stacks-block-height expiry-blocks))
    )
    (asserts! (> token-amount u0) err-invalid-params)
    (asserts! (> strike-price u0) err-invalid-params)
    (asserts! (> premium u0) err-invalid-params)
    (asserts! (> expiry-blocks u0) err-invalid-params)
    (asserts! (>= seller-balance token-amount) err-insufficient-balance)
    
    ;; Lock tokens by reducing available balance
    (map-set token-balances tx-sender (- seller-balance token-amount))
    
    ;; Create option
    (map-set options option-id {
      seller: tx-sender,
      buyer: none,
      token-amount: token-amount,
      strike-price: strike-price,
      premium: premium,
      expiry-block: expiry-block,
      is-exercised: false,
      is-active: true
    })
    
    (add-to-user-options tx-sender option-id)
    (var-set option-nonce (+ option-id u1))
    (ok option-id)
  )
)

;; Buy a call option (buyer pays premium)
(define-public (buy-call-option (option-id uint))
  (let ((option-data (unwrap! (map-get? options option-id) err-not-found)))
    (asserts! (get is-active option-data) err-not-found)
    (asserts! (is-none (get buyer option-data)) err-already-exists)
    (asserts! (< stacks-block-height (get expiry-block option-data)) err-expired)
    
    ;; Transfer premium to seller (in real implementation, use STX transfer)
    ;; For simplicity, we'll just track the premium payment
    (try! (stx-transfer? (get premium option-data) tx-sender (get seller option-data)))
    
    ;; Update option with buyer
    (map-set options option-id (merge option-data {buyer: (some tx-sender)}))
    (add-to-user-options tx-sender option-id)
    
    (ok true)
  )
)

;; Exercise call option (buyer exercises to buy tokens at strike price)
(define-public (exercise-call-option (option-id uint))
  (let ((option-data (unwrap! (map-get? options option-id) err-not-found)))
    (asserts! (get is-active option-data) err-not-found)
    (asserts! (is-some (get buyer option-data)) err-unauthorized)
    (asserts! (is-eq tx-sender (unwrap-panic (get buyer option-data))) err-unauthorized)
    (asserts! (< stacks-block-height (get expiry-block option-data)) err-expired)
    (asserts! (not (get is-exercised option-data)) err-already-exists)
    
    ;; Transfer strike price to seller
    (try! (stx-transfer? (get strike-price option-data) tx-sender (get seller option-data)))
    
    ;; Transfer tokens to buyer
    (let ((buyer-balance (get-token-balance tx-sender)))
      (map-set token-balances tx-sender (+ buyer-balance (get token-amount option-data)))
    )
    
    ;; Mark as exercised
    (map-set options option-id (merge option-data {
      is-exercised: true,
      is-active: false
    }))
    
    (ok true)
  )
)

;; Reclaim tokens if option expires unexercised
(define-public (reclaim-expired-option (option-id uint))
  (let ((option-data (unwrap! (map-get? options option-id) err-not-found)))
    (asserts! (is-eq tx-sender (get seller option-data)) err-unauthorized)
    (asserts! (get is-active option-data) err-not-found)
    (asserts! (>= stacks-block-height (get expiry-block option-data)) err-not-expired)
    (asserts! (not (get is-exercised option-data)) err-already-exists)
    
    ;; Return tokens to seller
    (let ((seller-balance (get-token-balance tx-sender)))
      (map-set token-balances tx-sender (+ seller-balance (get token-amount option-data)))
    )
    
    ;; Mark option as inactive
    (map-set options option-id (merge option-data {is-active: false}))
    
    (ok true)
  )
)

;; Cancel option before it's purchased (seller only)
(define-public (cancel-option (option-id uint))
  (let ((option-data (unwrap! (map-get? options option-id) err-not-found)))
    (asserts! (is-eq tx-sender (get seller option-data)) err-unauthorized)
    (asserts! (get is-active option-data) err-not-found)
    (asserts! (is-none (get buyer option-data)) err-already-exists)
    
    ;; Return tokens to seller
    (let ((seller-balance (get-token-balance tx-sender)))
      (map-set token-balances tx-sender (+ seller-balance (get token-amount option-data)))
    )
    
    ;; Mark option as inactive
    (map-set options option-id (merge option-data {is-active: false}))
    
    (ok true)
  )
)