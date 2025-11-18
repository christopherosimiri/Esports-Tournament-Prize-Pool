(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-bracket (err u203))
(define-constant err-already-finalized (err u204))
(define-constant err-invalid-payout (err u205))

(define-data-var bracket-counter uint u0)

(define-map brackets uint {
  tournament-id: uint,
  creator: principal,
  prize-pool: uint,
  num-positions: uint,
  finalized: bool,
  payout-first: uint,
  payout-second: uint,
  payout-third: uint,
  payout-fourth: uint
})

(define-map bracket-positions {bracket-id: uint, position: uint} (optional principal))

(define-public (create-bracket 
  (tournament-id uint) 
  (prize-pool uint) 
  (num-positions uint)
  (payout-first uint)
  (payout-second uint)
  (payout-third uint)
  (payout-fourth uint))
  (let ((bracket-id (+ (var-get bracket-counter) u1))
        (total-payout (+ (+ payout-first payout-second) (+ payout-third payout-fourth))))
    
    (asserts! (and (>= num-positions u2) (<= num-positions u4)) err-invalid-bracket)
    (asserts! (is-eq total-payout u100) err-invalid-payout)
    
    (map-set brackets bracket-id {
      tournament-id: tournament-id,
      creator: tx-sender,
      prize-pool: prize-pool,
      num-positions: num-positions,
      finalized: false,
      payout-first: payout-first,
      payout-second: payout-second,
      payout-third: payout-third,
      payout-fourth: payout-fourth
    })
    
    (var-set bracket-counter bracket-id)
    (ok bracket-id)
  )
)

(define-public (set-position (bracket-id uint) (position uint) (player principal))
  (let ((bracket (unwrap! (map-get? brackets bracket-id) err-not-found)))
    
    (asserts! (is-eq tx-sender (get creator bracket)) err-unauthorized)
    (asserts! (not (get finalized bracket)) err-already-finalized)
    (asserts! (and (>= position u1) (<= position (get num-positions bracket))) err-invalid-bracket)
    
    (map-set bracket-positions {bracket-id: bracket-id, position: position} (some player))
    (ok true)
  )
)

(define-public (finalize-bracket (bracket-id uint))
  (let ((bracket (unwrap! (map-get? brackets bracket-id) err-not-found)))
    
    (asserts! (is-eq tx-sender (get creator bracket)) err-unauthorized)
    (asserts! (not (get finalized bracket)) err-already-finalized)
    
    (map-set brackets bracket-id (merge bracket {finalized: true}))
    (try! (distribute-prizes bracket-id))
    (ok true)
  )
)

(define-private (distribute-prizes (bracket-id uint))
  (let ((bracket (unwrap! (map-get? brackets bracket-id) err-not-found)))
    
    (try! (payout-position bracket-id u1 (get payout-first bracket) (get prize-pool bracket)))
    (try! (payout-position bracket-id u2 (get payout-second bracket) (get prize-pool bracket)))
    
    (and (>= (get num-positions bracket) u3)
      (try! (payout-position bracket-id u3 (get payout-third bracket) (get prize-pool bracket))))
    
    (and (>= (get num-positions bracket) u4)
      (try! (payout-position bracket-id u4 (get payout-fourth bracket) (get prize-pool bracket))))
    
    (ok true)
  )
)

(define-private (payout-position (bracket-id uint) (position uint) (payout-percent uint) (total-prize uint))
  (match (map-get? bracket-positions {bracket-id: bracket-id, position: position})
    player-opt (match player-opt
      player (begin
        (let ((amount (/ (* total-prize payout-percent) u100)))
          (as-contract (stx-transfer? amount tx-sender player))))
      (ok true))
    (ok true)
  )
)

(define-read-only (get-bracket (bracket-id uint))
  (map-get? brackets bracket-id)
)

(define-read-only (get-position-player (bracket-id uint) (position uint))
  (map-get? bracket-positions {bracket-id: bracket-id, position: position})
)

(define-read-only (get-bracket-count)
  (var-get bracket-counter)
)
