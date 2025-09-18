;; Decentralized Hackathon Platform
;; A platform for organizing hackathons with automated registration,
;; project submissions, transparent judging, and prize distribution

;; SIP-010 token trait
(define-trait token-standard-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
  )
)

;; Constants
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-DEADLINE-PASSED (err u410))
(define-constant ERR-INVALID-STATUS (err u411))
(define-constant ERR-MAX-REACHED (err u413))

;; Hackathon events
(define-map coding-events
  { event-id: uint }
  {
    name: (string-utf8 128),
    description: (string-utf8 512),
    organizer: principal,
    created-at: uint,
    registration-start: uint,
    registration-end: uint,
    event-start: uint,
    event-end: uint,
    submission-deadline: uint,
    tracks: (list 5 (string-ascii 64)),
    prize-pool: uint,
    max-team-size: uint,
    max-hackers: uint,
    current-hackers: uint,
    status: (string-ascii 16)  ;; "upcoming", "registration", "active", "judging", "completed"
  }
)

;; Hackathon participants
(define-map hackers
  { event-id: uint, hacker: principal }
  {
    registered-at: uint,
    team-id: (optional uint),
    skills: (list 5 (string-ascii 32)),
    status: (string-ascii 16)  ;; "registered", "teamed"
  }
)

;; Hackathon teams
(define-map coding-teams
  { event-id: uint, team-id: uint }
  {
    name: (string-utf8 64),
    description: (string-utf8 256),
    created-at: uint,
    captain: principal,
    members: (list 6 principal),
    project-id: (optional uint),
    selected-tracks: (list 3 (string-ascii 64))
  }
)

;; Project submissions
(define-map project-submissions
  { event-id: uint, project-id: uint }
  {
    team-id: uint,
    title: (string-utf8 128),
    description: (string-utf8 512),
    submitted-at: uint,
    repo-url: (string-utf8 256),
    demo-url: (optional (string-utf8 256)),
    tracks: (list 3 (string-ascii 64)),
    tech-stack: (list 8 (string-ascii 32)),
    status: (string-ascii 16),  ;; "submitted", "qualified", "disqualified"
    final-score: (optional uint),
    ranking: (optional uint)
  }
)

;; Hackathon judges
(define-map event-judges
  { event-id: uint, judge: principal }
  {
    name: (string-utf8 64),
    expertise: (list 3 (string-ascii 32)),
    added-at: uint,
    status: (string-ascii 16),  ;; "invited", "active"
    projects-scored: uint
  }
)

;; Judge evaluations
(define-map project-evaluations
  { event-id: uint, project-id: uint, judge: principal }
  {
    innovation-score: uint,      ;; 1-10
    technical-score: uint,       ;; 1-10
    presentation-score: uint,    ;; 1-10
    feedback: (string-utf8 256),
    submitted-at: uint,
    total-score: uint
  }
)

;; Hackathon prizes
(define-map event-prizes
  { event-id: uint, prize-id: uint }
  {
    title: (string-utf8 64),
    track: (optional (string-ascii 64)),
    amount: uint,
    winner-project-id: (optional uint),
    claimed: bool
  }
)

;; Next available IDs
(define-data-var next-event-id uint u1)
(define-map next-team-id { event-id: uint } { id: uint })
(define-map next-project-id { event-id: uint } { id: uint })
(define-map next-prize-id { event-id: uint } { id: uint })

