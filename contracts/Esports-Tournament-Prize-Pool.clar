(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-state (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-already-registered (err u105))
(define-constant err-tournament-full (err u106))
(define-constant err-registration-closed (err u107))

(define-constant err-invalid-amount (err u108))
(define-constant err-sponsorship-closed (err u109))

(define-data-var tournament-counter uint u0)

(define-map tournaments uint {
  name: (string-ascii 50),
  entry-fee: uint,
  max-players: uint,
  current-players: uint,
  prize-pool: uint,
  status: (string-ascii 20),
  creator: principal,
  start-block: uint,
  end-block: uint,
  winner: (optional principal)
})

(define-map tournament-players {tournament-id: uint, player: principal} bool)
(define-map player-tournaments principal (list 50 uint))

(define-public (create-tournament (name (string-ascii 50)) (entry-fee uint) (max-players uint) (duration uint))
  (let ((tournament-id (+ (var-get tournament-counter) u1)))
    (map-set tournaments tournament-id {
      name: name,
      entry-fee: entry-fee,
      max-players: max-players,
      current-players: u0,
      prize-pool: u0,
      status: "registration",
      creator: tx-sender,
      start-block: stacks-block-height,
      end-block: (+ stacks-block-height duration),
      winner: none
    })
    (var-set tournament-counter tournament-id)
    (ok tournament-id)
  )
)

(define-public (register-for-tournament (tournament-id uint))
  (let ((tournament (unwrap! (map-get? tournaments tournament-id) err-not-found))
        (current-balance (stx-get-balance tx-sender)))
    
    (asserts! (>= current-balance (get entry-fee tournament)) err-insufficient-funds)
    (asserts! (is-eq (get status tournament) "registration") err-registration-closed)
    (asserts! (< (get current-players tournament) (get max-players tournament)) err-tournament-full)
    (asserts! (is-none (map-get? tournament-players {tournament-id: tournament-id, player: tx-sender})) err-already-registered)
    
    (try! (stx-transfer? (get entry-fee tournament) tx-sender (as-contract tx-sender)))
    
    (map-set tournament-players {tournament-id: tournament-id, player: tx-sender} true)
    (map-set tournaments tournament-id (merge tournament {
      current-players: (+ (get current-players tournament) u1),
      prize-pool: (+ (get prize-pool tournament) (get entry-fee tournament))
    }))
    
    (let ((player-tournaments-list (default-to (list) (map-get? player-tournaments tx-sender))))
      (map-set player-tournaments tx-sender (unwrap! (as-max-len? (append player-tournaments-list tournament-id) u50) err-tournament-full))
    )
    
    (ok true)
  )
)

(define-public (start-tournament (tournament-id uint))
  (let ((tournament (unwrap! (map-get? tournaments tournament-id) err-not-found)))
    (asserts! (or (is-eq tx-sender (get creator tournament)) (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (is-eq (get status tournament) "registration") err-invalid-state)
    (asserts! (> (get current-players tournament) u1) err-invalid-state)
    
    (map-set tournaments tournament-id (merge tournament {status: "active"}))
    (ok true)
  )
)

(define-public (declare-winner (tournament-id uint) (winner principal))
  (let ((tournament (unwrap! (map-get? tournaments tournament-id) err-not-found)))
    (asserts! (or (is-eq tx-sender (get creator tournament)) (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (is-eq (get status tournament) "active") err-invalid-state)
    (asserts! (is-some (map-get? tournament-players {tournament-id: tournament-id, player: winner})) err-unauthorized)
    
    (map-set tournaments tournament-id (merge tournament {
      status: "completed",
      winner: (some winner)
    }))
    
    (try! (payout-winner tournament-id winner (get prize-pool tournament)))
    (ok true)
  )
)

(define-private (payout-winner (tournament-id uint) (winner principal) (prize-amount uint))
  (let ((payout-90-percent (/ (* prize-amount u90) u100))
        (creator-fee (/ (* prize-amount u10) u100))
        (tournament (unwrap! (map-get? tournaments tournament-id) err-not-found)))
    
    (try! (as-contract (stx-transfer? payout-90-percent tx-sender winner)))
    (try! (as-contract (stx-transfer? creator-fee tx-sender (get creator tournament))))
    (ok true)
  )
)

(define-public (end-tournament (tournament-id uint))
  (let ((tournament (unwrap! (map-get? tournaments tournament-id) err-not-found)))
    (asserts! (or (is-eq tx-sender (get creator tournament)) (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (>= stacks-block-height (get end-block tournament)) err-invalid-state)
    
    (if (is-eq (get status tournament) "registration")
      (begin
        (map-set tournaments tournament-id (merge tournament {status: "cancelled"}))
        (try! (refund-all-players tournament-id))
        (ok true)
      )
      (if (and (is-eq (get status tournament) "active") (is-none (get winner tournament)))
        (begin
          (map-set tournaments tournament-id (merge tournament {status: "cancelled"}))
          (try! (refund-all-players tournament-id))
          (ok true)
        )
        (ok false)
      )
    )
  )
)

(define-private (refund-all-players (tournament-id uint))
  (let ((tournament (unwrap! (map-get? tournaments tournament-id) err-not-found)))
    (ok true)
  )
)

(define-public (emergency-refund (tournament-id uint) (player principal))
  (let ((tournament (unwrap! (map-get? tournaments tournament-id) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? tournament-players {tournament-id: tournament-id, player: player})) err-not-found)
    
    (try! (as-contract (stx-transfer? (get entry-fee tournament) tx-sender player)))
    (ok true)
  )
)

(define-read-only (get-tournament (tournament-id uint))
  (map-get? tournaments tournament-id)
)

(define-read-only (get-tournament-count)
  (var-get tournament-counter)
)

(define-read-only (is-player-registered (tournament-id uint) (player principal))
  (is-some (map-get? tournament-players {tournament-id: tournament-id, player: player}))
)

(define-read-only (get-player-tournaments (player principal))
  (map-get? player-tournaments player)
)

(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)


(define-map player-stats principal {
  tournaments-played: uint,
  tournaments-won: uint,
  total-earnings: uint,
  total-entry-fees-paid: uint,
  best-tournament-size: uint
})

(define-data-var leaderboard-players (list 100 principal) (list))

(define-private (update-player-stats-on-registration (player principal) (entry-fee uint))
  (let ((current-stats (default-to {tournaments-played: u0, tournaments-won: u0, total-earnings: u0, total-entry-fees-paid: u0, best-tournament-size: u0} 
                                   (map-get? player-stats player))))
    (map-set player-stats player (merge current-stats {
      tournaments-played: (+ (get tournaments-played current-stats) u1),
      total-entry-fees-paid: (+ (get total-entry-fees-paid current-stats) entry-fee)
    }))
    (update-leaderboard-list player)
  )
)

(define-private (update-player-stats-on-win (winner principal) (earnings uint) (tournament-size uint))
  (let ((current-stats (default-to {tournaments-played: u0, tournaments-won: u0, total-earnings: u0, total-entry-fees-paid: u0, best-tournament-size: u0} 
                                   (map-get? player-stats winner))))
    (map-set player-stats winner (merge current-stats {
      tournaments-won: (+ (get tournaments-won current-stats) u1),
      total-earnings: (+ (get total-earnings current-stats) earnings),
      best-tournament-size: (if (> tournament-size (get best-tournament-size current-stats)) tournament-size (get best-tournament-size current-stats))
    }))
  )
)

(define-private (update-leaderboard-list (player principal))
  (let ((current-list (var-get leaderboard-players)))
    (if (is-none (index-of current-list player))
      (match (as-max-len? (append current-list player) u100)
        new-list (var-set leaderboard-players new-list)
        false)
      true
    )
  )
)

(define-public (update-stats-on-tournament-join (player principal) (entry-fee uint))
  (begin
    (update-player-stats-on-registration player entry-fee)
    (ok true)
  )
)

(define-public (update-stats-on-tournament-win (winner principal) (earnings uint) (tournament-size uint))
  (begin
    (update-player-stats-on-win winner earnings tournament-size)
    (ok true)
  )
)

(define-read-only (get-player-stats (player principal))
  (map-get? player-stats player)
)

(define-read-only (get-player-win-rate (player principal))
  (match (map-get? player-stats player)
    stats (if (> (get tournaments-played stats) u0)
            (some (/ (* (get tournaments-won stats) u10000) (get tournaments-played stats)))
            (some u0))
    none
  )
)

(define-read-only (get-player-profit (player principal))
  (match (map-get? player-stats player)
    stats (some (- (get total-earnings stats) (get total-entry-fees-paid stats)))
    none
  )
)

(define-read-only (get-leaderboard-by-wins)
  (let ((players-list (var-get leaderboard-players)))
    (map get-player-with-wins players-list)
  )
)

(define-read-only (get-leaderboard-by-earnings)
  (let ((players-list (var-get leaderboard-players)))
    (map get-player-with-earnings players-list)
  )
)

(define-private (get-player-with-wins (player principal))
  (let ((stats (default-to {tournaments-played: u0, tournaments-won: u0, total-earnings: u0, total-entry-fees-paid: u0, best-tournament-size: u0} (map-get? player-stats player))))
    {player: player, wins: (get tournaments-won stats)}
  )
)

(define-private (get-player-with-earnings (player principal))
  (let ((stats (default-to {tournaments-played: u0, tournaments-won: u0, total-earnings: u0, total-entry-fees-paid: u0, best-tournament-size: u0} (map-get? player-stats player))))
    {player: player, earnings: (get total-earnings stats)}
  )
)

(define-map tournament-sponsors {tournament-id: uint, sponsor: principal} uint)
(define-map tournament-sponsor-list uint (list 50 principal))
(define-map tournament-total-sponsorship uint uint)

(define-public (sponsor-tournament (tournament-id uint) (amount uint))
  (let ((tournament (unwrap! (map-get? tournaments tournament-id) err-not-found))
        (current-sponsorship (default-to u0 (map-get? tournament-sponsors {tournament-id: tournament-id, sponsor: tx-sender})))
        (sponsor-list (default-to (list) (map-get? tournament-sponsor-list tournament-id)))
        (total-sponsored (default-to u0 (map-get? tournament-total-sponsorship tournament-id))))
    
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (or (is-eq (get status tournament) "registration") (is-eq (get status tournament) "active")) err-sponsorship-closed)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set tournament-sponsors {tournament-id: tournament-id, sponsor: tx-sender} (+ current-sponsorship amount))
    
    (if (is-eq current-sponsorship u0)
      (match (as-max-len? (append sponsor-list tx-sender) u50)
        new-list (map-set tournament-sponsor-list tournament-id new-list)
        false)
      true
    )
    
    (map-set tournament-total-sponsorship tournament-id (+ total-sponsored amount))
    
    (map-set tournaments tournament-id (merge tournament {
      prize-pool: (+ (get prize-pool tournament) amount)
    }))
    
    (ok amount)
  )
)

(define-read-only (get-tournament-sponsorship (tournament-id uint))
  (default-to u0 (map-get? tournament-total-sponsorship tournament-id))
)

(define-read-only (get-sponsor-contribution (tournament-id uint) (sponsor principal))
  (default-to u0 (map-get? tournament-sponsors {tournament-id: tournament-id, sponsor: sponsor}))
)

(define-read-only (get-tournament-sponsors (tournament-id uint))
  (default-to (list) (map-get? tournament-sponsor-list tournament-id))
)

(define-read-only (get-top-sponsor (tournament-id uint))
  (let ((sponsor-list (get-tournament-sponsors tournament-id)))
    (fold find-highest-sponsor sponsor-list {sponsor: none, amount: u0})
  )
)

(define-private (find-highest-sponsor (sponsor principal) (current-max {sponsor: (optional principal), amount: uint}))
  (let ((contribution (get-sponsor-contribution (get amount current-max) sponsor)))
    (if (> contribution (get amount current-max))
      {sponsor: (some sponsor), amount: contribution}
      current-max
    )
  )
)