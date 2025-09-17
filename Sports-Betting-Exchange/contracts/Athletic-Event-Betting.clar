;; Sports Betting Exchange: Decentralized Multi-Outcome Wagering System Contract
;; A comprehensive blockchain-based platform for creating and managing sports betting markets
;; with multiple payout strategies, automated settlement, and decentralized governance features

(define-constant contract-administrator tx-sender)
(define-constant minimum-wager-amount u1)
(define-constant maximum-market-outcomes u10)
(define-constant maximum-winners-per-event u5)

;; Authorization and access control error codes
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-BALANCE (err u104))
(define-constant ERR-PAYOUT-TRANSACTION-FAILED (err u118))

;; Market state and lifecycle error codes
(define-constant ERR-DUPLICATE-MARKET-EXISTS (err u101))
(define-constant ERR-BETTING-MARKET-NOT-FOUND (err u102))
(define-constant ERR-BETTING-MARKET-INACTIVE (err u103))
(define-constant ERR-MARKET-OUTCOME-ALREADY-DETERMINED (err u105))
(define-constant ERR-ACTIVE-MARKET-CANNOT-CLOSE (err u106))
(define-constant ERR-EXPIRED-MARKET-CANNOT-CANCEL (err u107))
(define-constant ERR-BETTING-DEADLINE-EXCEEDED (err u113))
(define-constant ERR-REFUND-PREVIOUSLY-PROCESSED (err u119))

;; Input validation and data integrity error codes
(define-constant ERR-INVALID-OUTCOME-COUNT (err u108))
(define-constant ERR-INVALID-BETTING-DEADLINE (err u109))
(define-constant ERR-UNSUPPORTED-PAYOUT-METHOD (err u110))
(define-constant ERR-ODDS-DATA-MISSING (err u111))
(define-constant ERR-OUTCOME-SELECTION-INVALID (err u112))
(define-constant ERR-WINNERS-NOT-DECLARED (err u114))
(define-constant ERR-EXCESSIVE-WINNERS-DECLARED (err u115))
(define-constant ERR-WINNER-DECLARATION-INVALID (err u116))
(define-constant ERR-SELECTED-OUTCOME-NOT-WINNER (err u117))
(define-constant ERR-EVENT-DESCRIPTION-EMPTY (err u120))
(define-constant ERR-WAGER-AMOUNT-INVALID (err u121))

(define-data-var sequential-market-identifier uint u1)
(define-data-var available-payout-methods (list 10 (string-ascii 20)) 
  (list "winner-takes-all" "stake-proportional" "fixed-odds-betting"))

;; Core betting market registry containing all market configurations and states
(define-map sports-betting-markets
  { market-identifier: uint }
  {
    market-creator-principal: principal,
    sporting-event-description: (string-ascii 256),
    available-betting-outcomes: (list 10 (string-ascii 64)),
    accumulated-prize-pool: uint,
    market-currently-active: bool,
    declared-winning-outcomes: (list 5 uint),
    wager-acceptance-deadline: uint,
    selected-payout-method: (string-ascii 20),
    outcome-payout-multipliers: (optional (list 10 uint))
  }
)

;; Individual bettor stake tracking and outcome selections
(define-map participant-betting-positions
  { market-identifier: uint, participant-principal: principal }
  { selected-outcome-position: uint, committed-stake-amount: uint }
)

;; Query market information by unique identifier
(define-read-only (get-betting-market-information (market-identifier uint))
  (map-get? sports-betting-markets { market-identifier: market-identifier })
)

;; Retrieve specific participant's betting position and stake
(define-read-only (get-participant-betting-details (market-identifier uint) (participant-principal principal))
  (map-get? participant-betting-positions { market-identifier: market-identifier, participant-principal: participant-principal })
)

;; Get current blockchain block height for deadline validation
(define-read-only (get-current-blockchain-height)
  block-height
)

;; Retrieve the next available market identifier
(define-read-only (get-next-available-market-id)
  (var-get sequential-market-identifier)
)

;; List all supported payout distribution methods
(define-read-only (get-supported-payout-strategies)
  (var-get available-payout-methods)
)