;; Create a new hackathon event
(define-public (create-hackathon
                (name (string-utf8 128))
                (description (string-utf8 512))
                (registration-start uint)
                (registration-end uint)
                (event-start uint)
                (event-end uint)
                (submission-deadline uint)
                (tracks (list 5 (string-ascii 64)))
                (prize-pool uint)
                (max-team-size uint)
                (max-hackers uint))
  (let
    ((event-id (var-get next-event-id)))
    
    ;; Validate parameters
    (asserts! (> (len tracks) u0) ERR-INVALID-INPUT)
    (asserts! (< registration-start registration-end) ERR-INVALID-INPUT)
    (asserts! (< registration-end event-start) ERR-INVALID-INPUT)
    (asserts! (< event-start event-end) ERR-INVALID-INPUT)
    (asserts! (<= event-end submission-deadline) ERR-INVALID-INPUT)
    (asserts! (> max-team-size u0) ERR-INVALID-INPUT)
    (asserts! (> max-hackers u0) ERR-INVALID-INPUT)
    (asserts! (> prize-pool u0) ERR-INVALID-INPUT)
    
    ;; Create the hackathon event
    (map-set coding-events
      { event-id: event-id }
      {
        name: name,
        description: description,
        organizer: tx-sender,
        created-at: block-height,
        registration-start: registration-start,
        registration-end: registration-end,
        event-start: event-start,
        event-end: event-end,
        submission-deadline: submission-deadline,
        tracks: tracks,
        prize-pool: prize-pool,
        max-team-size: max-team-size,
        max-hackers: max-hackers,
        current-hackers: u0,
        status: "upcoming"
      }
    )
    
    ;; Initialize counters
    (map-set next-team-id { event-id: event-id } { id: u1 })
    (map-set next-project-id { event-id: event-id } { id: u1 })
    (map-set next-prize-id { event-id: event-id } { id: u1 })
    
    ;; Fund the prize pool
    (try! (stx-transfer? prize-pool tx-sender (as-contract tx-sender)))
    
    ;; Increment event ID counter
    (var-set next-event-id (+ event-id u1))
    
    (ok event-id)
  )
)

;; Register as a hacker
(define-public (register-hacker
                (event-id uint)
                (skills (list 5 (string-ascii 32))))
  (let
    ((event (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND)))
    
    ;; Validate
    (asserts! (is-eq (get status event) "registration") ERR-INVALID-STATUS)
    (asserts! (< (get current-hackers event) (get max-hackers event)) ERR-MAX-REACHED)
    (asserts! (>= block-height (get registration-start event)) ERR-DEADLINE-PASSED)
    (asserts! (<= block-height (get registration-end event)) ERR-DEADLINE-PASSED)
    (asserts! (is-none (map-get? hackers { event-id: event-id, hacker: tx-sender })) ERR-ALREADY-EXISTS)
    
    ;; Register hacker
    (map-set hackers
      { event-id: event-id, hacker: tx-sender }
      {
        registered-at: block-height,
        team-id: none,
        skills: skills,
        status: "registered"
      }
    )
    
    ;; Update hacker count
    (map-set coding-events
      { event-id: event-id }
      (merge event { current-hackers: (+ (get current-hackers event) u1) })
    )
    
    (ok true)
  )
)

;; Create a hackathon team
(define-public (create-team
                (event-id uint)
                (name (string-utf8 64))
                (description (string-utf8 256))
                (selected-tracks (list 3 (string-ascii 64))))
  (let
    ((event (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND))
     (hacker (unwrap! (map-get? hackers { event-id: event-id, hacker: tx-sender }) ERR-NOT-FOUND))
     (team-counter (unwrap! (map-get? next-team-id { event-id: event-id }) ERR-NOT-FOUND))
     (team-id (get id team-counter)))
    
    ;; Validate
    (asserts! (or (is-eq (get status event) "registration") (is-eq (get status event) "active")) ERR-INVALID-STATUS)
    (asserts! (is-none (get team-id hacker)) ERR-ALREADY-EXISTS)
    (asserts! (> (len selected-tracks) u0) ERR-INVALID-INPUT)
    
    ;; Create the team
    (map-set coding-teams
      { event-id: event-id, team-id: team-id }
      {
        name: name,
        description: description,
        created-at: block-height,
        captain: tx-sender,
        members: (list tx-sender),
        project-id: none,
        selected-tracks: selected-tracks
      }
    )
    
    ;; Update hacker record
    (map-set hackers
      { event-id: event-id, hacker: tx-sender }
      (merge hacker { team-id: (some team-id), status: "teamed" })
    )
    
    ;; Increment team ID counter
    (map-set next-team-id { event-id: event-id } { id: (+ team-id u1) })
    
    (ok team-id)
  )
)

