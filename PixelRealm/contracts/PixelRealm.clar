;; PixelRealm - Blockchain-based Gaming Subscription Smart Contract
;; Manages gaming subscriptions with block-height based duration tracking

;; Constants
(define-constant GAME_MASTER tx-sender)
(define-constant ERR_ACCESS_DENIED (err u200))
(define-constant ERR_INVALID_PLAY_DURATION (err u201))
(define-constant ERR_INSUFFICIENT_FUNDS (err u202))
(define-constant ERR_SUBSCRIPTION_ACTIVE (err u203))
(define-constant ERR_NO_SUBSCRIPTION (err u204))
(define-constant ERR_SUBSCRIPTION_EXPIRED (err u205))
(define-constant ERR_INVALID_TIER (err u206))

;; Data Variables
(define-data-var game-master principal tx-sender)
(define-data-var next-player-id uint u1)

;; Data Maps
(define-map gaming-tiers
  { tier-id: uint }
  {
    name: (string-ascii 64),
    cost-per-block: uint,
    minimum-duration: uint,
    maximum-duration: uint,
    active: bool
  }
)

(define-map player-profiles
  { player: principal }
  {
    player-id: uint,
    tier-id: uint,
    start-block: uint,
    end-block: uint,
    auto-renew: bool,
    total-spent: uint
  }
)

(define-map subscription-ledger
  { player-id: uint }
  {
    player: principal,
    tier-id: uint,
    start-block: uint,
    end-block: uint,
    auto-renew: bool,
    total-spent: uint,
    is-active: bool
  }
)

;; Initialize default gaming tiers
(map-set gaming-tiers
  { tier-id: u1 }
  {
    name: "Casual Explorer",
    cost-per-block: u12,
    minimum-duration: u4320,    ;; ~30 days
    maximum-duration: u52560,   ;; ~365 days
    active: true
  }
)

(map-set gaming-tiers
  { tier-id: u2 }
  {
    name: "Elite Commander",
    cost-per-block: u25,
    minimum-duration: u4320,
    maximum-duration: u52560,
    active: true
  }
)

;; Read-only functions

(define-read-only (get-gaming-tier (tier-id uint))
  (map-get? gaming-tiers { tier-id: tier-id })
)

(define-read-only (get-player-profile (player principal))
  (map-get? player-profiles { player: player })
)

(define-read-only (get-subscription-by-id (player-id uint))
  (map-get? subscription-ledger { player-id: player-id })
)

(define-read-only (is-subscription-valid (player principal))
  (match (map-get? player-profiles { player: player })
    profile (>= (get end-block profile) stacks-block-height)
    false
  )
)

(define-read-only (get-play-blocks-remaining (player principal))
  (match (map-get? player-profiles { player: player })
    profile 
      (if (>= (get end-block profile) stacks-block-height)
        (some (- (get end-block profile) stacks-block-height))
        (some u0)
      )
    none
  )
)

(define-read-only (calculate-subscription-cost (tier-id uint) (play-blocks uint))
  (match (map-get? gaming-tiers { tier-id: tier-id })
    tier 
      (if (and (>= play-blocks (get minimum-duration tier))
               (<= play-blocks (get maximum-duration tier))
               (get active tier))
        (ok (* (get cost-per-block tier) play-blocks))
        ERR_INVALID_PLAY_DURATION
      )
    ERR_INVALID_TIER
  )
)

(define-read-only (get-game-master)
  (var-get game-master)
)

;; Public functions

(define-public (join-realm (tier-id uint) (play-blocks uint) (auto-renew bool))
  (let (
    (player tx-sender)
    (current-block stacks-block-height)
    (player-id (var-get next-player-id))
  )
    ;; Check if player already has an active subscription
    (asserts! (not (is-subscription-valid player)) ERR_SUBSCRIPTION_ACTIVE)
    
    ;; Validate tier and calculate cost
    (match (calculate-subscription-cost tier-id play-blocks)
      ok-value (let ((total-cost ok-value))
        ;; Create player profile
        (map-set player-profiles
          { player: player }
          {
            player-id: player-id,
            tier-id: tier-id,
            start-block: current-block,
            end-block: (+ current-block play-blocks),
            auto-renew: auto-renew,
            total-spent: total-cost
          }
        )
        
        ;; Create subscription ledger entry
        (map-set subscription-ledger
          { player-id: player-id }
          {
            player: player,
            tier-id: tier-id,
            start-block: current-block,
            end-block: (+ current-block play-blocks),
            auto-renew: auto-renew,
            total-spent: total-cost,
            is-active: true
          }
        )
        
        ;; Increment player ID counter
        (var-set next-player-id (+ player-id u1))
        
        ;; Transfer subscription fee
        (try! (stx-transfer? total-cost player (var-get game-master)))
        
        (ok player-id)
      )
      err-value (err err-value)
    )
  )
)

