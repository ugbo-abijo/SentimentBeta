;; title: SentimentBeta
;; version: 1.0.0
;; summary: On-chain sentiment oracle derivatives tracking social signal alpha
;; description: A decentralized platform for submitting sentiment data, creating derivative positions,
;;              and settling based on aggregated social sentiment signals

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-stake (err u102))
(define-constant err-invalid-sentiment (err u103))
(define-constant err-position-not-found (err u104))
(define-constant err-already-settled (err u105))
(define-constant err-settlement-not-ready (err u106))
(define-constant err-insufficient-balance (err u107))
(define-constant err-oracle-not-registered (err u108))

;; Minimum stake required to become an oracle (1000 STX)
(define-constant min-oracle-stake u1000000000)

;; Sentiment range: 0-100 (0 = extremely bearish, 50 = neutral, 100 = extremely bullish)
(define-constant min-sentiment u0)
(define-constant max-sentiment u100)

;; Settlement period in blocks (approximately 24 hours assuming 10-minute blocks)
(define-constant settlement-period u144)

;; Data Variables
(define-data-var next-position-id uint u1)
(define-data-var next-signal-id uint u1)
(define-data-var platform-fee-percent uint u2) ;; 2% platform fee

;; Data Maps

;; Oracle registration and reputation
(define-map oracles
    principal
    {
        stake: uint,
        reputation-score: uint,
        total-submissions: uint,
        accurate-submissions: uint,
        registered-at: uint
    }
)

;; Sentiment signals submitted by oracles
(define-map sentiment-signals
    uint ;; signal-id
    {
        oracle: principal,
        asset-symbol: (string-ascii 10),
        sentiment-score: uint,
        timestamp: uint,
        block-height: uint,
        metadata: (string-utf8 256)
    }
)

;; Aggregated sentiment data per asset per period
(define-map aggregated-sentiment
    { asset-symbol: (string-ascii 10), period-start: uint }
    {
        total-sentiment: uint,
        submission-count: uint,
        weighted-sentiment: uint,
        is-finalized: bool
    }
)

;; Derivative positions
(define-map positions
    uint ;; position-id
    {
        trader: principal,
        asset-symbol: (string-ascii 10),
        position-type: (string-ascii 5), ;; "LONG" or "SHORT"
        entry-sentiment: uint,
        amount: uint,
        leverage: uint,
        open-block: uint,
        settlement-block: uint,
        is-settled: bool,
        pnl: int
    }
)

;; User balances for collateral
(define-map user-balances
    principal
    uint
)

;; Public Functions

;; Register as a sentiment oracle
(define-public (register-oracle (stake-amount uint))
    (let
        (
            (sender tx-sender)
        )
        (asserts! (>= stake-amount min-oracle-stake) err-insufficient-stake)

        ;; Transfer stake to contract
        (try! (stx-transfer? stake-amount sender (as-contract tx-sender)))

        ;; Register oracle
        (map-set oracles sender {
            stake: stake-amount,
            reputation-score: u100,
            total-submissions: u0,
            accurate-submissions: u0,
            registered-at: stacks-block-height
        })

        (ok true)
    )
)

;; Submit sentiment signal (oracle only)
(define-public (submit-sentiment (asset-symbol (string-ascii 10)) (sentiment-score uint) (metadata (string-utf8 256)))
    (let
        (
            (sender tx-sender)
            (signal-id (var-get next-signal-id))
            (period-start (get-period-start stacks-block-height))
            (oracle-data (unwrap! (map-get? oracles sender) err-oracle-not-registered))
        )
        ;; Validate sentiment score
        (asserts! (and (>= sentiment-score min-sentiment) (<= sentiment-score max-sentiment)) err-invalid-sentiment)

        ;; Record signal
        (map-set sentiment-signals signal-id {
            oracle: sender,
            asset-symbol: asset-symbol,
            sentiment-score: sentiment-score,
            timestamp: burn-block-height,
            block-height: stacks-block-height,
            metadata: metadata
        })

        ;; Update aggregated sentiment
        (update-aggregated-sentiment asset-symbol period-start sentiment-score (get reputation-score oracle-data))

        ;; Update oracle stats
        (map-set oracles sender (merge oracle-data {
            total-submissions: (+ (get total-submissions oracle-data) u1)
        }))

        ;; Increment signal ID
        (var-set next-signal-id (+ signal-id u1))

        (ok signal-id)
    )
)

;; Open a derivative position
(define-public (open-position
    (asset-symbol (string-ascii 10))
    (position-type (string-ascii 5))
    (amount uint)
    (leverage uint))
    (let
        (
            (sender tx-sender)
            (position-id (var-get next-position-id))
            (period-start (get-period-start stacks-block-height))
            (current-sentiment (get-current-sentiment asset-symbol period-start))
            (user-balance (default-to u0 (map-get? user-balances sender)))
            (required-collateral (* amount leverage))
        )
        ;; Check sufficient balance
        (asserts! (>= user-balance required-collateral) err-insufficient-balance)

        ;; Validate position type
        (asserts! (or (is-eq position-type "LONG") (is-eq position-type "SHORT")) err-invalid-sentiment)

        ;; Lock collateral
        (map-set user-balances sender (- user-balance required-collateral))

        ;; Create position
        (map-set positions position-id {
            trader: sender,
            asset-symbol: asset-symbol,
            position-type: position-type,
            entry-sentiment: current-sentiment,
            amount: amount,
            leverage: leverage,
            open-block: stacks-block-height,
            settlement-block: (+ stacks-block-height settlement-period),
            is-settled: false,
            pnl: 0
        })

        ;; Increment position ID
        (var-set next-position-id (+ position-id u1))

        (ok position-id)
    )
)

