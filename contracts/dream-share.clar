;; Dream Share Smart Contract
;; Record and authenticate dream experiences, manage dream sharing permissions and privacy,
;; coordinate lucid dreaming sessions, verify dream content authenticity, and handle payments for premium dream experiences

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_DREAM_NOT_FOUND (err u101))
(define-constant ERR_USER_NOT_FOUND (err u102))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u103))
(define-constant ERR_ACCESS_DENIED (err u104))
(define-constant ERR_SESSION_NOT_FOUND (err u105))
(define-constant ERR_INVALID_PERMISSIONS (err u106))
(define-constant ERR_AUTHENTICATION_FAILED (err u107))
(define-constant ERR_SESSION_FULL (err u108))
(define-constant ERR_SESSION_INACTIVE (err u109))
(define-constant ERR_INVALID_RATING (err u110))

;; Data Variables
(define-data-var next-dream-id uint u1)
(define-data-var next-user-id uint u1)
(define-data-var next-session-id uint u1)
(define-data-var next-review-id uint u1)
(define-data-var platform-fee-percentage uint u10) ;; 10% platform fee
(define-data-var min-dream-price uint u1000000) ;; 1 STX minimum

;; Data Maps

;; Dream Records
(define-map dreams
  { dream-id: uint }
  {
    recorder: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    content-hash: (buff 32),
    neural-signature: (buff 64),
    dream-type: (string-ascii 20), ;; "lucid", "normal", "nightmare", "creative"
    duration: uint, ;; in minutes
    authenticity-score: uint, ;; 0-100
    privacy-level: uint, ;; 1=private, 2=friends, 3=premium, 4=public
    price: uint,
    created-at: uint,
    is-verified: bool,
    downloads: uint,
    rating: uint ;; average rating * 100
  }
)

;; User Management
(define-map users
  { user-id: uint }
  {
    address: principal,
    username: (string-ascii 50),
    neural-device-id: (string-ascii 100),
    bio: (string-ascii 200),
    dreams-recorded: uint,
    dreams-experienced: uint,
    total-earnings: uint,
    reputation-score: uint, ;; 0-1000
    is-verified: bool,
    joined-at: uint,
    is-active: bool
  }
)

;; Dream Sharing Permissions
(define-map sharing-permissions
  { dream-id: uint, viewer: principal }
  {
    permission-type: (string-ascii 20), ;; "view", "download", "experience"
    granted-by: principal,
    granted-at: uint,
    expires-at: uint,
    is-active: bool
  }
)

;; Lucid Dreaming Sessions
(define-map lucid-sessions
  { session-id: uint }
  {
    host: principal,
    title: (string-ascii 100),
    description: (string-ascii 300),
    max-participants: uint,
    current-participants: uint,
    session-type: (string-ascii 20), ;; "guided", "collaborative", "experimental"
    scheduled-time: uint,
    duration: uint, ;; in minutes
    entry-fee: uint,
    session-hash: (buff 32),
    status: (string-ascii 20), ;; "scheduled", "active", "completed", "cancelled"
    created-at: uint
  }
)

;; Session Participants
(define-map session-participants
  { session-id: uint, participant: principal }
  {
    joined-at: uint,
    contribution-score: uint, ;; 0-100
    experience-rating: uint, ;; 0-500 (5 stars * 100)
    is-active: bool
  }
)

;; Dream Authenticity Verification
(define-map authenticity-verifications
  { dream-id: uint }
  {
    verifier: principal,
    neural-analysis: (buff 64),
    biometric-hash: (buff 32),
    timestamp-verification: bool,
    ai-detection-score: uint, ;; 0-100, lower = more authentic
    verification-date: uint,
    is-authentic: bool,
    confidence-score: uint ;; 0-100
  }
)

;; Payment Records
(define-map dream-payments
  { dream-id: uint, buyer: principal }
  {
    amount-paid: uint,
    platform-fee: uint,
    creator-payment: uint,
    payment-date: uint,
    access-expires: uint,
    payment-status: (string-ascii 20) ;; "completed", "refunded", "disputed"
  }
)

;; Dream Reviews and Ratings
(define-map dream-reviews
  { review-id: uint }
  {
    dream-id: uint,
    reviewer: principal,
    rating: uint, ;; 0-500 (5 stars * 100)
    review-text: (string-ascii 300),
    experience-quality: uint, ;; 0-100
    authenticity-rating: uint, ;; 0-100
    created-at: uint,
    is-verified-purchase: bool
  }
)

