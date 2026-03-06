;; Recycling Rewards Token System
;; A blockchain-based incentive platform for rewarding verified waste recycling

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-insufficient-balance (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-contract-paused (err u106))
(define-constant err-invalid-material (err u107))
(define-constant err-center-not-verified (err u108))
(define-constant err-invalid-weight (err u109))
(define-constant err-user-not-registered (err u110))
(define-constant err-center-not-registered (err u111))
(define-constant err-transfer-failed (err u112))
(define-constant err-redemption-failed (err u113))
(define-constant err-minimum-not-met (err u114))

;; Material type constants
(define-constant material-plastic u1)
(define-constant material-paper u2)
(define-constant material-glass u3)
(define-constant material-metal u4)
(define-constant material-ewaste u5)

;; Token decimal places
(define-constant token-decimals u6)
(define-constant one-token u1000000)

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var total-supply uint u0)
(define-data-var total-users uint u0)
(define-data-var total-centers uint u0)
(define-data-var total-recycling-events uint u0)
(define-data-var minimum-recycling-weight uint u100)
(define-data-var redemption-rate uint u1000)

;; Data Maps

;; User information storage
(define-map users
  principal
  {
    registered: bool,
    balance: uint,
    total-recycled-weight: uint,
    recycling-count: uint,
    reputation-score: uint,
    registration-block: uint,
    last-activity-block: uint
  }
)

;; Collection center information
(define-map collection-centers
  principal
  {
    registered: bool,
    verified: bool,
    name: (string-ascii 50),
    location: (string-ascii 100),
    total-collections: uint,
    total-weight-collected: uint,
    reputation-score: uint,
    registration-block: uint
  }
)

;; Material rates (tokens per kg)
(define-map material-rates
  uint
  uint
)

;; Recycling transaction records
(define-map recycling-transactions
  uint
  {
    user: principal,
    collection-center: principal,
    material-type: uint,
    weight: uint,
    tokens-earned: uint,
    block-height: uint,
    timestamp: uint
  }
)

;; User recycling history tracking
(define-map user-recycling-history
  { user: principal, transaction-id: uint }
  {
    material-type: uint,
    weight: uint,
    tokens: uint,
    block: uint
  }
)

;; Token redemption records
(define-map token-redemptions
  uint
  {
    user: principal,
    amount: uint,
    block-height: uint,
    processed: bool
  }
)

;; Material statistics by type
(define-map material-statistics
  uint
  {
    total-weight: uint,
    total-transactions: uint,
    tokens-distributed: uint
  }
)

;; Initialize material rates
(map-set material-rates material-plastic u50)
(map-set material-rates material-paper u30)
(map-set material-rates material-glass u40)
(map-set material-rates material-metal u70)
(map-set material-rates material-ewaste u100)

;; Initialize material statistics
(map-set material-statistics material-plastic { total-weight: u0, total-transactions: u0, tokens-distributed: u0 })
(map-set material-statistics material-paper { total-weight: u0, total-transactions: u0, tokens-distributed: u0 })
(map-set material-statistics material-glass { total-weight: u0, total-transactions: u0, tokens-distributed: u0 })
(map-set material-statistics material-metal { total-weight: u0, total-transactions: u0, tokens-distributed: u0 })
(map-set material-statistics material-ewaste { total-weight: u0, total-transactions: u0, tokens-distributed: u0 })

;; Private Functions

(define-private (is-valid-material (material-type uint))
  (or
    (is-eq material-type material-plastic)
    (or
      (is-eq material-type material-paper)
      (or
        (is-eq material-type material-glass)
        (or
          (is-eq material-type material-metal)
          (is-eq material-type material-ewaste)
        )
      )
    )
  )
)

(define-private (calculate-tokens (material-type uint) (weight uint))
  (let
    (
      (rate (default-to u0 (map-get? material-rates material-type)))
    )
    (* weight rate)
  )
)

(define-private (update-reputation (user principal) (points uint))
  (let
    (
      (user-data (unwrap! (map-get? users user) (ok false)))
      (current-score (get reputation-score user-data))
    )
    (begin
      (map-set users user
        (merge user-data { reputation-score: (+ current-score points) })
      )
      (ok true)
    )
  )
)

(define-private (update-center-reputation (center principal) (points uint))
  (let
    (
      (center-data (unwrap! (map-get? collection-centers center) (ok false)))
      (current-score (get reputation-score center-data))
    )
    (begin
      (map-set collection-centers center
        (merge center-data { reputation-score: (+ current-score points) })
      )
      (ok true)
    )
  )
)

;; Public Functions

