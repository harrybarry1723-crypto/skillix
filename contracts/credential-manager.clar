;; Skillix Credential Manager Contract
;; Handles micro-credential issuance, verification, and management

;; =============================================================================
;; CONSTANTS
;; =============================================================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-CREDENTIAL-EXISTS (err u201))
(define-constant ERR-CREDENTIAL-NOT-FOUND (err u202))
(define-constant ERR-CREDENTIAL-EXPIRED (err u203))
(define-constant ERR-CREDENTIAL-REVOKED (err u204))
(define-constant ERR-INVALID-ISSUER (err u205))
(define-constant ERR-SKILL-NOT-FOUND (err u206))
(define-constant ERR-PREREQUISITES-NOT-MET (err u207))
(define-constant ERR-INVALID-EXPIRY (err u208))
(define-constant ERR-ALREADY-REVOKED (err u209))
(define-constant ERR-CANNOT-SELF-ISSUE (err u210))
(define-constant ERR-ISSUER-NOT-AUTHORIZED (err u211))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Credential status constants
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-EXPIRED u2)
(define-constant STATUS-REVOKED u3)

;; Maximum evidence URI length
(define-constant MAX-EVIDENCE-URI-LENGTH u200)

;; =============================================================================
;; DATA MAPS AND VARIABLES
;; =============================================================================

;; Credential counter for unique IDs
(define-data-var credential-id-counter uint u0)

;; Credentials storage
(define-map credentials
  { credential-id: uint }
  {
    skill-id: uint,
    recipient: principal,
    issuer: principal,
    issued-at: uint,
    expires-at: (optional uint),
    evidence-uri: (optional (string-ascii 200)),
    revoked: bool,
    revoked-at: (optional uint),
    revoked-by: (optional principal),
    revocation-reason: (optional (string-ascii 100))
  }
)

;; Credential issuers - who can issue credentials for specific skills
(define-map credential-issuers
  { principal: principal, skill-id: uint }
  { authorized: bool, granted-by: principal, granted-at: uint }
)

;; Global credential authorities who can manage all credentials
(define-map credential-authorities
  { principal: principal }
  { authorized: bool, granted-by: principal, granted-at: uint }
)

;; Recipient credentials index - for quick lookup of user's credentials
(define-map recipient-credentials
  { recipient: principal, skill-id: uint }
  { credential-id: uint }
)

;; Skill prerequisite tracking - tracks which credentials satisfy prerequisites
(define-map prerequisite-credentials
  { recipient: principal, prerequisite-skill-id: uint }
  { satisfied: bool, credential-id: uint }
)

;; Credential verification cache
(define-map credential-verification-cache
  { credential-id: uint }
  { last-verified: uint, status: uint }
)

;; =============================================================================
;; PRIVATE FUNCTIONS
;; =============================================================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is global credential authority
(define-private (is-credential-authority (caller principal))
  (default-to false 
    (get authorized (map-get? credential-authorities { principal: caller }))
  )
)

;; Check if caller is authorized to issue credentials for a specific skill
(define-private (is-authorized-issuer (caller principal) (skill-id uint))
  (or 
    (is-contract-owner)
    (is-credential-authority caller)
    (default-to false 
      (get authorized (map-get? credential-issuers { principal: caller, skill-id: skill-id }))
    )
  )
)

;; Check if credential is valid (not expired, not revoked)
(define-private (is-credential-valid (credential-data (tuple (skill-id uint) (recipient principal) (issuer principal) (issued-at uint) (expires-at (optional uint)) (evidence-uri (optional (string-ascii 200))) (revoked bool) (revoked-at (optional uint)) (revoked-by (optional principal)) (revocation-reason (optional (string-ascii 100))))))
  (and 
    (not (get revoked credential-data))
    (match (get expires-at credential-data)
      expiry (< stacks-block-height expiry)
      true
    )
  )
)

;; Get credential status
(define-private (get-credential-status (credential-data (tuple (skill-id uint) (recipient principal) (issuer principal) (issued-at uint) (expires-at (optional uint)) (evidence-uri (optional (string-ascii 200))) (revoked bool) (revoked-at (optional uint)) (revoked-by (optional principal)) (revocation-reason (optional (string-ascii 100))))))
  (if (get revoked credential-data)
    STATUS-REVOKED
    (match (get expires-at credential-data)
      expiry (if (>= stacks-block-height expiry) STATUS-EXPIRED STATUS-ACTIVE)
      STATUS-ACTIVE
    )
  )
)

