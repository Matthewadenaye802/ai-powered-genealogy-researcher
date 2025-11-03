;; Historical Records Analyzer Smart Contract
;; Analyzes historical records, extracts data, and correlates information across databases

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-data (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-status (err u105))

;; Data Variables
(define-data-var record-counter uint u0)
(define-data-var correlation-counter uint u0)
(define-data-var researcher-counter uint u0)
(define-data-var analysis-fee uint u1000000) ;; 1 STX in micro-STX

;; Record status types
(define-constant status-pending u1)
(define-constant status-verified u2)
(define-constant status-disputed u3)
(define-constant status-archived u4)

;; Record types
(define-constant type-birth u1)
(define-constant type-death u2)
(define-constant type-marriage u3)
(define-constant type-census u4)
(define-constant type-immigration u5)

;; Data Maps
(define-map historical-records
    { record-id: uint }
    {
        record-type: uint,
        full-name: (string-ascii 100),
        birth-year: uint,
        death-year: uint,
        location: (string-ascii 100),
        document-hash: (buff 32),
        confidence-score: uint,
        status: uint,
        researcher: principal,
        timestamp: uint
    }
)

(define-map record-correlations
    { correlation-id: uint }
    {
        record-id-1: uint,
        record-id-2: uint,
        relationship-type: (string-ascii 50),
        correlation-strength: uint,
        verified: bool,
        timestamp: uint
    }
)

(define-map researchers
    { researcher: principal }
    {
        researcher-id: uint,
        total-records: uint,
        verified-records: uint,
        reputation-score: uint,
        active: bool
    }
)

(define-map name-variations
    { original-name: (string-ascii 100) }
    {
        variations: (list 10 (string-ascii 100)),
        language-codes: (list 10 (string-ascii 10))
    }
)

(define-map location-migrations
    { person-identifier: (string-ascii 100) }
    {
        locations: (list 20 (string-ascii 100)),
        years: (list 20 uint),
        migration-count: uint
    }
)

;; Private Functions
(define-private (validate-year (year uint))
    (and (>= year u1500) (<= year u2025))
)

(define-private (validate-confidence (score uint))
    (<= score u100)
)

(define-private (calculate-reputation-boost (verified-count uint) (total-count uint))
    (if (> total-count u0)
        (/ (* verified-count u100) total-count)
        u0
    )
)

(define-private (is-valid-status (status uint))
    (or (is-eq status status-pending)
        (or (is-eq status status-verified)
            (or (is-eq status status-disputed)
                (is-eq status status-archived))))
)

;; Public Functions

;; Register a new researcher
(define-public (register-researcher)
    (let
        (
            (researcher-id (+ (var-get researcher-counter) u1))
        )
        (asserts! (is-none (map-get? researchers { researcher: tx-sender })) err-already-exists)
        (map-set researchers
            { researcher: tx-sender }
            {
                researcher-id: researcher-id,
                total-records: u0,
                verified-records: u0,
                reputation-score: u50,
                active: true
            }
        )
        (var-set researcher-counter researcher-id)
        (ok researcher-id)
    )
)

;; Submit a historical record
(define-public (submit-record
    (record-type uint)
    (full-name (string-ascii 100))
    (birth-year uint)
    (death-year uint)
    (location (string-ascii 100))
    (document-hash (buff 32))
    (confidence-score uint))
    (let
        (
            (record-id (+ (var-get record-counter) u1))
            (researcher-data (unwrap! (map-get? researchers { researcher: tx-sender }) err-unauthorized))
        )
        (asserts! (validate-year birth-year) err-invalid-data)
        (asserts! (or (is-eq death-year u0) (validate-year death-year)) err-invalid-data)
        (asserts! (validate-confidence confidence-score) err-invalid-data)
        (asserts! (get active researcher-data) err-unauthorized)
        
        (map-set historical-records
            { record-id: record-id }
            {
                record-type: record-type,
                full-name: full-name,
                birth-year: birth-year,
                death-year: death-year,
                location: location,
                document-hash: document-hash,
                confidence-score: confidence-score,
                status: status-pending,
                researcher: tx-sender,
                timestamp: stacks-block-height
            }
        )
        
        (map-set researchers
            { researcher: tx-sender }
            (merge researcher-data { total-records: (+ (get total-records researcher-data) u1) })
        )
        
        (var-set record-counter record-id)
        (ok record-id)
    )
)