;; Neural Interface Data
(define-map neural-data
  { dream-id: uint }
  {
    device-signature: (buff 32),
    brain-wave-pattern: (buff 128),
    rem-stage-data: (buff 64),
    neural-coherence: uint, ;; 0-100
    data-integrity: bool,
    recorded-at: uint
  }
)

;; Private Functions

(define-private (is-authorized (user principal))
  (or (is-eq user CONTRACT_OWNER)
      (is-some (map-get? users { user-id: (get-user-id-by-address user) }))
  )
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (get-user-id-by-address (user-address principal))
  ;; Simple implementation - in production this would use a reverse lookup map
  u1 ;; Simplified for demo - always returns user ID 1
)

(define-private (has-dream-access (dream-id uint) (user principal))
  (let (
    (dream-data (unwrap! (map-get? dreams { dream-id: dream-id }) false))
    (privacy-level (get privacy-level dream-data))
  )
    (or
      ;; Owner always has access
      (is-eq user (get recorder dream-data))
      ;; Public dreams
      (is-eq privacy-level u4)
      ;; Check specific permissions
      (match (map-get? sharing-permissions { dream-id: dream-id, viewer: user })
        permission (and (get is-active permission)
                        (<= block-height (get expires-at permission)))
        false
      )
    )
  )
)

(define-private (update-dream-rating (dream-id uint) (new-rating uint))
  (match (map-get? dreams { dream-id: dream-id })
    dream-data
    (let (
      (current-rating (get rating dream-data))
      (downloads (get downloads dream-data))
      (updated-rating (if (is-eq downloads u0)
                        new-rating
                        (/ (+ (* current-rating downloads) new-rating) (+ downloads u1))
                      ))
    )
      (map-set dreams
        { dream-id: dream-id }
        (merge dream-data { rating: updated-rating })
      )
      true
    )
    false
  )
)

;; Public Functions

;; User Management Functions

(define-public (register-user 
    (username (string-ascii 50))
    (neural-device-id (string-ascii 100))
    (bio (string-ascii 200))
  )
  (let (
    (user-id (var-get next-user-id))
  )
    (asserts! (is-none (map-get? users { user-id: user-id })) (err u400))
    
    (map-set users
      { user-id: user-id }
      {
        address: tx-sender,
        username: username,
        neural-device-id: neural-device-id,
        bio: bio,
        dreams-recorded: u0,
        dreams-experienced: u0,
        total-earnings: u0,
        reputation-score: u500, ;; Start with middle reputation
        is-verified: false,
        joined-at: block-height,
        is-active: true
      }
    )
    (var-set next-user-id (+ user-id u1))
    (ok user-id)
  )
)

;; Dream Recording Functions

(define-public (record-dream
    (title (string-ascii 100))
    (description (string-ascii 500))
    (content-hash (buff 32))
    (neural-signature (buff 64))
    (dream-type (string-ascii 20))
    (duration uint)
    (privacy-level uint)
    (price uint)
  )
  (let (
    (dream-id (var-get next-dream-id))
    (user-id (get-user-id-by-address tx-sender))
  )
    (asserts! (> user-id u0) ERR_USER_NOT_FOUND)
    (asserts! (<= privacy-level u4) ERR_INVALID_PERMISSIONS)
    (asserts! (or (< privacy-level u3) (>= price (var-get min-dream-price))) (err u400))
    
    (map-set dreams
      { dream-id: dream-id }
      {
        recorder: tx-sender,
        title: title,
        description: description,
        content-hash: content-hash,
        neural-signature: neural-signature,
        dream-type: dream-type,
        duration: duration,
        authenticity-score: u0,
        privacy-level: privacy-level,
        price: price,
        created-at: block-height,
        is-verified: false,
        downloads: u0,
        rating: u0
      }
    )
    
    ;; Update user stats
    (match (map-get? users { user-id: user-id })
      user-data
      (map-set users
        { user-id: user-id }
        (merge user-data { dreams-recorded: (+ (get dreams-recorded user-data) u1) })
      )
      false
    )
    
    (var-set next-dream-id (+ dream-id u1))
    (ok dream-id)
  )
)

;; Dream Authentication Functions