;; Settle a position
(define-public (settle-position (position-id uint))
    (let
        (
            (position (unwrap! (map-get? positions position-id) err-position-not-found))
            (sender tx-sender)
            (trader (get trader position))
        )
        ;; Only trader can settle
        (asserts! (is-eq sender trader) err-not-authorized)

        ;; Check not already settled
        (asserts! (not (get is-settled position)) err-already-settled)

        ;; Check settlement period reached
        (asserts! (>= stacks-block-height (get settlement-block position)) err-settlement-not-ready)

        ;; Calculate PnL
        (let
            (
                (period-start (get-period-start (get settlement-block position)))
                (exit-sentiment (get-current-sentiment (get asset-symbol position) period-start))
                (sentiment-change (- (to-int exit-sentiment) (to-int (get entry-sentiment position))))
                (pnl (calculate-pnl position sentiment-change))
                (position-value (to-int (* (get amount position) (get leverage position))))
                (final-value (+ position-value pnl))
                (final-amount (if (> final-value 0)
                    (to-uint final-value)
                    u0
                ))
                (platform-fee (/ (* final-amount (var-get platform-fee-percent)) u100))
                (user-payout (- final-amount platform-fee))
                (current-balance (default-to u0 (map-get? user-balances trader)))
            )
            ;; Update position as settled
            (map-set positions position-id (merge position {
                is-settled: true,
                pnl: pnl
            }))

            ;; Return funds to trader
            (map-set user-balances trader (+ current-balance user-payout))

            (ok { pnl: pnl, payout: user-payout, fee: platform-fee })
        )
    )
)

;; Deposit collateral
(define-public (deposit (amount uint))
    (let
        (
            (sender tx-sender)
            (current-balance (default-to u0 (map-get? user-balances sender)))
        )
        ;; Transfer STX to contract
        (try! (stx-transfer? amount sender (as-contract tx-sender)))

        ;; Update balance
        (map-set user-balances sender (+ current-balance amount))

        (ok (+ current-balance amount))
    )
)

;; Withdraw collateral
(define-public (withdraw (amount uint))
    (let
        (
            (sender tx-sender)
            (current-balance (default-to u0 (map-get? user-balances sender)))
        )
        ;; Check sufficient balance
        (asserts! (>= current-balance amount) err-insufficient-balance)

        ;; Update balance
        (map-set user-balances sender (- current-balance amount))

        ;; Transfer STX from contract
        (as-contract (stx-transfer? amount tx-sender sender))
    )
)

;; Read-Only Functions

;; Get oracle information
(define-read-only (get-oracle (oracle principal))
    (map-get? oracles oracle)
)

;; Get sentiment signal
(define-read-only (get-signal (signal-id uint))
    (map-get? sentiment-signals signal-id)
)

;; Get aggregated sentiment for an asset in a period
(define-read-only (get-aggregated-sentiment (asset-symbol (string-ascii 10)) (period-start uint))
    (map-get? aggregated-sentiment { asset-symbol: asset-symbol, period-start: period-start })
)

;; Get position details
(define-read-only (get-position (position-id uint))
    (map-get? positions position-id)
)

;; Get user balance
(define-read-only (get-user-balance (user principal))
    (ok (default-to u0 (map-get? user-balances user)))
)

;; Get current sentiment for an asset
(define-read-only (get-current-sentiment (asset-symbol (string-ascii 10)) (period-start uint))
    (let
        (
            (agg-data (map-get? aggregated-sentiment { asset-symbol: asset-symbol, period-start: period-start }))
        )
        (match agg-data
            data (if (> (get submission-count data) u0)
                (/ (get weighted-sentiment data) (get submission-count data))
                u50) ;; Default to neutral if no data
            u50 ;; Default to neutral if no aggregated data
        )
    )
)

;; Private Functions

;; Get the start of the current settlement period
(define-private (get-period-start (current-block uint))
    (- current-block (mod current-block settlement-period))
)

;; Update aggregated sentiment
(define-private (update-aggregated-sentiment (asset-symbol (string-ascii 10)) (period-start uint) (sentiment uint) (weight uint))
    (let
        (
            (current-agg (default-to
                { total-sentiment: u0, submission-count: u0, weighted-sentiment: u0, is-finalized: false }
                (map-get? aggregated-sentiment { asset-symbol: asset-symbol, period-start: period-start })
            ))
        )
        (map-set aggregated-sentiment
            { asset-symbol: asset-symbol, period-start: period-start }
            {
                total-sentiment: (+ (get total-sentiment current-agg) sentiment),
                submission-count: (+ (get submission-count current-agg) u1),
                weighted-sentiment: (+ (get weighted-sentiment current-agg) (* sentiment weight)),
                is-finalized: false
            }
        )
    )
)

;; Calculate profit/loss for a position
(define-private (calculate-pnl (position { trader: principal, asset-symbol: (string-ascii 10), position-type: (string-ascii 5), entry-sentiment: uint, amount: uint, leverage: uint, open-block: uint, settlement-block: uint, is-settled: bool, pnl: int }) (sentiment-change int))
    (let
        (
            (base-amount (to-int (* (get amount position) (get leverage position))))
            (multiplier (if (is-eq (get position-type position) "LONG") 1 -1))
        )
        ;; PnL = base_amount * (sentiment_change / 100) * multiplier * leverage
        (/ (* (* (* base-amount sentiment-change) multiplier) (to-int (get leverage position))) 100)
    )
)