;; Calculate potential winnings for a specific participant and market
(define-read-only (estimate-potential-participant-winnings 
  (market-identifier uint) 
  (participant-principal principal))
  (let
    (
      (market-data (unwrap! (get-betting-market-information market-identifier) (err "Betting market not located")))
      (participant-data (unwrap! (get-participant-betting-details market-identifier participant-principal) (err "Participant position not found")))
      (winning-outcome-list (get declared-winning-outcomes market-data))
    )
    (if (> (len winning-outcome-list) u0)
      (ok (compute-participant-payout market-data participant-data winning-outcome-list))
      (err "Market outcome not yet determined")
    )
  )
)

;; Calculate payout amount based on market configuration and participant position
(define-private (compute-participant-payout 
  (market-data { market-creator-principal: principal, sporting-event-description: (string-ascii 256), available-betting-outcomes: (list 10 (string-ascii 64)), accumulated-prize-pool: uint, market-currently-active: bool, declared-winning-outcomes: (list 5 uint), wager-acceptance-deadline: uint, selected-payout-method: (string-ascii 20), outcome-payout-multipliers: (optional (list 10 uint)) }) 
  (participant-data { selected-outcome-position: uint, committed-stake-amount: uint }) 
  (winning-outcomes-list (list 5 uint)))
  (let
    (
      (payout-strategy (get selected-payout-method market-data))
      (total-accumulated-pool (get accumulated-prize-pool market-data))
      (participant-stake (get committed-stake-amount participant-data))
      (total-winners-count (len winning-outcomes-list))
    )
    (if (is-eq payout-strategy "winner-takes-all")
      (/ total-accumulated-pool total-winners-count)
      (if (is-eq payout-strategy "stake-proportional")
        participant-stake
        (let
          (
            (multipliers-list (unwrap! (get outcome-payout-multipliers market-data) u0))
            (outcome-multiplier (unwrap! (element-at multipliers-list (- (get selected-outcome-position participant-data) u1)) u0))
          )
          (+ participant-stake (* participant-stake (/ outcome-multiplier u100)))
        )
      )
    )
  )
)

;; Calculate participant's stake for specific outcome in market
(define-private (get-participant-stake-for-outcome (outcome-position uint) (market-identifier uint))
  (let
    (
      (participant-position (get-participant-betting-details market-identifier tx-sender))
    )
    (match participant-position
      position-information
        (if (is-eq (get selected-outcome-position position-information) outcome-position)
          (get committed-stake-amount position-information)
          u0
        )
      u0
    )
  )
)

;; Execute refund transaction for participant in cancelled market
(define-private (execute-participant-refund (market-identifier uint))
  (let
    ((participant-position (get-participant-betting-details market-identifier tx-sender)))
    (match participant-position
      position-information 
        (match (as-contract (stx-transfer? (get committed-stake-amount position-information) tx-sender tx-sender))
          successful-transfer (begin
            (map-delete participant-betting-positions { market-identifier: market-identifier, participant-principal: tx-sender })
            (ok true)
          )
          failed-transfer ERR-PAYOUT-TRANSACTION-FAILED
        )
      ERR-REFUND-PREVIOUSLY-PROCESSED
    )
  )
)

;; Validate winning outcome indices against maximum allowed outcomes
(define-private (verify-winning-outcome-indices (winner-outcome-indices (list 5 uint)) (maximum-outcome-index uint))
  (let
    (
      (first-winning-outcome (element-at winner-outcome-indices u0))
      (second-winning-outcome (element-at winner-outcome-indices u1))
      (third-winning-outcome (element-at winner-outcome-indices u2))
      (fourth-winning-outcome (element-at winner-outcome-indices u3))
      (fifth-winning-outcome (element-at winner-outcome-indices u4))
    )
    (and
      (match first-winning-outcome
        outcome-value (and (> outcome-value u0) (<= outcome-value maximum-outcome-index))
        true)
      (match second-winning-outcome
        outcome-value (and (> outcome-value u0) (<= outcome-value maximum-outcome-index))
        true)
      (match third-winning-outcome
        outcome-value (and (> outcome-value u0) (<= outcome-value maximum-outcome-index))
        true)
      (match fourth-winning-outcome
        outcome-value (and (> outcome-value u0) (<= outcome-value maximum-outcome-index))
        true)
      (match fifth-winning-outcome
        outcome-value (and (> outcome-value u0) (<= outcome-value maximum-outcome-index))
        true)
    )
  )
)

;; Check if payout method is supported by the platform
(define-private (validate-payout-method-support (payout-method (string-ascii 20)))
  (is-some (index-of (var-get available-payout-methods) payout-method))
)