;; Register a new user
(define-public (register-user)
  (let
    (
      (caller tx-sender)
      (existing-user (map-get? users caller))
    )
    (asserts! (is-none existing-user) err-already-exists)
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (map-set users caller
      {
        registered: true,
        balance: u0,
        total-recycled-weight: u0,
        recycling-count: u0,
        reputation-score: u0,
        registration-block: stacks-block-height,
        last-activity-block: stacks-block-height
      }
    )
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

;; Register a collection center
(define-public (register-collection-center (name (string-ascii 50)) (location (string-ascii 100)))
  (let
    (
      (caller tx-sender)
      (existing-center (map-get? collection-centers caller))
    )
    (asserts! (is-none existing-center) err-already-exists)
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (map-set collection-centers caller
      {
        registered: true,
        verified: false,
        name: name,
        location: location,
        total-collections: u0,
        total-weight-collected: u0,
        reputation-score: u0,
        registration-block: stacks-block-height
      }
    )
    (var-set total-centers (+ (var-get total-centers) u1))
    (ok true)
  )
)

;; Verify a collection center (admin only)
(define-public (verify-collection-center (center principal))
  (let
    (
      (center-data (unwrap! (map-get? collection-centers center) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get registered center-data) err-center-not-registered)
    (map-set collection-centers center
      (merge center-data { verified: true })
    )
    (ok true)
  )
)

;; Record a recycling transaction
(define-public (record-recycling (user principal) (material-type uint) (weight uint))
  (let
    (
      (caller tx-sender)
      (center-data (unwrap! (map-get? collection-centers caller) err-center-not-registered))
      (user-data (unwrap! (map-get? users user) err-user-not-registered))
      (tokens-to-award (calculate-tokens material-type weight))
      (transaction-id (var-get total-recycling-events))
      (material-stats (default-to 
        { total-weight: u0, total-transactions: u0, tokens-distributed: u0 } 
        (map-get? material-statistics material-type)
      ))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get verified center-data) err-center-not-verified)
    (asserts! (is-valid-material material-type) err-invalid-material)
    (asserts! (> weight u0) err-invalid-weight)
    (asserts! (>= weight (var-get minimum-recycling-weight)) err-minimum-not-met)
    
    ;; Update user data
    (map-set users user
      (merge user-data {
        balance: (+ (get balance user-data) tokens-to-award),
        total-recycled-weight: (+ (get total-recycled-weight user-data) weight),
        recycling-count: (+ (get recycling-count user-data) u1),
        last-activity-block: stacks-block-height
      })
    )
    
    ;; Update collection center data
    (map-set collection-centers caller
      (merge center-data {
        total-collections: (+ (get total-collections center-data) u1),
        total-weight-collected: (+ (get total-weight-collected center-data) weight)
      })
    )
    
    ;; Record transaction
    (map-set recycling-transactions transaction-id
      {
        user: user,
        collection-center: caller,
        material-type: material-type,
        weight: weight,
        tokens-earned: tokens-to-award,
        block-height: stacks-block-height,
        timestamp: burn-block-height
      }
    )
    
    ;; Update user history
    (map-set user-recycling-history
      { user: user, transaction-id: transaction-id }
      {
        material-type: material-type,
        weight: weight,
        tokens: tokens-to-award,
        block: stacks-block-height
      }
    )
    
    ;; Update material statistics
    (map-set material-statistics material-type
      {
        total-weight: (+ (get total-weight material-stats) weight),
        total-transactions: (+ (get total-transactions material-stats) u1),
        tokens-distributed: (+ (get tokens-distributed material-stats) tokens-to-award)
      }
    )
    
    ;; Update global counters
    (var-set total-supply (+ (var-get total-supply) tokens-to-award))
    (var-set total-recycling-events (+ transaction-id u1))
    
    ;; Update reputations
    (unwrap! (update-reputation user u10) err-unauthorized)
    (unwrap! (update-center-reputation caller u5) err-unauthorized)
    
    (ok tokens-to-award)
  )
)

;; Transfer tokens between users
(define-public (transfer-tokens (recipient principal) (amount uint))
  (let
    (
      (sender tx-sender)
      (sender-data (unwrap! (map-get? users sender) err-user-not-registered))
      (recipient-data (unwrap! (map-get? users recipient) err-user-not-registered))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get balance sender-data) amount) err-insufficient-balance)
    
    ;; Update sender balance
    (map-set users sender
      (merge sender-data {
        balance: (- (get balance sender-data) amount),
        last-activity-block: stacks-block-height
      })
    )
    
    ;; Update recipient balance
    (map-set users recipient
      (merge recipient-data {
        balance: (+ (get balance recipient-data) amount),
        last-activity-block: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Redeem tokens
(define-public (redeem-tokens (amount uint))
  (let
    (
      (caller tx-sender)
      (user-data (unwrap! (map-get? users caller) err-user-not-registered))
      (redemption-id (var-get total-recycling-events))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get balance user-data) amount) err-insufficient-balance)
    (asserts! (>= amount (var-get redemption-rate)) err-minimum-not-met)
    
    ;; Deduct tokens from user
    (map-set users caller
      (merge user-data {
        balance: (- (get balance user-data) amount),
        last-activity-block: stacks-block-height
      })
    )
    
    ;; Record redemption
    (map-set token-redemptions redemption-id
      {
        user: caller,
        amount: amount,
        block-height: stacks-block-height,
        processed: false
      }
    )
    
    ;; Update total supply
    (var-set total-supply (- (var-get total-supply) amount))
    
    (ok redemption-id)
  )
)

;; Set material rate (admin only)
(define-public (set-material-rate (material-type uint) (rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-material material-type) err-invalid-material)
    (asserts! (> rate u0) err-invalid-amount)
    (map-set material-rates material-type rate)
    (ok true)
  )
)

;; Update minimum recycling weight (admin only)
(define-public (set-minimum-weight (weight uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> weight u0) err-invalid-weight)
    (var-set minimum-recycling-weight weight)
    (ok true)
  )
)

;; Update redemption rate (admin only)
(define-public (set-redemption-rate (rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> rate u0) err-invalid-amount)
    (var-set redemption-rate rate)
    (ok true)
  )
)

