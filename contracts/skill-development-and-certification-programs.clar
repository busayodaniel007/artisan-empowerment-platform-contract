;; Skill Development and Certification Programs Smart Contract
;; Manages educational programs, skill assessments, certification tracking, progress monitoring,
;; mentor networks, and career pathway development for artisan empowerment.

;; ========== CONSTANTS ==========

;; Error constants for comprehensive error handling
(define-constant ERR-UNAUTHORIZED (err u400))
(define-constant ERR-ARTISAN-NOT-FOUND (err u401))
(define-constant ERR-PROGRAM-NOT-FOUND (err u402))
(define-constant ERR-ENROLLMENT-EXISTS (err u403))
(define-constant ERR-INVALID-SCORE (err u404))
(define-constant ERR-ASSESSMENT-NOT-FOUND (err u405))
(define-constant ERR-CERTIFICATION-EXISTS (err u406))
(define-constant ERR-CONTRACT-PAUSED (err u407))
(define-constant ERR-INVALID-LEVEL (err u408))
(define-constant ERR-PREREQUISITES-NOT-MET (err u409))
(define-constant ERR-MENTOR-NOT-AVAILABLE (err u410))

;; Skill level constants
(define-constant LEVEL-BEGINNER u1)
(define-constant LEVEL-INTERMEDIATE u2)
(define-constant LEVEL-ADVANCED u3)
(define-constant LEVEL-EXPERT u4)
(define-constant LEVEL-MASTER u5)

;; Program status constants
(define-constant PROGRAM-ACTIVE u1)
(define-constant PROGRAM-INACTIVE u2)
(define-constant PROGRAM-COMPLETED u3)
(define-constant PROGRAM-SUSPENDED u4)

;; Assessment status constants
(define-constant ASSESSMENT-PENDING u1)
(define-constant ASSESSMENT-COMPLETED u2)
(define-constant ASSESSMENT-PASSED u3)
(define-constant ASSESSMENT-FAILED u4)

;; Certification status constants
(define-constant CERT-ACTIVE u1)
(define-constant CERT-EXPIRED u2)
(define-constant CERT-REVOKED u3)
(define-constant CERT-SUSPENDED u4)

;; Skill categories
(define-constant SKILL-TRADITIONAL-CRAFTS u1)
(define-constant SKILL-DIGITAL-MARKETING u2)
(define-constant SKILL-BUSINESS-MANAGEMENT u3)
(define-constant SKILL-QUALITY-CONTROL u4)
(define-constant SKILL-DESIGN-INNOVATION u5)

;; Maximum values for validation
(define-constant MAX-SCORE u100) ;; Maximum assessment score
(define-constant MIN-PASSING-SCORE u70) ;; Minimum score to pass
(define-constant MAX-ENROLLMENTS u50) ;; Maximum concurrent enrollments

;; ========== DATA MAPS AND VARIABLES ==========

;; Contract owner for administrative functions
(define-data-var contract-owner principal tx-sender)

;; Emergency pause mechanism for critical situations
(define-data-var contract-paused bool false)

;; Global counters for unique ID generation
(define-data-var program-counter uint u0)
(define-data-var enrollment-counter uint u0)
(define-data-var assessment-counter uint u0)
(define-data-var certification-counter uint u0)
(define-data-var mentor-counter uint u0)

;; Platform statistics
(define-data-var total-programs uint u0)
(define-data-var total-enrollments uint u0)
(define-data-var total-certifications-issued uint u0)
(define-data-var total-active-mentors uint u0)

;; Skill development programs
(define-map programs
  { program-id: uint }
  {
    name: (string-ascii 64),
    description: (string-ascii 256),
    skill-category: uint,
    required-level: uint,
    duration-hours: uint,
    max-participants: uint,
    current-participants: uint,
    instructor: principal,
    prerequisites: (list 5 uint), ;; List of required program IDs
    learning-objectives: (list 10 (string-ascii 64)),
    status: uint,
    creation-block: uint,
    completion-reward: uint ;; Reward for completion in microSTX
  }
)