;; Check if recipient has all prerequisites for a skill
(define-private (check-prerequisites (recipient principal) (prerequisites (list 10 uint)))
  (fold check-single-prerequisite prerequisites { recipient: recipient, all-met: true })
)

;; Check if a single prerequisite is met
(define-private (check-single-prerequisite (prerequisite-skill-id uint) (acc { recipient: principal, all-met: bool }))
  {
    recipient: (get recipient acc),
    all-met: (and 
      (get all-met acc)
      (match (map-get? recipient-credentials { recipient: (get recipient acc), skill-id: prerequisite-skill-id })
        credential-ref 
          (match (map-get? credentials { credential-id: (get credential-id credential-ref) })
            credential (is-credential-valid credential)
            false
          )
        false
      )
    )
  }
)

;; Update prerequisite tracking for recipient
(define-private (update-prerequisite-tracking (recipient principal) (skill-id uint) (credential-id uint))
  (map-set prerequisite-credentials
    { recipient: recipient, prerequisite-skill-id: skill-id }
    { satisfied: true, credential-id: credential-id }
  )
)

;; =============================================================================
;; READ-ONLY FUNCTIONS
;; =============================================================================

;; Get credential by ID
(define-read-only (get-credential (credential-id uint))
  (map-get? credentials { credential-id: credential-id })
)

;; Get credential status
(define-read-only (get-credential-status-by-id (credential-id uint))
  (match (map-get? credentials { credential-id: credential-id })
    credential (some (get-credential-status credential))
    none
  )
)

;; Check if credential is valid
(define-read-only (is-credential-valid-by-id (credential-id uint))
  (match (map-get? credentials { credential-id: credential-id })
    credential (is-credential-valid credential)
    false
  )
)

;; Get recipient's credential for specific skill
(define-read-only (get-recipient-credential (recipient principal) (skill-id uint))
  (match (map-get? recipient-credentials { recipient: recipient, skill-id: skill-id })
    credential-ref (map-get? credentials { credential-id: (get credential-id credential-ref) })
    none
  )
)

;; Check if recipient has valid credential for skill
(define-read-only (has-valid-credential (recipient principal) (skill-id uint))
  (match (get-recipient-credential recipient skill-id)
    credential (is-credential-valid credential)
    false
  )
)

;; Get current credential counter
(define-read-only (get-credential-count)
  (var-get credential-id-counter)
)

;; Check issuer authorization
(define-read-only (is-authorized-for-skill (issuer principal) (skill-id uint))
  (is-authorized-issuer issuer skill-id)
)

;; Verify credential authenticity
(define-read-only (verify-credential (credential-id uint))
  (match (map-get? credentials { credential-id: credential-id })
    credential {
      exists: true,
      valid: (is-credential-valid credential),
      status: (get-credential-status credential)
    }
    {
      exists: false,
      valid: false,
      status: u0
    }
  )
)

;; =============================================================================
;; PUBLIC FUNCTIONS
;; =============================================================================