;; Determine if payout method requires odds configuration data
(define-private (payout-method-needs-odds-data (payout-method (string-ascii 20)))
  (and 
    (not (is-eq payout-method "winner-takes-all")) 
    (not (is-eq payout-method "stake-proportional"))
  )
)

;; Verify authorization for market management operations
(define-private (verify-market-management-authorization (market-creator-principal principal))
  (or (is-eq market-creator-principal tx-sender) (is-eq contract-administrator tx-sender))
)

;; Check if participant selected a winning outcome
(define-private (participant-selected-winning-outcome (participant-outcome uint) (winning-outcomes-list (list 5 uint)))
  (is-some (index-of winning-outcomes-list participant-outcome))
)

;; Create new sports betting market with comprehensive validation
(define-public (establish-sports-betting-market 
  (sporting-event-description (string-ascii 256)) 
  (available-betting-outcomes (list 10 (string-ascii 64))) 
  (wager-acceptance-deadline uint) 
  (selected-payout-method (string-ascii 20)) 
  (outcome-payout-multipliers (optional (list 10 uint))))
  (let
    (
      (new-market-identifier (var-get sequential-market-identifier))
    )
    (asserts! (> (len sporting-event-description) u0) ERR-EVENT-DESCRIPTION-EMPTY)
    (asserts! (> (len available-betting-outcomes) u1) ERR-INVALID-OUTCOME-COUNT)
    (asserts! (<= (len available-betting-outcomes) maximum-market-outcomes) ERR-INVALID-OUTCOME-COUNT)
    (asserts! (> wager-acceptance-deadline block-height) ERR-INVALID-BETTING-DEADLINE)
    (asserts! (validate-payout-method-support selected-payout-method) ERR-UNSUPPORTED-PAYOUT-METHOD)
    (asserts! (or (not (payout-method-needs-odds-data selected-payout-method)) (is-some outcome-payout-multipliers)) ERR-ODDS-DATA-MISSING)
    
    (map-set sports-betting-markets
      { market-identifier: new-market-identifier }
      {
        market-creator-principal: tx-sender,
        sporting-event-description: sporting-event-description,
        available-betting-outcomes: available-betting-outcomes,
        accumulated-prize-pool: u0,
        market-currently-active: true,
        declared-winning-outcomes: (list),
        wager-acceptance-deadline: wager-acceptance-deadline,
        selected-payout-method: selected-payout-method,
        outcome-payout-multipliers: outcome-payout-multipliers
      }
    )
    
    (var-set sequential-market-identifier (+ new-market-identifier u1))
    (ok new-market-identifier)
  )
)

;; Submit wager on specific outcome in betting market
(define-public (submit-participant-wager (market-identifier uint) (chosen-outcome uint) (wager-amount uint))
  (let
    (
      (market-data (unwrap! (get-betting-market-information market-identifier) ERR-BETTING-MARKET-NOT-FOUND))
      (current-participant-position (default-to { selected-outcome-position: u0, committed-stake-amount: u0 } 
                                   (get-participant-betting-details market-identifier tx-sender)))
    )
    (asserts! (>= wager-amount minimum-wager-amount) ERR-WAGER-AMOUNT-INVALID)
    (asserts! (get market-currently-active market-data) ERR-BETTING-MARKET-INACTIVE)
    (asserts! (and (> chosen-outcome u0) (<= chosen-outcome (len (get available-betting-outcomes market-data)))) ERR-OUTCOME-SELECTION-INVALID)
    (asserts! (< block-height (get wager-acceptance-deadline market-data)) ERR-BETTING-DEADLINE-EXCEEDED)
    
    (try! (stx-transfer? wager-amount tx-sender (as-contract tx-sender)))
    
    (map-set participant-betting-positions
      { market-identifier: market-identifier, participant-principal: tx-sender }
      {
        selected-outcome-position: chosen-outcome,
        committed-stake-amount: (+ wager-amount (get committed-stake-amount current-participant-position))
      }
    )
    
    (map-set sports-betting-markets
      { market-identifier: market-identifier }
      (merge market-data { accumulated-prize-pool: (+ (get accumulated-prize-pool market-data) wager-amount) })
    )
    
    (ok true)
  )
)