;; Artisan enrollments in programs
(define-map enrollments
  { enrollment-id: uint }
  {
    artisan: principal,
    program-id: uint,
    enrollment-block: uint,
    completion-block: (optional uint),
    progress-percentage: uint,
    current-module: uint,
    status: uint,
    mentor-assigned: (optional uint),
    final-score: (optional uint)
  }
)

;; Skill assessments and evaluations
(define-map assessments
  { assessment-id: uint }
  {
    enrollment-id: uint,
    artisan: principal,
    program-id: uint,
    assessment-type: (string-ascii 32), ;; "module", "midterm", "final"
    score: uint,
    max-score: uint,
    assessor: principal,
    assessment-block: uint,
    feedback: (string-ascii 256),
    status: uint
  }
)

;; Professional certifications
(define-map certifications
  { certification-id: uint }
  {
    artisan: principal,
    program-id: uint,
    skill-category: uint,
    level-achieved: uint,
    issue-block: uint,
    expiry-block: uint,
    issuing-authority: principal,
    verification-hash: (string-ascii 64),
    status: uint,
    renewal-count: uint
  }
)

;; Mentor network for guidance and support
(define-map mentors
  { mentor-id: uint }
  {
    mentor: principal,
    name: (string-ascii 64),
    expertise-areas: (list 5 uint), ;; Skill categories
    experience-years: uint,
    max-mentees: uint,
    current-mentees: uint,
    rating: uint, ;; 1-5 scale
    rating-count: uint,
    availability: bool,
    registration-block: uint
  }
)

;; Progress tracking for learning journey
(define-map progress-tracking
  { enrollment-id: uint }
  {
    modules-completed: (list 20 uint),
    time-spent: uint, ;; in minutes
    last-activity: uint, ;; block height
    achievements: (list 10 (string-ascii 32)),
    notes: (string-ascii 512),
    peer-interactions: uint,
    mentor-sessions: uint
  }
)

;; Career pathway recommendations
(define-map career-pathways
  { artisan: principal }
  {
    current-level: uint,
    completed-programs: (list 20 uint),
    certifications-held: (list 10 uint),
    recommended-next-steps: (list 5 uint),
    career-goals: (string-ascii 256),
    skill-gaps: (list 5 uint),
    target-completion-date: uint
  }
)

;; Principal-to-enrollment mapping for quick lookups
(define-map artisan-enrollments
  { artisan: principal }
  { enrollment-ids: (list 20 uint) }
)

;; ========== PRIVATE FUNCTIONS ==========

;; Validate skill level
(define-private (is-valid-level (level uint))
  (and (>= level LEVEL-BEGINNER) (<= level LEVEL-MASTER))
)

;; Validate skill category
(define-private (is-valid-category (category uint))
  (and (>= category SKILL-TRADITIONAL-CRAFTS) (<= category SKILL-DESIGN-INNOVATION))
)

;; Validate assessment score
(define-private (is-valid-score (score uint))
  (and (>= score u0) (<= score MAX-SCORE))
)

;; Check if score is passing
(define-private (is-passing-score (score uint))
  (>= score MIN-PASSING-SCORE)
)

;; Check if contract is not paused
(define-private (is-contract-active)
  (not (var-get contract-paused))
)

;; Check administrative privileges
(define-private (is-contract-owner)
  (is-eq tx-sender (var-get contract-owner))
)

;; Check if prerequisites are met
(define-private (check-prerequisites (artisan principal) (prerequisites (list 5 uint)))
  ;; Simplified check - in real implementation would verify completion of prerequisite programs
  true
)

;; Calculate progress percentage
(define-private (calculate-progress (modules-completed uint) (total-modules uint))
  (if (is-eq total-modules u0)
    u0
    (/ (* modules-completed u100) total-modules)
  )
)

;; ========== PUBLIC FUNCTIONS ==========

