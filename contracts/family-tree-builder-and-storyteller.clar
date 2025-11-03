;; Family Tree Builder and Storyteller Smart Contract
;; Constructs comprehensive family trees with verified relationships and generates family history narratives

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-data (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-invalid-relationship (err u205))
(define-constant err-max-limit-reached (err u206))

;; Data Variables
(define-data-var person-counter uint u0)
(define-data-var relationship-counter uint u0)
(define-data-var tree-counter uint u0)
(define-data-var narrative-counter uint u0)
(define-data-var dna-match-counter uint u0)

;; Relationship types
(define-constant rel-parent u1)
(define-constant rel-child u2)
(define-constant rel-sibling u3)
(define-constant rel-spouse u4)
(define-constant rel-grandparent u5)
(define-constant rel-grandchild u6)
(define-constant rel-aunt-uncle u7)
(define-constant rel-niece-nephew u8)
(define-constant rel-cousin u9)

;; Verification status
(define-constant verify-unverified u1)
(define-constant verify-pending u2)
(define-constant verify-verified u3)
(define-constant verify-disputed u4)

;; Data Maps
(define-map persons
    { person-id: uint }
    {
        full-name: (string-ascii 100),
        birth-year: uint,
        birth-location: (string-ascii 100),
        death-year: uint,
        death-location: (string-ascii 100),
        gender: (string-ascii 10),
        occupation: (string-ascii 50),
        created-by: principal,
        verification-status: uint,
        dna-verified: bool,
        timestamp: uint
    }
)

(define-map relationships
    { relationship-id: uint }
    {
        person-id-1: uint,
        person-id-2: uint,
        relationship-type: uint,
        confidence-level: uint,
        evidence-count: uint,
        verification-status: uint,
        verified-by: (optional principal),
        timestamp: uint
    }
)

(define-map family-trees
    { tree-id: uint }
    {
        tree-name: (string-ascii 100),
        root-person-id: uint,
        owner: principal,
        total-persons: uint,
        total-relationships: uint,
        generations: uint,
        created-at: uint,
        last-updated: uint
    }
)

(define-map tree-members
    { tree-id: uint, person-id: uint }
    {
        generation-level: uint,
        branch: (string-ascii 50),
        added-by: principal,
        added-at: uint
    }
)

(define-map family-narratives
    { narrative-id: uint }
    {
        tree-id: uint,
        person-id: uint,
        narrative-title: (string-ascii 100),
        narrative-content: (string-utf8 500),
        historical-context: (string-utf8 300),
        time-period: (string-ascii 50),
        author: principal,
        timestamp: uint
    }
)

(define-map dna-matches
    { match-id: uint }
    {
        person-id-1: uint,
        person-id-2: uint,
        shared-dna-percentage: uint,
        predicted-relationship: (string-ascii 50),
        confidence-score: uint,
        verified: bool,
        timestamp: uint
    }
)

(define-map research-opportunities
    { tree-id: uint, opportunity-id: uint }
    {
        target-person-id: uint,
        opportunity-type: (string-ascii 50),
        description: (string-utf8 200),
        priority: uint,
        suggested-sources: (string-utf8 200),
        created-at: uint
    }
)

;; Private Functions
(define-private (validate-year (year uint))
    (and (>= year u1500) (<= year u2025))
)

(define-private (validate-confidence (score uint))
    (<= score u100)
)

(define-private (is-valid-relationship-type (rel-type uint))
    (and (>= rel-type u1) (<= rel-type u9))
)

(define-private (is-valid-verification-status (status uint))
    (and (>= status u1) (<= status u4))
)

(define-private (calculate-generation-distance (gen1 uint) (gen2 uint))
    (if (>= gen1 gen2)
        (- gen1 gen2)
        (- gen2 gen1)
    )
)

;; Public Functions

;; Create a new person
(define-public (create-person
    (full-name (string-ascii 100))
    (birth-year uint)
    (birth-location (string-ascii 100))
    (death-year uint)
    (death-location (string-ascii 100))
    (gender (string-ascii 10))
    (occupation (string-ascii 50)))
    (let
        (
            (person-id (+ (var-get person-counter) u1))
        )
        (asserts! (validate-year birth-year) err-invalid-data)
        (asserts! (or (is-eq death-year u0) (validate-year death-year)) err-invalid-data)
        (asserts! (or (is-eq death-year u0) (>= death-year birth-year)) err-invalid-data)
        
        (map-set persons
            { person-id: person-id }
            {
                full-name: full-name,
                birth-year: birth-year,
                birth-location: birth-location,
                death-year: death-year,
                death-location: death-location,
                gender: gender,
                occupation: occupation,
                created-by: tx-sender,
                verification-status: verify-unverified,
                dna-verified: false,
                timestamp: stacks-block-height
            }
        )
        
        (var-set person-counter person-id)
        (ok person-id)
    )
)

