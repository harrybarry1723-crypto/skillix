;; Skillix Skill Registry Contract
;; Manages skill definitions, categories, prerequisites, and authority control

;; =============================================================================
;; CONSTANTS
;; =============================================================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-SKILL-EXISTS (err u101))
(define-constant ERR-SKILL-NOT-FOUND (err u102))
(define-constant ERR-INVALID-DIFFICULTY (err u103))
(define-constant ERR-TOO-MANY-PREREQUISITES (err u104))
(define-constant ERR-PREREQUISITE-NOT-FOUND (err u105))
(define-constant ERR-CIRCULAR-PREREQUISITE (err u106))
(define-constant ERR-INVALID-CATEGORY (err u107))
(define-constant ERR-CATEGORY-EXISTS (err u108))
(define-constant ERR-CATEGORY-NOT-FOUND (err u109))
(define-constant ERR-AUTHORITY-EXISTS (err u110))

;; Limits
(define-constant MAX-PREREQUISITES u10)
(define-constant MAX-DIFFICULTY-LEVEL u5)
(define-constant MAX-CATEGORIES u100)

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; =============================================================================
;; DATA MAPS AND VARIABLES
;; =============================================================================

;; Skill counter for unique IDs
(define-data-var skill-id-counter uint u0)

;; Category counter for unique IDs
(define-data-var category-id-counter uint u0)

;; Skills storage
(define-map skills
  { skill-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 500),
    category-id: uint,
    difficulty-level: uint,
    prerequisites: (list 10 uint),
    created-by: principal,
    created-at: uint,
    updated-at: uint,
    active: bool
  }
)

;; Categories storage
(define-map categories
  { category-id: uint }
  {
    name: (string-ascii 50),
    description: (string-ascii 200),
    parent-category: (optional uint),
    created-by: principal,
    created-at: uint,
    active: bool
  }
)

;; Skill authorities - who can create skills in specific categories
(define-map skill-authorities
  { principal: principal, category-id: uint }
  { authorized: bool, granted-by: principal, granted-at: uint }
)

;; Global administrators who can manage authorities
(define-map global-admins
  { principal: principal }
  { authorized: bool, granted-by: principal, granted-at: uint }
)

;; Category name to ID mapping for quick lookups
(define-map category-name-to-id
  { category-name: (string-ascii 50) }
  { category-id: uint }
)

;; Skill name to ID mapping for quick lookups
(define-map skill-name-to-id
  { skill-name: (string-ascii 100) }
  { skill-id: uint }
)

;; =============================================================================
;; PRIVATE FUNCTIONS
;; =============================================================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is global admin
(define-private (is-global-admin (caller principal))
  (default-to false 
    (get authorized (map-get? global-admins { principal: caller }))
  )
)

;; Check if caller is authorized for category
(define-private (is-authorized-for-category (caller principal) (category-id uint))
  (or 
    (is-contract-owner)
    (is-global-admin caller)
    (default-to false 
      (get authorized (map-get? skill-authorities { principal: caller, category-id: category-id }))
    )
  )
)

;; Validate skill prerequisites
(define-private (validate-prerequisites (prerequisites (list 10 uint)))
  (if (> (len prerequisites) MAX-PREREQUISITES)
    false
    (fold check-prerequisite-exists prerequisites true)
  )
)

;; Check if a prerequisite skill exists
(define-private (check-prerequisite-exists (skill-id uint) (acc bool))
  (and acc (is-some (map-get? skills { skill-id: skill-id })))
)

;; Check for circular dependencies in prerequisites
(define-private (check-circular-dependency (skill-id uint) (prerequisites (list 10 uint)))
  (not (is-some (index-of prerequisites skill-id)))
)

;; =============================================================================
;; READ-ONLY FUNCTIONS
;; =============================================================================

;; Get skill by ID
(define-read-only (get-skill (skill-id uint))
  (map-get? skills { skill-id: skill-id })
)

;; Get category by ID
(define-read-only (get-category (category-id uint))
  (map-get? categories { category-id: category-id })
)

;; Get skill ID by name
(define-read-only (get-skill-id-by-name (skill-name (string-ascii 100)))
  (map-get? skill-name-to-id { skill-name: skill-name })
)

;; Get category ID by name
(define-read-only (get-category-id-by-name (category-name (string-ascii 50)))
  (map-get? category-name-to-id { category-name: category-name })
)

;; Check if skill exists
(define-read-only (skill-exists (skill-id uint))
  (is-some (map-get? skills { skill-id: skill-id }))
)

;; Check if category exists
(define-read-only (category-exists (category-id uint))
  (is-some (map-get? categories { category-id: category-id }))
)

;; Get current skill counter
(define-read-only (get-skill-count)
  (var-get skill-id-counter)
)

;; Get current category counter
(define-read-only (get-category-count)
  (var-get category-id-counter)
)

;; Check authorization status
(define-read-only (is-authorized (principal principal) (category-id uint))
  (is-authorized-for-category principal category-id)
)

;; =============================================================================
;; PUBLIC FUNCTIONS
;; =============================================================================