;; Create new skill development program
(define-public (create-program
    (name (string-ascii 64))
    (description (string-ascii 256))
    (skill-category uint)
    (required-level uint)
    (duration-hours uint)
    (max-participants uint)
    (prerequisites (list 5 uint))
    (learning-objectives (list 10 (string-ascii 64)))
    (completion-reward uint)
  )
  (begin
    ;; Validate contract state and parameters
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (asserts! (is-valid-category skill-category) ERR-INVALID-LEVEL)
    (asserts! (is-valid-level required-level) ERR-INVALID-LEVEL)
    
    ;; Generate new program ID and increment counter
    (let ((new-program-id (+ (var-get program-counter) u1)))
      (var-set program-counter new-program-id)
      
      ;; Create program record
      (map-set programs
        { program-id: new-program-id }
        {
          name: name,
          description: description,
          skill-category: skill-category,
          required-level: required-level,
          duration-hours: duration-hours,
          max-participants: max-participants,
          current-participants: u0,
          instructor: tx-sender,
          prerequisites: prerequisites,
          learning-objectives: learning-objectives,
          status: PROGRAM-ACTIVE,
          creation-block: block-height,
          completion-reward: completion-reward
        }
      )
      
      ;; Update total programs count
      (var-set total-programs (+ (var-get total-programs) u1))
      
      (ok new-program-id)
    )
  )
)

;; Enroll artisan in skill development program
(define-public (enroll-in-program (program-id uint))
  (let ((program (unwrap! (map-get? programs { program-id: program-id }) ERR-PROGRAM-NOT-FOUND)))
    ;; Validate contract state and program availability
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq (get status program) PROGRAM-ACTIVE) ERR-PROGRAM-NOT-FOUND)
    (asserts! (< (get current-participants program) (get max-participants program)) ERR-ENROLLMENT-EXISTS)
    
    ;; Check prerequisites
    (asserts! (check-prerequisites tx-sender (get prerequisites program)) ERR-PREREQUISITES-NOT-MET)
    
    ;; Generate new enrollment ID
    (let ((new-enrollment-id (+ (var-get enrollment-counter) u1)))
      (var-set enrollment-counter new-enrollment-id)
      
      ;; Create enrollment record
      (map-set enrollments
        { enrollment-id: new-enrollment-id }
        {
          artisan: tx-sender,
          program-id: program-id,
          enrollment-block: block-height,
          completion-block: none,
          progress-percentage: u0,
          current-module: u1,
          status: PROGRAM-ACTIVE,
          mentor-assigned: none,
          final-score: none
        }
      )
      
      ;; Initialize progress tracking
      (map-set progress-tracking
        { enrollment-id: new-enrollment-id }
        {
          modules-completed: (list),
          time-spent: u0,
          last-activity: block-height,
          achievements: (list),
          notes: "",
          peer-interactions: u0,
          mentor-sessions: u0
        }
      )
      
      ;; Update program participant count
      (map-set programs
        { program-id: program-id }
        (merge program {
          current-participants: (+ (get current-participants program) u1)
        })
      )
      
      ;; Update artisan enrollment list
      (let ((current-enrollments (default-to { enrollment-ids: (list) } 
                                             (map-get? artisan-enrollments { artisan: tx-sender }))))
        (map-set artisan-enrollments
          { artisan: tx-sender }
          {
            enrollment-ids: (unwrap-panic (as-max-len? 
                                          (append (get enrollment-ids current-enrollments) new-enrollment-id) 
                                          u20))
          }
        )
      )
      
      ;; Update total enrollments
      (var-set total-enrollments (+ (var-get total-enrollments) u1))
      
      (ok new-enrollment-id)
    )
  )
)