;; Create a family tree
(define-public (create-family-tree
    (tree-name (string-ascii 100))
    (root-person-id uint))
    (let
        (
            (tree-id (+ (var-get tree-counter) u1))
            (person (unwrap! (map-get? persons { person-id: root-person-id }) err-not-found))
        )
        (map-set family-trees
            { tree-id: tree-id }
            {
                tree-name: tree-name,
                root-person-id: root-person-id,
                owner: tx-sender,
                total-persons: u1,
                total-relationships: u0,
                generations: u1,
                created-at: stacks-block-height,
                last-updated: stacks-block-height
            }
        )
        
        (map-set tree-members
            { tree-id: tree-id, person-id: root-person-id }
            {
                generation-level: u0,
                branch: "root",
                added-by: tx-sender,
                added-at: stacks-block-height
            }
        )
        
        (var-set tree-counter tree-id)
        (ok tree-id)
    )
)

;; Add person to family tree
(define-public (add-person-to-tree
    (tree-id uint)
    (person-id uint)
    (generation-level uint)
    (branch (string-ascii 50)))
    (let
        (
            (tree (unwrap! (map-get? family-trees { tree-id: tree-id }) err-not-found))
            (person (unwrap! (map-get? persons { person-id: person-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner tree)) err-unauthorized)
        (asserts! (is-none (map-get? tree-members { tree-id: tree-id, person-id: person-id })) err-already-exists)
        
        (map-set tree-members
            { tree-id: tree-id, person-id: person-id }
            {
                generation-level: generation-level,
                branch: branch,
                added-by: tx-sender,
                added-at: stacks-block-height
            }
        )
        
        (map-set family-trees
            { tree-id: tree-id }
            (merge tree {
                total-persons: (+ (get total-persons tree) u1),
                generations: (if (> generation-level (get generations tree))
                    generation-level
                    (get generations tree)),
                last-updated: stacks-block-height
            })
        )
        
        (ok true)
    )
)

;; Create relationship between two persons
(define-public (create-relationship
    (person-id-1 uint)
    (person-id-2 uint)
    (relationship-type uint)
    (confidence-level uint)
    (evidence-count uint))
    (let
        (
            (relationship-id (+ (var-get relationship-counter) u1))
            (person-1 (unwrap! (map-get? persons { person-id: person-id-1 }) err-not-found))
            (person-2 (unwrap! (map-get? persons { person-id: person-id-2 }) err-not-found))
        )
        (asserts! (is-valid-relationship-type relationship-type) err-invalid-relationship)
        (asserts! (validate-confidence confidence-level) err-invalid-data)
        (asserts! (not (is-eq person-id-1 person-id-2)) err-invalid-data)
        
        (map-set relationships
            { relationship-id: relationship-id }
            {
                person-id-1: person-id-1,
                person-id-2: person-id-2,
                relationship-type: relationship-type,
                confidence-level: confidence-level,
                evidence-count: evidence-count,
                verification-status: verify-unverified,
                verified-by: none,
                timestamp: stacks-block-height
            }
        )
        
        (var-set relationship-counter relationship-id)
        (ok relationship-id)
    )
)

;; Verify relationship
(define-public (verify-relationship (relationship-id uint))
    (let
        (
            (relationship (unwrap! (map-get? relationships { relationship-id: relationship-id }) err-not-found))
        )
        (map-set relationships
            { relationship-id: relationship-id }
            (merge relationship {
                verification-status: verify-verified,
                verified-by: (some tx-sender)
            })
        )
        
        (ok true)
    )
)

;; Add DNA match
(define-public (add-dna-match
    (person-id-1 uint)
    (person-id-2 uint)
    (shared-dna-percentage uint)
    (predicted-relationship (string-ascii 50))
    (confidence-score uint))
    (let
        (
            (match-id (+ (var-get dna-match-counter) u1))
            (person-1 (unwrap! (map-get? persons { person-id: person-id-1 }) err-not-found))
            (person-2 (unwrap! (map-get? persons { person-id: person-id-2 }) err-not-found))
        )
        (asserts! (<= shared-dna-percentage u100) err-invalid-data)
        (asserts! (validate-confidence confidence-score) err-invalid-data)
        
        (map-set dna-matches
            { match-id: match-id }
            {
                person-id-1: person-id-1,
                person-id-2: person-id-2,
                shared-dna-percentage: shared-dna-percentage,
                predicted-relationship: predicted-relationship,
                confidence-score: confidence-score,
                verified: false,
                timestamp: stacks-block-height
            }
        )
        
        (var-set dna-match-counter match-id)
        (ok match-id)
    )
)

;; Create family narrative
(define-public (create-narrative
    (tree-id uint)
    (person-id uint)
    (narrative-title (string-ascii 100))
    (narrative-content (string-utf8 500))
    (historical-context (string-utf8 300))
    (time-period (string-ascii 50)))
    (let
        (
            (narrative-id (+ (var-get narrative-counter) u1))
            (tree (unwrap! (map-get? family-trees { tree-id: tree-id }) err-not-found))
            (person (unwrap! (map-get? persons { person-id: person-id }) err-not-found))
        )
        (map-set family-narratives
            { narrative-id: narrative-id }
            {
                tree-id: tree-id,
                person-id: person-id,
                narrative-title: narrative-title,
                narrative-content: narrative-content,
                historical-context: historical-context,
                time-period: time-period,
                author: tx-sender,
                timestamp: stacks-block-height
            }
        )
        
        (var-set narrative-counter narrative-id)
        (ok narrative-id)
    )
)

;; Add research opportunity
(define-public (add-research-opportunity
    (tree-id uint)
    (opportunity-id uint)
    (target-person-id uint)
    (opportunity-type (string-ascii 50))
    (description (string-utf8 200))
    (priority uint)
    (suggested-sources (string-utf8 200)))
    (let
        (
            (tree (unwrap! (map-get? family-trees { tree-id: tree-id }) err-not-found))
            (person (unwrap! (map-get? persons { person-id: target-person-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get owner tree)) err-unauthorized)
        (asserts! (<= priority u10) err-invalid-data)
        
        (map-set research-opportunities
            { tree-id: tree-id, opportunity-id: opportunity-id }
            {
                target-person-id: target-person-id,
                opportunity-type: opportunity-type,
                description: description,
                priority: priority,
                suggested-sources: suggested-sources,
                created-at: stacks-block-height
            }
        )
        
        (ok true)
    )
)

;; Update person verification status
(define-public (update-person-verification (person-id uint) (new-status uint))
    (let
        (
            (person (unwrap! (map-get? persons { person-id: person-id }) err-not-found))
        )
        (asserts! (is-valid-verification-status new-status) err-invalid-data)
        
        (map-set persons
            { person-id: person-id }
            (merge person { verification-status: new-status })
        )
        
        (ok true)
    )
)

;; Mark person as DNA verified
(define-public (mark-dna-verified (person-id uint))
    (let
        (
            (person (unwrap! (map-get? persons { person-id: person-id }) err-not-found))
        )
        (map-set persons
            { person-id: person-id }
            (merge person { dna-verified: true })
        )
        
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-person (person-id uint))
    (ok (map-get? persons { person-id: person-id }))
)

(define-read-only (get-relationship (relationship-id uint))
    (ok (map-get? relationships { relationship-id: relationship-id }))
)

(define-read-only (get-family-tree (tree-id uint))
    (ok (map-get? family-trees { tree-id: tree-id }))
)

(define-read-only (get-tree-member (tree-id uint) (person-id uint))
    (ok (map-get? tree-members { tree-id: tree-id, person-id: person-id }))
)

(define-read-only (get-narrative (narrative-id uint))
    (ok (map-get? family-narratives { narrative-id: narrative-id }))
)

(define-read-only (get-dna-match (match-id uint))
    (ok (map-get? dna-matches { match-id: match-id }))
)

(define-read-only (get-research-opportunity (tree-id uint) (opportunity-id uint))
    (ok (map-get? research-opportunities { tree-id: tree-id, opportunity-id: opportunity-id }))
)

(define-read-only (get-person-count)
    (ok (var-get person-counter))
)

(define-read-only (get-relationship-count)
    (ok (var-get relationship-counter))
)

(define-read-only (get-tree-count)
    (ok (var-get tree-counter))
)