;; Verify a historical record
(define-public (verify-record (record-id uint))
    (let
        (
            (record (unwrap! (map-get? historical-records { record-id: record-id }) err-not-found))
            (researcher-data (unwrap! (map-get? researchers { researcher: (get researcher record) }) err-not-found))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get researcher record))) err-unauthorized)
        
        (map-set historical-records
            { record-id: record-id }
            (merge record { status: status-verified })
        )
        
        (map-set researchers
            { researcher: (get researcher record) }
            (merge researcher-data {
                verified-records: (+ (get verified-records researcher-data) u1),
                reputation-score: (calculate-reputation-boost
                    (+ (get verified-records researcher-data) u1)
                    (get total-records researcher-data)
                )
            })
        )
        
        (ok true)
    )
)

;; Create correlation between two records
(define-public (create-correlation
    (record-id-1 uint)
    (record-id-2 uint)
    (relationship-type (string-ascii 50))
    (correlation-strength uint))
    (let
        (
            (correlation-id (+ (var-get correlation-counter) u1))
            (record-1 (unwrap! (map-get? historical-records { record-id: record-id-1 }) err-not-found))
            (record-2 (unwrap! (map-get? historical-records { record-id: record-id-2 }) err-not-found))
        )
        (asserts! (validate-confidence correlation-strength) err-invalid-data)
        (asserts! (not (is-eq record-id-1 record-id-2)) err-invalid-data)
        
        (map-set record-correlations
            { correlation-id: correlation-id }
            {
                record-id-1: record-id-1,
                record-id-2: record-id-2,
                relationship-type: relationship-type,
                correlation-strength: correlation-strength,
                verified: false,
                timestamp: stacks-block-height
            }
        )
        
        (var-set correlation-counter correlation-id)
        (ok correlation-id)
    )
)

;; Verify a correlation
(define-public (verify-correlation (correlation-id uint))
    (let
        (
            (correlation (unwrap! (map-get? record-correlations { correlation-id: correlation-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set record-correlations
            { correlation-id: correlation-id }
            (merge correlation { verified: true })
        )
        
        (ok true)
    )
)

;; Add name variations for a person
(define-public (add-name-variations
    (original-name (string-ascii 100))
    (variations (list 10 (string-ascii 100)))
    (language-codes (list 10 (string-ascii 10))))
    (begin
        (asserts! (> (len variations) u0) err-invalid-data)
        (asserts! (is-eq (len variations) (len language-codes)) err-invalid-data)
        
        (map-set name-variations
            { original-name: original-name }
            {
                variations: variations,
                language-codes: language-codes
            }
        )
        
        (ok true)
    )
)

;; Track migration patterns
(define-public (track-migration
    (person-identifier (string-ascii 100))
    (locations (list 20 (string-ascii 100)))
    (years (list 20 uint)))
    (begin
        (asserts! (> (len locations) u0) err-invalid-data)
        (asserts! (is-eq (len locations) (len years)) err-invalid-data)
        
        (map-set location-migrations
            { person-identifier: person-identifier }
            {
                locations: locations,
                years: years,
                migration-count: (len locations)
            }
        )
        
        (ok true)
    )
)

;; Update record status
(define-public (update-record-status (record-id uint) (new-status uint))
    (let
        (
            (record (unwrap! (map-get? historical-records { record-id: record-id }) err-not-found))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get researcher record))) err-unauthorized)
        (asserts! (is-valid-status new-status) err-invalid-status)
        
        (map-set historical-records
            { record-id: record-id }
            (merge record { status: new-status })
        )
        
        (ok true)
    )
)

;; Update analysis fee (owner only)
(define-public (set-analysis-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set analysis-fee new-fee)
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-record (record-id uint))
    (ok (map-get? historical-records { record-id: record-id }))
)

(define-read-only (get-correlation (correlation-id uint))
    (ok (map-get? record-correlations { correlation-id: correlation-id }))
)

(define-read-only (get-researcher (researcher principal))
    (ok (map-get? researchers { researcher: researcher }))
)

(define-read-only (get-name-variations (original-name (string-ascii 100)))
    (ok (map-get? name-variations { original-name: original-name }))
)

(define-read-only (get-migration-data (person-identifier (string-ascii 100)))
    (ok (map-get? location-migrations { person-identifier: person-identifier }))
)

(define-read-only (get-record-count)
    (ok (var-get record-counter))
)

(define-read-only (get-correlation-count)
    (ok (var-get correlation-counter))
)

(define-read-only (get-analysis-fee)
    (ok (var-get analysis-fee))
)