;; Submit assessment for evaluation
(define-public (submit-assessment
    (enrollment-id uint)
    (assessment-type (string-ascii 32))
    (score uint)
    (feedback (string-ascii 256))
  )
  (let ((enrollment (unwrap! (map-get? enrollments { enrollment-id: enrollment-id }) ERR-ENROLLMENT-EXISTS)))
    ;; Validate parameters and authorization
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (or (is-eq tx-sender (get artisan enrollment)) (is-contract-owner)) ERR-UNAUTHORIZED)
    (asserts! (is-valid-score score) ERR-INVALID-SCORE)
    
    ;; Generate new assessment ID
    (let ((new-assessment-id (+ (var-get assessment-counter) u1)))
      (var-set assessment-counter new-assessment-id)
      
      ;; Create assessment record
      (map-set assessments
        { assessment-id: new-assessment-id }
        {
          enrollment-id: enrollment-id,
          artisan: (get artisan enrollment),
          program-id: (get program-id enrollment),
          assessment-type: assessment-type,
          score: score,
          max-score: MAX-SCORE,
          assessor: tx-sender,
          assessment-block: block-height,
          feedback: feedback,
          status: (if (is-passing-score score) ASSESSMENT-PASSED ASSESSMENT-FAILED)
        }
      )
      
      ;; Update enrollment final score if this is a final assessment
      (if (is-eq assessment-type "final")
        (map-set enrollments
          { enrollment-id: enrollment-id }
          (merge enrollment {
            final-score: (some score),
            status: (if (is-passing-score score) PROGRAM-COMPLETED PROGRAM-SUSPENDED)
          })
        )
        true
      )
      
      (ok new-assessment-id)
    )
  )
)

;; Award certification upon successful program completion
(define-public (award-certification (enrollment-id uint))
  (let ((enrollment (unwrap! (map-get? enrollments { enrollment-id: enrollment-id }) ERR-ENROLLMENT-EXISTS))
        (program (unwrap! (map-get? programs { program-id: (get program-id enrollment) }) ERR-PROGRAM-NOT-FOUND)))
    ;; Validate authorization and completion status
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status enrollment) PROGRAM-COMPLETED) ERR-INVALID-LEVEL)
    
    ;; Verify final score meets certification requirements
    (let ((final-score (unwrap! (get final-score enrollment) ERR-ASSESSMENT-NOT-FOUND)))
      (asserts! (is-passing-score final-score) ERR-INVALID-SCORE)
      
      ;; Generate new certification ID
      (let ((new-cert-id (+ (var-get certification-counter) u1)))
        (var-set certification-counter new-cert-id)
        
        ;; Create certification record
        (map-set certifications
          { certification-id: new-cert-id }
          {
            artisan: (get artisan enrollment),
            program-id: (get program-id enrollment),
            skill-category: (get skill-category program),
            level-achieved: (get required-level program),
            issue-block: block-height,
            expiry-block: (+ block-height u52560), ;; ~1 year validity
            issuing-authority: tx-sender,
            verification-hash: "blockchain-verified",
            status: CERT-ACTIVE,
            renewal-count: u0
          }
        )
        
        ;; Update total certifications issued
        (var-set total-certifications-issued (+ (var-get total-certifications-issued) u1))
        
        (ok new-cert-id)
      )
    )
  )
)

;; Register as a mentor in the network
(define-public (register-mentor
    (name (string-ascii 64))
    (expertise-areas (list 5 uint))
    (experience-years uint)
    (max-mentees uint)
  )
  (begin
    ;; Validate contract state and parameters
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (> experience-years u2) ERR-INVALID-LEVEL) ;; Minimum 3 years experience
    
    ;; Generate new mentor ID
    (let ((new-mentor-id (+ (var-get mentor-counter) u1)))
      (var-set mentor-counter new-mentor-id)
      
      ;; Create mentor record
      (map-set mentors
        { mentor-id: new-mentor-id }
        {
          mentor: tx-sender,
          name: name,
          expertise-areas: expertise-areas,
          experience-years: experience-years,
          max-mentees: max-mentees,
          current-mentees: u0,
          rating: u3, ;; 3-star default rating
          rating-count: u0,
          availability: true,
          registration-block: block-height
        }
      )
      
      ;; Update total active mentors
      (var-set total-active-mentors (+ (var-get total-active-mentors) u1))
      
      (ok new-mentor-id)
    )
  )
)