;; Pause contract (admin only)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Unpause contract (admin only)
(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Remove collection center (admin only)
(define-public (remove-collection-center (center principal))
  (let
    (
      (center-data (unwrap! (map-get? collection-centers center) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set collection-centers center
      (merge center-data { verified: false, registered: false })
    )
    (ok true)
  )
)

;; Read-Only Functions

;; Get user information
(define-read-only (get-user-info (user principal))
  (ok (map-get? users user))
)

;; Get user balance
(define-read-only (get-user-balance (user principal))
  (ok (get balance (default-to 
    { registered: false, balance: u0, total-recycled-weight: u0, recycling-count: u0, 
      reputation-score: u0, registration-block: u0, last-activity-block: u0 } 
    (map-get? users user)
  )))
)

;; Get collection center info
(define-read-only (get-collection-center-info (center principal))
  (ok (map-get? collection-centers center))
)

;; Get material rate
(define-read-only (get-material-rate (material-type uint))
  (ok (map-get? material-rates material-type))
)

;; Get recycling transaction
(define-read-only (get-recycling-transaction (transaction-id uint))
  (ok (map-get? recycling-transactions transaction-id))
)

;; Get user recycling history entry
(define-read-only (get-user-history (user principal) (transaction-id uint))
  (ok (map-get? user-recycling-history { user: user, transaction-id: transaction-id }))
)

;; Get material statistics
(define-read-only (get-material-statistics (material-type uint))
  (ok (map-get? material-statistics material-type))
)

;; Get token redemption
(define-read-only (get-redemption (redemption-id uint))
  (ok (map-get? token-redemptions redemption-id))
)

;; Calculate potential reward
(define-read-only (calculate-reward (material-type uint) (weight uint))
  (ok (calculate-tokens material-type weight))
)

;; Get total supply
(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

;; Get total users
(define-read-only (get-total-users)
  (ok (var-get total-users))
)

;; Get total collection centers
(define-read-only (get-total-centers)
  (ok (var-get total-centers))
)

;; Get total recycling events
(define-read-only (get-total-recycling-events)
  (ok (var-get total-recycling-events))
)

;; Get contract paused status
(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Get minimum recycling weight
(define-read-only (get-minimum-weight)
  (ok (var-get minimum-recycling-weight))
)

;; Get redemption rate
(define-read-only (get-redemption-rate)
  (ok (var-get redemption-rate))
)

;; Check if user is registered
(define-read-only (is-user-registered (user principal))
  (ok (get registered (default-to 
    { registered: false, balance: u0, total-recycled-weight: u0, recycling-count: u0, 
      reputation-score: u0, registration-block: u0, last-activity-block: u0 } 
    (map-get? users user)
  )))
)

;; Check if collection center is verified
(define-read-only (is-center-verified (center principal))
  (ok (get verified (default-to 
    { registered: false, verified: false, name: "", location: "", 
      total-collections: u0, total-weight-collected: u0, reputation-score: u0, registration-block: u0 } 
    (map-get? collection-centers center)
  )))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)

;; title: recycling-rewards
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