;; Deactivate betting market after deadline expires
(define-public (deactivate-betting-market (market-identifier uint))
  (let
    (
      (market-data (unwrap! (get-betting-market-information market-identifier) ERR-BETTING-MARKET-NOT-FOUND))
    )
    (asserts! (verify-market-management-authorization (get market-creator-principal market-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get market-currently-active market-data) ERR-BETTING-MARKET-INACTIVE)
    (asserts! (>= block-height (get wager-acceptance-deadline market-data)) ERR-ACTIVE-MARKET-CANNOT-CLOSE)
    
    (map-set sports-betting-markets
      { market-identifier: market-identifier }
      (merge market-data { market-currently-active: false })
    )
    (ok true)
  )
)

;; Cancel betting market before deadline and initiate refunds
(define-public (cancel-betting-market (market-identifier uint))
  (let
    (
      (market-data (unwrap! (get-betting-market-information market-identifier) ERR-BETTING-MARKET-NOT-FOUND))
    )
    (asserts! (is-eq (get market-creator-principal market-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get market-currently-active market-data) ERR-BETTING-MARKET-INACTIVE)
    (asserts! (< block-height (get wager-acceptance-deadline market-data)) ERR-EXPIRED-MARKET-CANNOT-CANCEL)
    
    (map-set sports-betting-markets
      { market-identifier: market-identifier }
      (merge market-data { market-currently-active: false })
    )
    
    (execute-participant-refund market-identifier)
  )
)

;; Process winning payout claim for resolved market
(define-public (process-winning-payout-claim (market-identifier uint))
  (let
    (
      (market-data (unwrap! (get-betting-market-information market-identifier) ERR-BETTING-MARKET-NOT-FOUND))
      (participant-data (unwrap! (get-participant-betting-details market-identifier tx-sender) ERR-BETTING-MARKET-NOT-FOUND))
      (winning-outcome-indices (get declared-winning-outcomes market-data))
    )
    (asserts! (participant-selected-winning-outcome (get selected-outcome-position participant-data) winning-outcome-indices) ERR-SELECTED-OUTCOME-NOT-WINNER)
    
    (let
      (
        (calculated-payout-amount (compute-participant-payout market-data participant-data winning-outcome-indices))
      )
      (try! (as-contract (stx-transfer? calculated-payout-amount tx-sender tx-sender)))
      (map-delete participant-betting-positions { market-identifier: market-identifier, participant-principal: tx-sender })
      (ok calculated-payout-amount)
    )
  )
)

;; Officially declare winning outcomes for resolved sporting event
(define-public (establish-market-winning-outcomes (market-identifier uint) (winning-outcome-indices (list 5 uint)))
  (let
    (
      (market-data (unwrap! (get-betting-market-information market-identifier) ERR-BETTING-MARKET-NOT-FOUND))
    )
    (asserts! (is-eq contract-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (get market-currently-active market-data)) ERR-BETTING-MARKET-INACTIVE)
    (asserts! (is-eq (len (get declared-winning-outcomes market-data)) u0) ERR-MARKET-OUTCOME-ALREADY-DETERMINED)
    (asserts! (> (len winning-outcome-indices) u0) ERR-WINNERS-NOT-DECLARED)
    (asserts! (<= (len winning-outcome-indices) maximum-winners-per-event) ERR-EXCESSIVE-WINNERS-DECLARED)
    
    (asserts! (verify-winning-outcome-indices winning-outcome-indices (len (get available-betting-outcomes market-data))) ERR-WINNER-DECLARATION-INVALID)
    
    (map-set sports-betting-markets
      { market-identifier: market-identifier }
      (merge market-data { declared-winning-outcomes: winning-outcome-indices })
    )
    (ok true)
  )
)

;; Retrieve comprehensive contract metadata and statistics
(define-public (get-platform-metadata)
  (ok {
    platform-name: "Sports Betting Exchange",
    platform-administrator: contract-administrator,
    total-markets-established: (- (var-get sequential-market-identifier) u1),
    supported-payout-strategies: (var-get available-payout-methods)
  })
)

;; Generate detailed statistics for specific betting market
(define-public (generate-market-statistics (market-identifier uint))
  (let
    (
      (market-data (unwrap! (get-betting-market-information market-identifier) ERR-BETTING-MARKET-NOT-FOUND))
    )
    (ok {
      total-accumulated-pool: (get accumulated-prize-pool market-data),
      available-outcome-count: (len (get available-betting-outcomes market-data)),
      market-outcome-resolved: (> (len (get declared-winning-outcomes market-data)) u0),
      remaining-blocks-until-deadline: (- (get wager-acceptance-deadline market-data) block-height)
    })
  )
)

(begin
  (var-set sequential-market-identifier u1)
)