(define-public (extend-playtime (additional-blocks uint))
  (let (
    (player tx-sender)
  )
    (match (map-get? player-profiles { player: player })
      profile
      (let (
        (tier-id (get tier-id profile))
        (current-end (get end-block profile))
        (new-end (+ current-end additional-blocks))
      )
        ;; Calculate additional cost
        (match (calculate-subscription-cost tier-id additional-blocks)
          ok-value (let ((additional-cost ok-value))
            ;; Update player profile
            (map-set player-profiles
              { player: player }
              (merge profile {
                end-block: new-end,
                total-spent: (+ (get total-spent profile) additional-cost)
              })
            )
            
            ;; Update subscription ledger
            (map-set subscription-ledger
              { player-id: (get player-id profile) }
              (merge (unwrap-panic (map-get? subscription-ledger { player-id: (get player-id profile) })) {
                end-block: new-end,
                total-spent: (+ (get total-spent profile) additional-cost)
              })
            )
            
            ;; Transfer additional cost
            (try! (stx-transfer? additional-cost player (var-get game-master)))
            
            (ok new-end)
          )
          err-value (err err-value)
        )
      )
      ERR_NO_SUBSCRIPTION
    )
  )
)

(define-public (quit-realm)
  (let (
    (player tx-sender)
  )
    (match (map-get? player-profiles { player: player })
      profile
      (begin
        ;; Mark subscription as inactive
        (map-set subscription-ledger
          { player-id: (get player-id profile) }
          (merge (unwrap-panic (map-get? subscription-ledger { player-id: (get player-id profile) })) {
            is-active: false,
            auto-renew: false
          })
        )
        
        ;; Update player profile
        (map-set player-profiles
          { player: player }
          (merge profile {
            auto-renew: false,
            end-block: stacks-block-height  ;; End immediately
          })
        )
        
        (ok true)
      )
      ERR_NO_SUBSCRIPTION
    )
  )
)

(define-public (toggle-auto-renew)
  (let (
    (player tx-sender)
  )
    (match (map-get? player-profiles { player: player })
      profile
      (let (
        (new-auto-renew (not (get auto-renew profile)))
      )
        ;; Update player profile
        (map-set player-profiles
          { player: player }
          (merge profile { auto-renew: new-auto-renew })
        )
        
        ;; Update subscription ledger
        (map-set subscription-ledger
          { player-id: (get player-id profile) }
          (merge (unwrap-panic (map-get? subscription-ledger { player-id: (get player-id profile) })) {
            auto-renew: new-auto-renew
          })
        )
        
        (ok new-auto-renew)
      )
      ERR_NO_SUBSCRIPTION
    )
  )
)

;; Admin functions

(define-public (create-gaming-tier (name (string-ascii 64)) (cost-per-block uint) (minimum-duration uint) (maximum-duration uint))
  (let (
    (tier-id (+ u2 (len (list (get-gaming-tier u1) (get-gaming-tier u2)))))
  )
    (asserts! (is-eq tx-sender (var-get game-master)) ERR_ACCESS_DENIED)
    
    (map-set gaming-tiers
      { tier-id: tier-id }
      {
        name: name,
        cost-per-block: cost-per-block,
        minimum-duration: minimum-duration,
        maximum-duration: maximum-duration,
        active: true
      }
    )
    
    (ok tier-id)
  )
)

(define-public (update-gaming-tier (tier-id uint) (name (string-ascii 64)) (cost-per-block uint) (minimum-duration uint) (maximum-duration uint) (active bool))
  (begin
    (asserts! (is-eq tx-sender (var-get game-master)) ERR_ACCESS_DENIED)
    (asserts! (is-some (map-get? gaming-tiers { tier-id: tier-id })) ERR_INVALID_TIER)
    
    (map-set gaming-tiers
      { tier-id: tier-id }
      {
        name: name,
        cost-per-block: cost-per-block,
        minimum-duration: minimum-duration,
        maximum-duration: maximum-duration,
        active: active
      }
    )
    
    (ok true)
  )
)

(define-public (transfer-realm-control (new-master principal))
  (begin
    (asserts! (is-eq tx-sender (var-get game-master)) ERR_ACCESS_DENIED)
    (var-set game-master new-master)
    (ok true)
  )
)