(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_INPUT (err u103))
(define-constant ERR_ALREADY_REVOKED (err u104))

(define-constant ERR_DELEGATION_NOT_FOUND (err u105))
(define-constant ERR_DELEGATION_EXPIRED (err u106))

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


(define-data-var analytics-enabled bool true)

(define-map institution-metrics principal {
    total-issued: uint,
    total-revoked: uint,
    first-credential-block: uint,
    last-activity-block: uint
})

(define-map global-analytics uint {
    total-institutions: uint,
    total-credentials: uint,
    total-revocations: uint,
    most-active-block: uint
})

(define-read-only (get-institution-analytics (institution principal))
    (let
        (
            (metrics (default-to {
                total-issued: u0,
                total-revoked: u0,
                first-credential-block: u0,
                last-activity-block: u0
            } (map-get? institution-metrics institution)))
        )
        (ok {
            total-issued: (get total-issued metrics),
            total-revoked: (get total-revoked metrics),
            revocation-rate: (if (> (get total-issued metrics) u0)
                (/ (* (get total-revoked metrics) u100) (get total-issued metrics))
                u0
            ),
            active-credentials: (- (get total-issued metrics) (get total-revoked metrics)),
            first-credential-block: (get first-credential-block metrics),
            last-activity-block: (get last-activity-block metrics)
        })
    )
)

(define-read-only (get-global-analytics)
    (let
        (
            (analytics (default-to {
                total-institutions: u0,
                total-credentials: u0,
                total-revocations: u0,
                most-active-block: u0
            } (map-get? global-analytics u1)))
        )
        (ok {
            total-institutions: (get total-institutions analytics),
            total-credentials: (get total-credentials analytics),
            total-revocations: (get total-revocations analytics),
            global-revocation-rate: (if (> (get total-credentials analytics) u0)
                (/ (* (get total-revocations analytics) u100) (get total-credentials analytics))
                u0
            ),
            active-credentials: (- (get total-credentials analytics) (get total-revocations analytics)),
            most-active-block: (get most-active-block analytics)
        })
    )
)

(define-read-only (get-credential-trends (start-block uint) (end-block uint))
    (let
        (
            (block-range (- end-block start-block))
        )
        (asserts! (<= start-block end-block) ERR_INVALID_INPUT)
        (asserts! (<= block-range u10000) ERR_INVALID_INPUT)
        (ok {
            block-range: block-range,
            start-block: start-block,
            end-block: end-block,
            trend-available: true
        })
    )
)

(define-private (update-institution-metrics (institution principal) (is-revocation bool))
    (let
        (
            (current-metrics (default-to {
                total-issued: u0,
                total-revoked: u0,
                first-credential-block: stacks-block-height,
                last-activity-block: stacks-block-height
            } (map-get? institution-metrics institution)))
        )
        (map-set institution-metrics institution {
            total-issued: (if is-revocation (get total-issued current-metrics) (+ (get total-issued current-metrics) u1)),
            total-revoked: (if is-revocation (+ (get total-revoked current-metrics) u1) (get total-revoked current-metrics)),
            first-credential-block: (get first-credential-block current-metrics),
            last-activity-block: stacks-block-height
        })
    )
)


(define-map delegations 
    { institution: principal, delegate: principal }
    { 
        granted-at: uint,
        expires-at: uint,
        can-verify: bool,
        can-view-metrics: bool,
        active: bool
    }
)

(define-map institution-delegates principal (list 100 principal))

(define-read-only (get-delegation-info (institution principal) (delegate principal))
    (map-get? delegations { institution: institution, delegate: delegate })
)

(define-read-only (is-active-delegate (institution principal) (delegate principal))
    (match (map-get? delegations { institution: institution, delegate: delegate })
        delegation-info 
            (and 
                (get active delegation-info)
                (<= stacks-block-height (get expires-at delegation-info))
            )
        false
    )
)

(define-read-only (get-institution-delegates-list (institution principal))
    (default-to (list) (map-get? institution-delegates institution))
)