(define-public (verify-dream-authenticity
    (dream-id uint)
    (neural-analysis (buff 64))
    (biometric-hash (buff 32))
    (ai-detection-score uint)
    (is-authentic bool)
    (confidence-score uint)
  )
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (<= ai-detection-score u100) (err u400))
    (asserts! (<= confidence-score u100) (err u400))
    
    (match (map-get? dreams { dream-id: dream-id })
      dream-data
      (begin
        (map-set authenticity-verifications
          { dream-id: dream-id }
          {
            verifier: tx-sender,
            neural-analysis: neural-analysis,
            biometric-hash: biometric-hash,
            timestamp-verification: true,
            ai-detection-score: ai-detection-score,
            verification-date: block-height,
            is-authentic: is-authentic,
            confidence-score: confidence-score
          }
        )
        
        ;; Update dream verification status and authenticity score
        (map-set dreams
          { dream-id: dream-id }
          (merge dream-data {
            is-verified: is-authentic,
            authenticity-score: confidence-score
          })
        )
        (ok true)
      )
      ERR_DREAM_NOT_FOUND
    )
  )
)

;; Dream Sharing and Access Functions

(define-public (grant-dream-access
    (dream-id uint)
    (viewer principal)
    (permission-type (string-ascii 20))
    (expires-in-blocks uint)
  )
  (let (
    (dream-data (unwrap! (map-get? dreams { dream-id: dream-id }) ERR_DREAM_NOT_FOUND))
    (expires-at (+ block-height expires-in-blocks))
  )
    (asserts! (is-eq tx-sender (get recorder dream-data)) ERR_NOT_AUTHORIZED)
    
    (map-set sharing-permissions
      { dream-id: dream-id, viewer: viewer }
      {
        permission-type: permission-type,
        granted-by: tx-sender,
        granted-at: block-height,
        expires-at: expires-at,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Premium Dream Purchase Functions

(define-public (purchase-dream-access (dream-id uint) (access-duration uint))
  (let (
    (dream-data (unwrap! (map-get? dreams { dream-id: dream-id }) ERR_DREAM_NOT_FOUND))
    (dream-price (get price dream-data))
    (platform-fee (calculate-platform-fee dream-price))
    (creator-payment (- dream-price platform-fee))
    (access-expires (+ block-height access-duration))
  )
    (asserts! (is-eq (get privacy-level dream-data) u3) ERR_ACCESS_DENIED) ;; Premium only
    (asserts! (get is-verified dream-data) ERR_AUTHENTICATION_FAILED)
    (asserts! (>= (stx-get-balance tx-sender) dream-price) ERR_INSUFFICIENT_PAYMENT)
    
    ;; Transfer payment to creator
    (try! (stx-transfer? creator-payment tx-sender (get recorder dream-data)))
    
    ;; Transfer platform fee to contract owner
    (try! (stx-transfer? platform-fee tx-sender CONTRACT_OWNER))
    
    ;; Record payment
    (map-set dream-payments
      { dream-id: dream-id, buyer: tx-sender }
      {
        amount-paid: dream-price,
        platform-fee: platform-fee,
        creator-payment: creator-payment,
        payment-date: block-height,
        access-expires: access-expires,
        payment-status: "completed"
      }
    )
    
    ;; Grant access
    (try! (grant-dream-access dream-id tx-sender "experience" access-duration))
    
    ;; Update dream stats
    (map-set dreams
      { dream-id: dream-id }
      (merge dream-data { downloads: (+ (get downloads dream-data) u1) })
    )
    
    ;; Update creator earnings
    (let (
      (creator-id (get-user-id-by-address (get recorder dream-data)))
    )
      (match (map-get? users { user-id: creator-id })
        user-data
        (map-set users
          { user-id: creator-id }
          (merge user-data {
            total-earnings: (+ (get total-earnings user-data) creator-payment)
          })
        )
        false
      )
    )
    
    (ok true)
  )
)

;; Lucid Dreaming Session Functions

(define-public (create-lucid-session
    (title (string-ascii 100))
    (description (string-ascii 300))
    (max-participants uint)
    (session-type (string-ascii 20))
    (scheduled-time uint)
    (duration uint)
    (entry-fee uint)
    (session-hash (buff 32))
  )
  (let (
    (session-id (var-get next-session-id))
  )
    (asserts! (> max-participants u0) (err u400))
    (asserts! (> duration u0) (err u400))
    
    (map-set lucid-sessions
      { session-id: session-id }
      {
        host: tx-sender,
        title: title,
        description: description,
        max-participants: max-participants,
        current-participants: u0,
        session-type: session-type,
        scheduled-time: scheduled-time,
        duration: duration,
        entry-fee: entry-fee,
        session-hash: session-hash,
        status: "scheduled",
        created-at: block-height
      }
    )
    (var-set next-session-id (+ session-id u1))
    (ok session-id)
  )
)

(define-public (join-lucid-session (session-id uint))
  (let (
    (session-data (unwrap! (map-get? lucid-sessions { session-id: session-id }) ERR_SESSION_NOT_FOUND))
    (entry-fee (get entry-fee session-data))
  )
    (asserts! (is-eq (get status session-data) "scheduled") ERR_SESSION_INACTIVE)
    (asserts! (< (get current-participants session-data) (get max-participants session-data)) ERR_SESSION_FULL)
    (asserts! (>= (stx-get-balance tx-sender) entry-fee) ERR_INSUFFICIENT_PAYMENT)
    
    ;; Pay entry fee to session host
    (if (> entry-fee u0)
      (try! (stx-transfer? entry-fee tx-sender (get host session-data)))
      true
    )
    
    ;; Add participant
    (map-set session-participants
      { session-id: session-id, participant: tx-sender }
      {
        joined-at: block-height,
        contribution-score: u0,
        experience-rating: u0,
        is-active: true
      }
    )
    
    ;; Update session participant count
    (map-set lucid-sessions
      { session-id: session-id }
      (merge session-data {
        current-participants: (+ (get current-participants session-data) u1)
      })
    )
    
    (ok true)
  )
)

;; Review and Rating Functions

(define-public (review-dream
    (dream-id uint)
    (rating uint)
    (review-text (string-ascii 300))
    (experience-quality uint)
    (authenticity-rating uint)
  )
  (let (
    (review-id (var-get next-review-id))
    (has-purchased (is-some (map-get? dream-payments { dream-id: dream-id, buyer: tx-sender })))
  )
    (asserts! (has-dream-access dream-id tx-sender) ERR_ACCESS_DENIED)
    (asserts! (<= rating u500) ERR_INVALID_RATING) ;; 5 stars * 100
    (asserts! (<= experience-quality u100) (err u400))
    (asserts! (<= authenticity-rating u100) (err u400))
    
    (map-set dream-reviews
      { review-id: review-id }
      {
        dream-id: dream-id,
        reviewer: tx-sender,
        rating: rating,
        review-text: review-text,
        experience-quality: experience-quality,
        authenticity-rating: authenticity-rating,
        created-at: block-height,
        is-verified-purchase: has-purchased
      }
    )
    
    ;; Update dream rating
    (update-dream-rating dream-id rating)
    
    (var-set next-review-id (+ review-id u1))
    (ok review-id)
  )
)

;; Read-only Functions

(define-read-only (get-dream (dream-id uint))
  (map-get? dreams { dream-id: dream-id })
)

(define-read-only (get-user (user-id uint))
  (map-get? users { user-id: user-id })
)

(define-read-only (get-lucid-session (session-id uint))
  (map-get? lucid-sessions { session-id: session-id })
)

(define-read-only (get-dream-authenticity (dream-id uint))
  (map-get? authenticity-verifications { dream-id: dream-id })
)

(define-read-only (get-sharing-permission (dream-id uint) (viewer principal))
  (map-get? sharing-permissions { dream-id: dream-id, viewer: viewer })
)

(define-read-only (get-dream-payment (dream-id uint) (buyer principal))
  (map-get? dream-payments { dream-id: dream-id, buyer: buyer })
)

(define-read-only (get-dream-review (review-id uint))
  (map-get? dream-reviews { review-id: review-id })
)

(define-read-only (get-session-participant (session-id uint) (participant principal))
  (map-get? session-participants { session-id: session-id, participant: participant })
)

(define-read-only (check-dream-access (dream-id uint) (user principal))
  (has-dream-access dream-id user)
)

(define-read-only (get-contract-info)
  {
    next-dream-id: (var-get next-dream-id),
    next-user-id: (var-get next-user-id),
    next-session-id: (var-get next-session-id),
    next-review-id: (var-get next-review-id),
    platform-fee-percentage: (var-get platform-fee-percentage),
    min-dream-price: (var-get min-dream-price)
  }
)
