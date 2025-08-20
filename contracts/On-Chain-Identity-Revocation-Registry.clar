(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_INPUT (err u103))
(define-constant ERR_ALREADY_REVOKED (err u104))

(define-data-var contract-owner principal tx-sender)

(define-map institutions principal {
    name: (string-ascii 64),
    registered-at: uint,
    active: bool
})

(define-map credentials (string-ascii 64) {
    issuer: principal,
    holder: (string-ascii 64),
    issued-at: uint,
    revoked: bool,
    revoked-at: (optional uint),
    revocation-reason: (optional (string-ascii 128))
})

(define-map institution-credentials principal (list 1000 (string-ascii 64)))

(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

(define-read-only (is-institution (institution principal))
    (match (map-get? institutions institution)
        entry (get active entry)
        false
    )
)

(define-read-only (get-institution-info (institution principal))
    (map-get? institutions institution)
)

(define-read-only (get-credential (credential-id (string-ascii 64)))
    (map-get? credentials credential-id)
)

(define-read-only (is-credential-revoked (credential-id (string-ascii 64)))
    (match (map-get? credentials credential-id)
        entry (get revoked entry)
        true
    )
)

(define-read-only (get-institution-credentials (institution principal))
    (default-to (list) (map-get? institution-credentials institution))
)

(define-public (register-institution (name (string-ascii 64)))
    (let
        (
            (caller tx-sender)
            (current-block stacks-block-height)
        )
        (asserts! (not (is-institution caller)) ERR_ALREADY_EXISTS)
        (asserts! (> (len name) u0) ERR_INVALID_INPUT)
        
        (map-set institutions caller {
            name: name,
            registered-at: current-block,
            active: true
        })
        
        (ok true)
    )
)

(define-public (deactivate-institution (institution principal))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-eq caller (var-get contract-owner)) ERR_UNAUTHORIZED)
        (asserts! (is-institution institution) ERR_NOT_FOUND)
        
        (map-set institutions institution
            (merge (unwrap-panic (map-get? institutions institution))
                   { active: false }
            )
        )
        
        (ok true)
    )
)

(define-public (issue-credential (credential-id (string-ascii 64)) (holder (string-ascii 64)))
    (let
        (
            (caller tx-sender)
            (current-block stacks-block-height)
            (existing-creds (get-institution-credentials caller))
        )
        (asserts! (is-institution caller) ERR_UNAUTHORIZED)
        (asserts! (> (len credential-id) u0) ERR_INVALID_INPUT)
        (asserts! (> (len holder) u0) ERR_INVALID_INPUT)
        (asserts! (is-none (map-get? credentials credential-id)) ERR_ALREADY_EXISTS)
        
        (map-set credentials credential-id {
            issuer: caller,
            holder: holder,
            issued-at: current-block,
            revoked: false,
            revoked-at: none,
            revocation-reason: none
        })
        
        (map-set institution-credentials caller 
            (unwrap-panic (as-max-len? (append existing-creds credential-id) u1000))
        )
        
        (ok credential-id)
    )
)

(define-public (revoke-credential (credential-id (string-ascii 64)) (reason (string-ascii 128)))
    (let
        (
            (caller tx-sender)
            (current-block stacks-block-height)
            (credential (unwrap! (map-get? credentials credential-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq caller (get issuer credential)) ERR_UNAUTHORIZED)
        (asserts! (not (get revoked credential)) ERR_ALREADY_REVOKED)
        (asserts! (> (len reason) u0) ERR_INVALID_INPUT)
        
        (map-set credentials credential-id
            (merge credential {
                revoked: true,
                revoked-at: (some current-block),
                revocation-reason: (some reason)
            })
        )
        
        (ok credential-id)
    )
)

(define-public (bulk-revoke-credentials (credential-ids (list 50 (string-ascii 64))) (reason (string-ascii 128)))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-institution caller) ERR_UNAUTHORIZED)
        (asserts! (> (len reason) u0) ERR_INVALID_INPUT)
        
        (fold revoke-single-credential credential-ids (ok (list)))
    )
)

(define-private (revoke-single-credential (credential-id (string-ascii 64)) (prev-result (response (list 50 (string-ascii 64)) uint)))
    (match prev-result
        success-list 
            (match (revoke-credential credential-id "Bulk revocation")
                ok-result (ok (unwrap-panic (as-max-len? (append success-list credential-id) u50)))
                err-result prev-result
            )
        error prev-result
    )
)

(define-public (verify-credential-status (credential-id (string-ascii 64)))
    (let
        (
            (credential (unwrap! (map-get? credentials credential-id) ERR_NOT_FOUND))
        )
        (ok {
            issuer: (get issuer credential),
            holder: (get holder credential),
            issued-at: (get issued-at credential),
            revoked: (get revoked credential),
            revoked-at: (get revoked-at credential),
            revocation-reason: (get revocation-reason credential)
        })
    )
)

(define-public (update-contract-owner (new-owner principal))
    (let
        (
            (caller tx-sender)
        )
        (asserts! (is-eq caller (var-get contract-owner)) ERR_UNAUTHORIZED)
        (var-set contract-owner new-owner)
        (ok new-owner)
    )
)