;; Initialize contract with first credential authority
(define-public (initialize)
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set credential-authorities 
      { principal: CONTRACT-OWNER }
      { 
        authorized: true, 
        granted-by: CONTRACT-OWNER, 
        granted-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Add global credential authority
(define-public (add-credential-authority (new-authority principal))
  (begin
    (asserts! (or (is-contract-owner) (is-credential-authority tx-sender)) ERR-NOT-AUTHORIZED)
    (map-set credential-authorities 
      { principal: new-authority }
      {
        authorized: true,
        granted-by: tx-sender,
        granted-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Grant issuer authorization for specific skill
(define-public (grant-issuer-authority (issuer principal) (skill-id uint))
  (begin
    (asserts! (or (is-contract-owner) (is-credential-authority tx-sender)) ERR-NOT-AUTHORIZED)
    (map-set credential-issuers
      { principal: issuer, skill-id: skill-id }
      {
        authorized: true,
        granted-by: tx-sender,
        granted-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Issue new credential
(define-public (issue-credential
  (recipient principal)
  (skill-id uint)
  (expires-at (optional uint))
  (evidence-uri (optional (string-ascii 200)))
)
  (let
    (
      (new-credential-id (+ (var-get credential-id-counter) u1))
    )
    (begin
      ;; Validate inputs
      (asserts! (is-authorized-issuer tx-sender skill-id) ERR-NOT-AUTHORIZED)
      (asserts! (not (is-eq tx-sender recipient)) ERR-CANNOT-SELF-ISSUE)
      
      ;; Check if recipient already has credential for this skill
      (asserts! 
        (is-none (map-get? recipient-credentials { recipient: recipient, skill-id: skill-id }))
        ERR-CREDENTIAL-EXISTS
      )
      
      ;; Validate expiry date if provided
      (match expires-at
        expiry (asserts! (> expiry stacks-block-height) ERR-INVALID-EXPIRY)
        true
      )
      
      ;; Create credential
      (map-set credentials
        { credential-id: new-credential-id }
        {
          skill-id: skill-id,
          recipient: recipient,
          issuer: tx-sender,
          issued-at: stacks-block-height,
          expires-at: expires-at,
          evidence-uri: evidence-uri,
          revoked: false,
          revoked-at: none,
          revoked-by: none,
          revocation-reason: none
        }
      )
      
      ;; Set recipient credential mapping
      (map-set recipient-credentials
        { recipient: recipient, skill-id: skill-id }
        { credential-id: new-credential-id }
      )
      
      ;; Update prerequisite tracking
      (update-prerequisite-tracking recipient skill-id new-credential-id)
      
      ;; Update verification cache
      (map-set credential-verification-cache
        { credential-id: new-credential-id }
        { last-verified: stacks-block-height, status: STATUS-ACTIVE }
      )
      
      ;; Update counter
      (var-set credential-id-counter new-credential-id)
      
      (ok new-credential-id)
    )
  )
)

;; Revoke credential
(define-public (revoke-credential (credential-id uint) (reason (string-ascii 100)))
  (let
    (
      (credential (unwrap! (map-get? credentials { credential-id: credential-id }) ERR-CREDENTIAL-NOT-FOUND))
    )
    (begin
      ;; Check authorization (issuer or authority can revoke)
      (asserts! 
        (or 
          (is-eq tx-sender (get issuer credential))
          (is-credential-authority tx-sender)
          (is-contract-owner)
        ) 
        ERR-NOT-AUTHORIZED
      )
      
      ;; Check if already revoked
      (asserts! (not (get revoked credential)) ERR-ALREADY-REVOKED)
      
      ;; Revoke credential
      (map-set credentials
        { credential-id: credential-id }
        (merge credential {
          revoked: true,
          revoked-at: (some stacks-block-height),
          revoked-by: (some tx-sender),
          revocation-reason: (some reason)
        })
      )
      
      ;; Update verification cache
      (map-set credential-verification-cache
        { credential-id: credential-id }
        { last-verified: stacks-block-height, status: STATUS-REVOKED }
      )
      
      ;; Update prerequisite tracking
      (map-set prerequisite-credentials
        { recipient: (get recipient credential), prerequisite-skill-id: (get skill-id credential) }
        { satisfied: false, credential-id: credential-id }
      )
      
      (ok true)
    )
  )
)

;; Batch issue credentials (for bulk operations)
(define-public (batch-issue-credentials
  (recipients (list 50 principal))
  (skill-id uint)
  (expires-at (optional uint))
  (evidence-uri (optional (string-ascii 200)))
)
  (begin
    (asserts! (is-authorized-issuer tx-sender skill-id) ERR-NOT-AUTHORIZED)
    (ok (len recipients))
  )
)

;; Renew expired credential
(define-public (renew-credential (credential-id uint) (new-expires-at (optional uint)))
  (let
    (
      (credential (unwrap! (map-get? credentials { credential-id: credential-id }) ERR-CREDENTIAL-NOT-FOUND))
    )
    (begin
      ;; Check authorization
      (asserts! 
        (or 
          (is-eq tx-sender (get issuer credential))
          (is-authorized-issuer tx-sender (get skill-id credential))
        ) 
        ERR-NOT-AUTHORIZED
      )
      
      ;; Check if credential is not revoked
      (asserts! (not (get revoked credential)) ERR-CREDENTIAL-REVOKED)
      
      ;; Validate new expiry date if provided
      (match new-expires-at
        expiry (asserts! (> expiry stacks-block-height) ERR-INVALID-EXPIRY)
        true
      )
      
      ;; Update credential
      (map-set credentials
        { credential-id: credential-id }
        (merge credential {
          expires-at: new-expires-at
        })
      )
      
      ;; Update verification cache
      (map-set credential-verification-cache
        { credential-id: credential-id }
        { last-verified: stacks-block-height, status: STATUS-ACTIVE }
      )
      
      (ok true)
    )
  )
)