;; Initialize contract with first global admin
(define-public (initialize)
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set global-admins 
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

;; Add global administrator
(define-public (add-global-admin (new-admin principal))
  (begin
    (asserts! (or (is-contract-owner) (is-global-admin tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? global-admins { principal: new-admin })) ERR-AUTHORITY-EXISTS)
    (map-set global-admins 
      { principal: new-admin }
      {
        authorized: true,
        granted-by: tx-sender,
        granted-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Create new skill category
(define-public (create-category 
  (name (string-ascii 50))
  (description (string-ascii 200))
  (parent-category (optional uint))
)
  (let 
    (
      (new-category-id (+ (var-get category-id-counter) u1))
    )
    (begin
      (asserts! (or (is-contract-owner) (is-global-admin tx-sender)) ERR-NOT-AUTHORIZED)
      (asserts! (is-none (map-get? category-name-to-id { category-name: name })) ERR-CATEGORY-EXISTS)
      
      ;; If parent category specified, ensure it exists
      (match parent-category
        parent-id (asserts! (category-exists parent-id) ERR-CATEGORY-NOT-FOUND)
        true
      )
      
      ;; Create category
      (map-set categories
        { category-id: new-category-id }
        {
          name: name,
          description: description,
          parent-category: parent-category,
          created-by: tx-sender,
          created-at: stacks-block-height,
          active: true
        }
      )
      
      ;; Set name mapping
      (map-set category-name-to-id
        { category-name: name }
        { category-id: new-category-id }
      )
      
      ;; Update counter
      (var-set category-id-counter new-category-id)
      
      (ok new-category-id)
    )
  )
)

;; Grant authority to create skills in a category
(define-public (grant-skill-authority (principal principal) (category-id uint))
  (begin
    (asserts! (or (is-contract-owner) (is-global-admin tx-sender)) ERR-NOT-AUTHORIZED)
    (asserts! (category-exists category-id) ERR-CATEGORY-NOT-FOUND)
    (map-set skill-authorities
      { principal: principal, category-id: category-id }
      {
        authorized: true,
        granted-by: tx-sender,
        granted-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Create new skill
(define-public (create-skill
  (name (string-ascii 100))
  (description (string-ascii 500))
  (category-id uint)
  (difficulty-level uint)
  (prerequisites (list 10 uint))
)
  (let
    (
      (new-skill-id (+ (var-get skill-id-counter) u1))
    )
    (begin
      ;; Validate inputs
      (asserts! (is-authorized-for-category tx-sender category-id) ERR-NOT-AUTHORIZED)
      (asserts! (category-exists category-id) ERR-CATEGORY-NOT-FOUND)
      (asserts! (<= difficulty-level MAX-DIFFICULTY-LEVEL) ERR-INVALID-DIFFICULTY)
      (asserts! (is-none (map-get? skill-name-to-id { skill-name: name })) ERR-SKILL-EXISTS)
      (asserts! (validate-prerequisites prerequisites) ERR-PREREQUISITE-NOT-FOUND)
      (asserts! (check-circular-dependency new-skill-id prerequisites) ERR-CIRCULAR-PREREQUISITE)
      
      ;; Create skill
      (map-set skills
        { skill-id: new-skill-id }
        {
          name: name,
          description: description,
          category-id: category-id,
          difficulty-level: difficulty-level,
          prerequisites: prerequisites,
          created-by: tx-sender,
          created-at: stacks-block-height,
          updated-at: stacks-block-height,
          active: true
        }
      )
      
      ;; Set name mapping
      (map-set skill-name-to-id
        { skill-name: name }
        { skill-id: new-skill-id }
      )
      
      ;; Update counter
      (var-set skill-id-counter new-skill-id)
      
      (ok new-skill-id)
    )
  )
)

;; Update skill (only creator or admin can update)
(define-public (update-skill
  (skill-id uint)
  (description (string-ascii 500))
  (difficulty-level uint)
  (prerequisites (list 10 uint))
)
  (let
    (
      (skill (unwrap! (map-get? skills { skill-id: skill-id }) ERR-SKILL-NOT-FOUND))
    )
    (begin
      ;; Check authorization
      (asserts! 
        (or 
          (is-eq tx-sender (get created-by skill))
          (is-global-admin tx-sender)
          (is-contract-owner)
        ) 
        ERR-NOT-AUTHORIZED
      )
      
      ;; Validate inputs
      (asserts! (<= difficulty-level MAX-DIFFICULTY-LEVEL) ERR-INVALID-DIFFICULTY)
      (asserts! (validate-prerequisites prerequisites) ERR-PREREQUISITE-NOT-FOUND)
      (asserts! (check-circular-dependency skill-id prerequisites) ERR-CIRCULAR-PREREQUISITE)
      
      ;; Update skill
      (map-set skills
        { skill-id: skill-id }
        (merge skill {
          description: description,
          difficulty-level: difficulty-level,
          prerequisites: prerequisites,
          updated-at: stacks-block-height
        })
      )
      
      (ok true)
    )
  )
)

;; Deactivate skill (soft delete)
(define-public (deactivate-skill (skill-id uint))
  (let
    (
      (skill (unwrap! (map-get? skills { skill-id: skill-id }) ERR-SKILL-NOT-FOUND))
    )
    (begin
      ;; Check authorization
      (asserts! 
        (or 
          (is-eq tx-sender (get created-by skill))
          (is-global-admin tx-sender)
          (is-contract-owner)
        ) 
        ERR-NOT-AUTHORIZED
      )
      
      ;; Deactivate skill
      (map-set skills
        { skill-id: skill-id }
        (merge skill {
          active: false,
          updated-at: stacks-block-height
        })
      )
      
      (ok true)
    )
  )
)

