;; Legal Document Timestamping Smart Contract
;; Provides immutable proof of document existence and ownership

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-hash (err u104))
(define-constant err-expired (err u105))
(define-constant err-not-verified (err u106))
(define-constant err-contract-paused (err u107))
(define-constant err-self-access (err u108))
(define-constant err-self-transfer (err u109))
(define-constant err-invalid-input (err u110))
(define-constant err-invalid-fee (err u111))

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var total-documents uint u0)
(define-data-var registration-fee uint u1000000)

;; Data Maps
(define-map documents
  { doc-hash: (buff 32) }
  {
    owner: principal,
    timestamp: uint,
    block-height: uint,
    description: (string-ascii 256),
    verified: bool,
    expiry: (optional uint),
    metadata: (string-ascii 512)
  }
)

(define-map document-access
  { doc-hash: (buff 32), accessor: principal }
  { granted: bool, granted-at: uint }
)

(define-map user-documents
  { user: principal, index: uint }
  { doc-hash: (buff 32) }
)

(define-map user-doc-count
  { user: principal }
  { count: uint }
)

(define-map verification-requests
  { doc-hash: (buff 32) }
  { requester: principal, requested-at: uint, status: (string-ascii 20) }
)

;; Read-only functions
(define-read-only (get-document (doc-hash (buff 32)))
  (ok (map-get? documents { doc-hash: doc-hash }))
)

(define-read-only (get-document-owner (doc-hash (buff 32)))
  (match (map-get? documents { doc-hash: doc-hash })
    doc (ok (get owner doc))
    err-not-found
  )
)

(define-read-only (verify-document (doc-hash (buff 32)))
  (match (map-get? documents { doc-hash: doc-hash })
    doc (ok {
      exists: true,
      owner: (get owner doc),
      timestamp: (get timestamp doc),
      verified: (get verified doc),
      block-height: (get block-height doc)
    })
    (ok { exists: false, owner: contract-owner, timestamp: u0, verified: false, block-height: u0 })
  )
)

(define-read-only (has-access (doc-hash (buff 32)) (accessor principal))
  (default-to false 
    (get granted (map-get? document-access { doc-hash: doc-hash, accessor: accessor }))
  )
)

(define-read-only (get-user-document-count (user principal))
  (default-to u0 
    (get count (map-get? user-doc-count { user: user }))
  )
)

(define-read-only (get-user-document-by-index (user principal) (index uint))
  (ok (map-get? user-documents { user: user, index: index }))
)

(define-read-only (is-document-expired (doc-hash (buff 32)))
  (match (map-get? documents { doc-hash: doc-hash })
    doc (match (get expiry doc)
      expiry-time (ok (> block-height expiry-time))
      (ok false)
    )
    err-not-found
  )
)

(define-read-only (get-contract-info)
  (ok {
    paused: (var-get contract-paused),
    total-documents: (var-get total-documents),
    registration-fee: (var-get registration-fee),
    owner: contract-owner
  })
)

(define-read-only (get-registration-fee)
  (ok (var-get registration-fee))
)

;; Private functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-private (validate-hash (doc-hash (buff 32)))
  (is-eq (len doc-hash) u32)
)

(define-private (validate-description (description (string-ascii 256)))
  (and (>= (len description) u1) (<= (len description) u256))
)

(define-private (validate-metadata (metadata (string-ascii 512)))
  (<= (len metadata) u512)
)

(define-private (validate-expiry (expiry-blocks (optional uint)))
  (match expiry-blocks
    blocks (and (> blocks u0) (< blocks u1000000))
    true
  )
)

(define-private (validate-fee (fee uint))
  (and (>= fee u0) (<= fee u100000000))
)

;; Public functions
(define-public (register-document 
  (doc-hash (buff 32))
  (description (string-ascii 256))
  (metadata (string-ascii 512))
  (expiry-blocks (optional uint))
)
  (let
    (
      (user-count (get-user-document-count tx-sender))
      (validated-hash (validate-hash doc-hash))
      (validated-desc (validate-description description))
      (validated-meta (validate-metadata metadata))
      (validated-expiry (validate-expiry expiry-blocks))
      (expiry-height (match expiry-blocks
        blocks (some (+ block-height blocks))
        none
      ))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! validated-hash err-invalid-hash)
    (asserts! validated-desc err-invalid-input)
    (asserts! validated-meta err-invalid-input)
    (asserts! validated-expiry err-invalid-input)
    (asserts! (is-none (map-get? documents { doc-hash: doc-hash })) err-already-exists)
    
    (try! (stx-transfer? (var-get registration-fee) tx-sender contract-owner))
    
    (map-set documents
      { doc-hash: doc-hash }
      {
        owner: tx-sender,
        timestamp: block-height,
        block-height: block-height,
        description: description,
        verified: false,
        expiry: expiry-height,
        metadata: metadata
      }
    )
    
    (map-set user-documents
      { user: tx-sender, index: user-count }
      { doc-hash: doc-hash }
    )
    
    (map-set user-doc-count
      { user: tx-sender }
      { count: (+ user-count u1) }
    )
    
    (var-set total-documents (+ (var-get total-documents) u1))
    
    (ok doc-hash)
  )
)