(define-public (grant-delegation 
    (delegate principal) 
    (duration-blocks uint)
    (can-verify bool)
    (can-view-metrics bool))
    (let
        (
            (caller tx-sender)
            (current-block stacks-block-height)
            (expires-at (+ current-block duration-blocks))
            (existing-delegates (get-institution-delegates-list caller))
        )
        (asserts! (is-institution caller) ERR_UNAUTHORIZED)
        (asserts! (> duration-blocks u0) ERR_INVALID_INPUT)
        (asserts! (<= duration-blocks u52560) ERR_INVALID_INPUT)
        
        (map-set delegations 
            { institution: caller, delegate: delegate }
            {
                granted-at: current-block,
                expires-at: expires-at,
                can-verify: can-verify,
                can-view-metrics: can-view-metrics,
                active: true
            }
        )
        
        (map-set institution-delegates caller
            (unwrap-panic (as-max-len? (append existing-delegates delegate) u100))
        )
        
        (ok { delegate: delegate, expires-at: expires-at })
    )
)

(define-public (revoke-delegation (delegate principal))
    (let
        (
            (caller tx-sender)
            (delegation-key { institution: caller, delegate: delegate })
            (delegation (unwrap! (map-get? delegations delegation-key) ERR_DELEGATION_NOT_FOUND))
        )
        (asserts! (is-institution caller) ERR_UNAUTHORIZED)
        
        (map-set delegations delegation-key (merge delegation { active: false }))
        (ok delegate)
    )
)


(define-constant ERR_CREDENTIAL_EXPIRED (err u107))

(define-map credential-expirations (string-ascii 64) {
    expires-at: uint,
    renewable: bool,
    renewal-count: uint,
    last-renewed-at: (optional uint)
})

(define-map renewal-requests {
    credential-id: (string-ascii 64),
    requester: (string-ascii 64)
} {
    requested-at: uint,
    status: (string-ascii 20)
})

(define-read-only (get-expiration-info (credential-id (string-ascii 64)))
    (map-get? credential-expirations credential-id)
)

(define-read-only (is-credential-expired (credential-id (string-ascii 64)))
    (match (map-get? credential-expirations credential-id)
        expiration-data (> stacks-block-height (get expires-at expiration-data))
        false
    )
)

(define-read-only (get-renewal-status (credential-id (string-ascii 64)) (requester (string-ascii 64)))
    (map-get? renewal-requests { credential-id: credential-id, requester: requester })
)

(define-public (issue-credential-with-expiry 
    (credential-id (string-ascii 64))
    (holder (string-ascii 64))
    (expiry-blocks uint)
    (renewable bool))
    (let
        (
            (caller tx-sender)
            (current-block stacks-block-height)
            (expires-at (+ current-block expiry-blocks))
        )
        (asserts! (is-institution caller) ERR_UNAUTHORIZED)
        (asserts! (> (len credential-id) u0) ERR_INVALID_INPUT)
        (asserts! (> expiry-blocks u0) ERR_INVALID_INPUT)
        
        (try! (issue-credential credential-id holder))
        
        (map-set credential-expirations credential-id {
            expires-at: expires-at,
            renewable: renewable,
            renewal-count: u0,
            last-renewed-at: none
        })
        
        (ok credential-id)
    )
)

(define-public (renew-credential (credential-id (string-ascii 64)) (extension-blocks uint))
    (let
        (
            (caller tx-sender)
            (current-block stacks-block-height)
            (credential (unwrap! (map-get? credentials credential-id) ERR_NOT_FOUND))
            (expiry-data (unwrap! (map-get? credential-expirations credential-id) ERR_NOT_FOUND))
        )
        (asserts! (is-eq caller (get issuer credential)) ERR_UNAUTHORIZED)
        (asserts! (get renewable expiry-data) ERR_UNAUTHORIZED)
        (asserts! (> extension-blocks u0) ERR_INVALID_INPUT)
        
        (map-set credential-expirations credential-id {
            expires-at: (+ current-block extension-blocks),
            renewable: (get renewable expiry-data),
            renewal-count: (+ (get renewal-count expiry-data) u1),
            last-renewed-at: (some current-block)
        })
        
        (ok credential-id)
    )
)