;; Update learning progress
(define-public (update-progress
    (enrollment-id uint)
    (modules-completed uint)
    (time-spent uint)
    (achievements (list 10 (string-ascii 32)))
    (notes (string-ascii 512))
  )
  (let ((enrollment (unwrap! (map-get? enrollments { enrollment-id: enrollment-id }) ERR-ENROLLMENT-EXISTS)))
    ;; Validate authorization
    (asserts! (is-contract-active) ERR-CONTRACT-PAUSED)
    (asserts! (is-eq tx-sender (get artisan enrollment)) ERR-UNAUTHORIZED)
    
    ;; Calculate new progress percentage
    (let ((progress (calculate-progress modules-completed u10))) ;; Assuming 10 modules per program
      
      ;; Update enrollment progress
      (map-set enrollments
        { enrollment-id: enrollment-id }
        (merge enrollment {
          progress-percentage: progress,
          current-module: (+ modules-completed u1)
        })
      )
      
      ;; Update detailed progress tracking
      (map-set progress-tracking
        { enrollment-id: enrollment-id }
        (merge
          (default-to 
            {
              modules-completed: (list),
              time-spent: u0,
              last-activity: block-height,
              achievements: (list),
              notes: "",
              peer-interactions: u0,
              mentor-sessions: u0
            }
            (map-get? progress-tracking { enrollment-id: enrollment-id })
          )
          {
            time-spent: (+ (default-to u0 (get time-spent (map-get? progress-tracking { enrollment-id: enrollment-id }))) time-spent),
            last-activity: block-height,
            achievements: achievements,
            notes: notes
          }
        )
      )
      
      (ok progress)
    )
  )
)

;; ========== READ-ONLY FUNCTIONS ==========

;; Get program information
(define-read-only (get-program-info (program-id uint))
  (map-get? programs { program-id: program-id })
)

;; Get enrollment details
(define-read-only (get-enrollment-info (enrollment-id uint))
  (map-get? enrollments { enrollment-id: enrollment-id })
)

;; Get assessment results
(define-read-only (get-assessment-info (assessment-id uint))
  (map-get? assessments { assessment-id: assessment-id })
)

;; Get certification details
(define-read-only (get-certification-info (certification-id uint))
  (map-get? certifications { certification-id: certification-id })
)

;; Get mentor information
(define-read-only (get-mentor-info (mentor-id uint))
  (map-get? mentors { mentor-id: mentor-id })
)

;; Get artisan's enrollments
(define-read-only (get-artisan-enrollments (artisan principal))
  (map-get? artisan-enrollments { artisan: artisan })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-programs: (var-get total-programs),
    total-enrollments: (var-get total-enrollments),
    total-certifications: (var-get total-certifications-issued),
    total-mentors: (var-get total-active-mentors),
    contract-paused: (var-get contract-paused)
  }
)

;; Validate certification authenticity
(define-read-only (validate-certification (certification-id uint))
  (let ((cert (map-get? certifications { certification-id: certification-id })))
    (match cert
      cert-data
      {
        is-valid: (is-eq (get status cert-data) CERT-ACTIVE),
        is-expired: (> block-height (get expiry-block cert-data)),
        artisan: (get artisan cert-data),
        skill-category: (get skill-category cert-data),
        level-achieved: (get level-achieved cert-data),
        issue-date: (get issue-block cert-data)
      }
      {
        is-valid: false,
        is-expired: true,
        artisan: tx-sender, ;; Placeholder
        skill-category: u0,
        level-achieved: u0,
        issue-date: u0
      }
    )
  )
)

;; ========== ADMIN FUNCTIONS ==========

;; Emergency pause/unpause contract
(define-public (set-contract-paused (paused bool))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (var-set contract-paused paused)
    (ok paused)
  )
)

;; Transfer contract ownership
(define-public (transfer-ownership (new-owner principal))
  (begin
    (asserts! (is-contract-owner) ERR-UNAUTHORIZED)
    (var-set contract-owner new-owner)
    (ok new-owner)
  )
)