;; Join a hackathon team
(define-public (join-team (event-id uint) (team-id uint))
  (let
    ((event (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND))
     (hacker (unwrap! (map-get? hackers { event-id: event-id, hacker: tx-sender }) ERR-NOT-FOUND))
     (team (unwrap! (map-get? coding-teams { event-id: event-id, team-id: team-id }) ERR-NOT-FOUND)))
    
    ;; Validate
    (asserts! (or (is-eq (get status event) "registration") (is-eq (get status event) "active")) ERR-INVALID-STATUS)
    (asserts! (is-none (get team-id hacker)) ERR-ALREADY-EXISTS)
    (asserts! (< (len (get members team)) (get max-team-size event)) ERR-MAX-REACHED)
    
    ;; Add member to team
    (let
      ((updated-members (unwrap! (as-max-len? (append (get members team) tx-sender) u6) ERR-MAX-REACHED)))
      
      (map-set coding-teams
        { event-id: event-id, team-id: team-id }
        (merge team { members: updated-members })
      )
      
      ;; Update hacker record
      (map-set hackers
        { event-id: event-id, hacker: tx-sender }
        (merge hacker { team-id: (some team-id), status: "teamed" })
      )
      
      (ok true)
    )
  )
)

;; Submit a hackathon project
(define-public (submit-project
                (event-id uint)
                (team-id uint)
                (title (string-utf8 128))
                (description (string-utf8 512))
                (repo-url (string-utf8 256))
                (demo-url (optional (string-utf8 256)))
                (tracks (list 3 (string-ascii 64)))
                (tech-stack (list 8 (string-ascii 32))))
  (let
    ((event (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND))
     (team (unwrap! (map-get? coding-teams { event-id: event-id, team-id: team-id }) ERR-NOT-FOUND))
     (project-counter (unwrap! (map-get? next-project-id { event-id: event-id }) ERR-NOT-FOUND))
     (project-id (get id project-counter)))
    
    ;; Validate
    (asserts! (is-team-member tx-sender (get members team)) ERR-UNAUTHORIZED)
    (asserts! (or (is-eq (get status event) "active") 
                 (<= block-height (get submission-deadline event))) ERR-INVALID-STATUS)
    (asserts! (is-none (get project-id team)) ERR-ALREADY-EXISTS)
    (asserts! (> (len tracks) u0) ERR-INVALID-INPUT)
    
    ;; Create the project submission
    (map-set project-submissions
      { event-id: event-id, project-id: project-id }
      {
        team-id: team-id,
        title: title,
        description: description,
        submitted-at: block-height,
        repo-url: repo-url,
        demo-url: demo-url,
        tracks: tracks,
        tech-stack: tech-stack,
        status: "submitted",
        final-score: none,
        ranking: none
      }
    )
    
    ;; Update team record
    (map-set coding-teams
      { event-id: event-id, team-id: team-id }
      (merge team { project-id: (some project-id) })
    )
    
    ;; Increment project ID counter
    (map-set next-project-id { event-id: event-id } { id: (+ project-id u1) })
    
    (ok project-id)
  )
)

;; Check if a principal is a team member
(define-private (is-team-member (member principal) (members (list 6 principal)))
  (get found (fold check-member members { target: member, found: false }))
)

(define-private (check-member (current principal) (acc { target: principal, found: bool }))
  (if (get found acc) acc { target: (get target acc), found: (is-eq current (get target acc)) })
)

;; Add a judge to hackathon
(define-public (add-judge
                (event-id uint)
                (judge principal)
                (name (string-utf8 64))
                (expertise (list 3 (string-ascii 32))))
  (let
    ((event (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND)))
    
    ;; Validate
    (asserts! (is-eq tx-sender (get organizer event)) ERR-UNAUTHORIZED)
    (asserts! (> (len expertise) u0) ERR-INVALID-INPUT)
    
    ;; Add the judge
    (map-set event-judges
      { event-id: event-id, judge: judge }
      {
        name: name,
        expertise: expertise,
        added-at: block-height,
        status: "invited",
        projects-scored: u0
      }
    )
    
    (ok true)
  )
)