(define-public (grant-access (doc-hash (buff 32)) (accessor principal))
  (let 
    (
      (doc (unwrap! (map-get? documents { doc-hash: doc-hash }) err-not-found))
      (validated-hash (validate-hash doc-hash))
    )
    (asserts! validated-hash err-invalid-hash)
    (asserts! (is-eq tx-sender (get owner doc)) err-unauthorized)
    (asserts! (not (is-eq tx-sender accessor)) err-self-access)
    
    (ok (map-set document-access
      { doc-hash: doc-hash, accessor: accessor }
      { granted: true, granted-at: block-height }
    ))
  )
)

(define-public (revoke-access (doc-hash (buff 32)) (accessor principal))
  (let 
    (
      (doc (unwrap! (map-get? documents { doc-hash: doc-hash }) err-not-found))
      (validated-hash (validate-hash doc-hash))
    )
    (asserts! validated-hash err-invalid-hash)
    (asserts! (is-eq tx-sender (get owner doc)) err-unauthorized)
    
    (ok (map-delete document-access { doc-hash: doc-hash, accessor: accessor }))
  )
)

(define-public (verify-document-status (doc-hash (buff 32)))
  (let 
    (
      (doc (unwrap! (map-get? documents { doc-hash: doc-hash }) err-not-found))
      (validated-hash (validate-hash doc-hash))
    )
    (asserts! validated-hash err-invalid-hash)
    (asserts! (is-contract-owner) err-owner-only)
    
    (ok (map-set documents
      { doc-hash: doc-hash }
      (merge doc { verified: true })
    ))
  )
)

(define-public (request-verification (doc-hash (buff 32)))
  (let 
    (
      (doc (unwrap! (map-get? documents { doc-hash: doc-hash }) err-not-found))
      (validated-hash (validate-hash doc-hash))
    )
    (asserts! validated-hash err-invalid-hash)
    (asserts! (is-eq tx-sender (get owner doc)) err-unauthorized)
    
    (ok (map-set verification-requests
      { doc-hash: doc-hash }
      { requester: tx-sender, requested-at: block-height, status: "pending" }
    ))
  )
)

(define-public (update-metadata (doc-hash (buff 32)) (new-metadata (string-ascii 512)))
  (let 
    (
      (doc (unwrap! (map-get? documents { doc-hash: doc-hash }) err-not-found))
      (validated-hash (validate-hash doc-hash))
      (validated-meta (validate-metadata new-metadata))
    )
    (asserts! validated-hash err-invalid-hash)
    (asserts! validated-meta err-invalid-input)
    (asserts! (is-eq tx-sender (get owner doc)) err-unauthorized)
    
    (ok (map-set documents
      { doc-hash: doc-hash }
      (merge doc { metadata: new-metadata })
    ))
  )
)

(define-public (transfer-ownership (doc-hash (buff 32)) (new-owner principal))
  (let 
    (
      (doc (unwrap! (map-get? documents { doc-hash: doc-hash }) err-not-found))
      (validated-hash (validate-hash doc-hash))
    )
    (asserts! validated-hash err-invalid-hash)
    (asserts! (is-eq tx-sender (get owner doc)) err-unauthorized)
    (asserts! (not (is-eq tx-sender new-owner)) err-self-transfer)
    
    (ok (map-set documents
      { doc-hash: doc-hash }
      (merge doc { owner: new-owner })
    ))
  )
)

;; Admin functions
(define-public (set-registration-fee (new-fee uint))
  (let
    (
      (validated-fee (validate-fee new-fee))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! validated-fee err-invalid-fee)
    (ok (var-set registration-fee new-fee))
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (var-set contract-paused (not (var-get contract-paused))))
  )
)

(define-public (emergency-withdraw (amount uint) (recipient principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (as-contract (stx-transfer? amount tx-sender recipient))
  )
)