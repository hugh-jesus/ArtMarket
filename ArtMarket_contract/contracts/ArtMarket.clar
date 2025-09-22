
;; title: ArtMarket
;; version: 1.0.0
;; summary: An escrow system smart contract for digital art and NFT marketplace transactions
;; description: This contract facilitates secure peer-to-peer transactions for digital art and NFTs
;;              by holding funds in escrow until both parties fulfill their obligations

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_ESCROW_NOT_FOUND (err u101))
(define-constant ERR_ESCROW_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_AMOUNT (err u103))
(define-constant ERR_ESCROW_NOT_PENDING (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_ALREADY_RELEASED (err u106))
(define-constant ERR_ALREADY_REFUNDED (err u107))
(define-constant ERR_INVALID_PARTICIPANT (err u108))

;; data vars
(define-data-var next-escrow-id uint u1)

;; data maps
(define-map escrows
    { escrow-id: uint }
    {
        buyer: principal,
        seller: principal,
        amount: uint,
        art-hash: (string-ascii 64),
        status: (string-ascii 20),
        created-at: uint,
        deadline: uint
    }
)

(define-map escrow-balances
    { escrow-id: uint }
    { balance: uint }
)

;; public functions

;; Create a new escrow for an art transaction
(define-public (create-escrow (seller principal) (amount uint) (art-hash (string-ascii 64)) (deadline uint))
    (let
        (
            (escrow-id (var-get next-escrow-id))
            (current-block block-height)
        )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> deadline current-block) ERR_INVALID_AMOUNT)
        (asserts! (is-none (map-get? escrows { escrow-id: escrow-id })) ERR_ESCROW_ALREADY_EXISTS)

        ;; Transfer funds from buyer to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Create escrow record
        (map-set escrows
            { escrow-id: escrow-id }
            {
                buyer: tx-sender,
                seller: seller,
                amount: amount,
                art-hash: art-hash,
                status: "pending",
                created-at: current-block,
                deadline: deadline
            }
        )

        ;; Set escrow balance
        (map-set escrow-balances
            { escrow-id: escrow-id }
            { balance: amount }
        )

        ;; Increment next escrow ID
        (var-set next-escrow-id (+ escrow-id u1))

        (ok escrow-id)
    )
)

;; Release funds to seller (called by buyer when art is received)
(define-public (release-funds (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
            (escrow-balance (unwrap! (map-get? escrow-balances { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get buyer escrow-data)) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status escrow-data) "pending") ERR_ESCROW_NOT_PENDING)
        (asserts! (> (get balance escrow-balance) u0) ERR_ALREADY_RELEASED)

        ;; Transfer funds to seller
        (try! (as-contract (stx-transfer? (get balance escrow-balance) tx-sender (get seller escrow-data))))

        ;; Update escrow status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow-data { status: "completed" })
        )

        ;; Clear balance
        (map-set escrow-balances
            { escrow-id: escrow-id }
            { balance: u0 }
        )

        (ok true)
    )
)

;; Refund funds to buyer (called by seller if cannot deliver, or by buyer after deadline)
(define-public (refund-escrow (escrow-id uint))
    (let
        (
            (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
            (escrow-balance (unwrap! (map-get? escrow-balances { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
            (current-block block-height)
        )
        (asserts! (is-eq (get status escrow-data) "pending") ERR_ESCROW_NOT_PENDING)
        (asserts! (> (get balance escrow-balance) u0) ERR_ALREADY_REFUNDED)

        ;; Check authorization: seller can refund anytime, buyer only after deadline
        (asserts!
            (or
                (is-eq tx-sender (get seller escrow-data))
                (and
                    (is-eq tx-sender (get buyer escrow-data))
                    (>= current-block (get deadline escrow-data))
                )
            )
            ERR_UNAUTHORIZED
        )

        ;; Transfer funds back to buyer
        (try! (as-contract (stx-transfer? (get balance escrow-balance) tx-sender (get buyer escrow-data))))

        ;; Update escrow status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow-data { status: "refunded" })
        )

        ;; Clear balance
        (map-set escrow-balances
            { escrow-id: escrow-id }
            { balance: u0 }
        )

        (ok true)
    )
)

;; Emergency function for contract owner to resolve disputes
(define-public (resolve-dispute (escrow-id uint) (award-to-seller bool))
    (let
        (
            (escrow-data (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
            (escrow-balance (unwrap! (map-get? escrow-balances { escrow-id: escrow-id }) ERR_ESCROW_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status escrow-data) "pending") ERR_ESCROW_NOT_PENDING)
        (asserts! (> (get balance escrow-balance) u0) ERR_INSUFFICIENT_FUNDS)

        (if award-to-seller
            ;; Award to seller
            (begin
                (try! (as-contract (stx-transfer? (get balance escrow-balance) tx-sender (get seller escrow-data))))
                (map-set escrows
                    { escrow-id: escrow-id }
                    (merge escrow-data { status: "resolved-seller" })
                )
            )
            ;; Award to buyer (refund)
            (begin
                (try! (as-contract (stx-transfer? (get balance escrow-balance) tx-sender (get buyer escrow-data))))
                (map-set escrows
                    { escrow-id: escrow-id }
                    (merge escrow-data { status: "resolved-buyer" })
                )
            )
        )

        ;; Clear balance
        (map-set escrow-balances
            { escrow-id: escrow-id }
            { balance: u0 }
        )

        (ok true)
    )
)

;; read only functions

;; Get escrow details
(define-read-only (get-escrow (escrow-id uint))
    (map-get? escrows { escrow-id: escrow-id })
)

;; Get escrow balance
(define-read-only (get-escrow-balance (escrow-id uint))
    (map-get? escrow-balances { escrow-id: escrow-id })
)

;; Get next escrow ID
(define-read-only (get-next-escrow-id)
    (var-get next-escrow-id)
)

;; Check if escrow is expired
(define-read-only (is-escrow-expired (escrow-id uint))
    (match (map-get? escrows { escrow-id: escrow-id })
        escrow-data (>= block-height (get deadline escrow-data))
        false
    )
)

;; Get all escrows for a specific buyer
(define-read-only (get-buyer-escrows (buyer principal))
    (ok buyer) ;; In a real implementation, you'd need to iterate through escrows
)

;; Get all escrows for a specific seller
(define-read-only (get-seller-escrows (seller principal))
    (ok seller) ;; In a real implementation, you'd need to iterate through escrows
)

;; private functions
;;