;; Submit project evaluation
(define-public (evaluate-project
                (event-id uint)
                (project-id uint)
                (innovation-score uint)
                (technical-score uint)
                (presentation-score uint)
                (feedback (string-utf8 256)))
  (let
    ((event (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND))
     (judge-data (unwrap! (map-get? event-judges { event-id: event-id, judge: tx-sender }) ERR-NOT-FOUND))
     (project (unwrap! (map-get? project-submissions { event-id: event-id, project-id: project-id }) ERR-NOT-FOUND)))
    
    ;; Validate
    (asserts! (is-eq (get status event) "judging") ERR-INVALID-STATUS)
    (asserts! (is-eq (get status judge-data) "active") ERR-INVALID-STATUS)
    (asserts! (and (<= innovation-score u10) (>= innovation-score u1)) ERR-INVALID-INPUT)
    (asserts! (and (<= technical-score u10) (>= technical-score u1)) ERR-INVALID-INPUT)
    (asserts! (and (<= presentation-score u10) (>= presentation-score u1)) ERR-INVALID-INPUT)
    
    ;; Calculate total score
    (let
      ((total-score (+ (+ innovation-score technical-score) presentation-score)))
      
      ;; Record the evaluation
      (map-set project-evaluations
        { event-id: event-id, project-id: project-id, judge: tx-sender }
        {
          innovation-score: innovation-score,
          technical-score: technical-score,
          presentation-score: presentation-score,
          feedback: feedback,
          submitted-at: block-height,
          total-score: total-score
        }
      )
      
      ;; Update judge's scored count
      (map-set event-judges
        { event-id: event-id, judge: tx-sender }
        (merge judge-data { projects-scored: (+ (get projects-scored judge-data) u1) })
      )
      
      (ok true)
    )
  )
)

;; Add a hackathon prize
(define-public (add-prize
                (event-id uint)
                (title (string-utf8 64))
                (track (optional (string-ascii 64)))
                (amount uint))
  (let
    ((event (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND))
     (prize-counter (unwrap! (map-get? next-prize-id { event-id: event-id }) ERR-NOT-FOUND))
     (prize-id (get id prize-counter)))
    
    ;; Validate
    (asserts! (is-eq tx-sender (get organizer event)) ERR-UNAUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-INPUT)
    
    ;; Create the prize
    (map-set event-prizes
      { event-id: event-id, prize-id: prize-id }
      {
        title: title,
        track: track,
        amount: amount,
        winner-project-id: none,
        claimed: false
      }
    )
    
    ;; Increment prize ID counter
    (map-set next-prize-id { event-id: event-id } { id: (+ prize-id u1) })
    
    (ok prize-id)
  )
)

;; Claim a hackathon prize
(define-public (claim-prize (event-id uint) (prize-id uint))
  (let
    ((event (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND))
     (prize (unwrap! (map-get? event-prizes { event-id: event-id, prize-id: prize-id }) ERR-NOT-FOUND))
     (project-id (unwrap! (get winner-project-id prize) ERR-NOT-FOUND))
     (project (unwrap! (map-get? project-submissions { event-id: event-id, project-id: project-id }) ERR-NOT-FOUND))
     (team (unwrap! (map-get? coding-teams { event-id: event-id, team-id: (get team-id project) }) ERR-NOT-FOUND)))
    
    ;; Validate
    (asserts! (is-eq (get status event) "completed") ERR-INVALID-STATUS)
    (asserts! (not (get claimed prize)) ERR-ALREADY-EXISTS)
    (asserts! (is-team-member tx-sender (get members team)) ERR-UNAUTHORIZED)
    
    ;; Mark prize as claimed
    (map-set event-prizes
      { event-id: event-id, prize-id: prize-id }
      (merge prize { claimed: true })
    )
    
    ;; Transfer prize funds
    (try! (as-contract (stx-transfer? (get amount prize) tx-sender tx-sender)))
    
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-hackathon-details (event-id uint))
  (ok (unwrap! (map-get? coding-events { event-id: event-id }) ERR-NOT-FOUND))
)

(define-read-only (get-hacker-details (event-id uint) (hacker principal))
  (ok (unwrap! (map-get? hackers { event-id: event-id, hacker: hacker }) ERR-NOT-FOUND))
)

(define-read-only (get-team-details (event-id uint) (team-id uint))
  (ok (unwrap! (map-get? coding-teams { event-id: event-id, team-id: team-id }) ERR-NOT-FOUND))
)

(define-read-only (get-project-details (event-id uint) (project-id uint))
  (ok (unwrap! (map-get? project-submissions { event-id: event-id, project-id: project-id }) ERR-NOT-FOUND))
)