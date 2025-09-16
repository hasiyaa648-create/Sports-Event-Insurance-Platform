;; Player Injury Tracker Contract
;; Monitors key player availability and injury status for sports event insurance
;; Integrates with sports databases for automated coverage triggers

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_PLAYER_NOT_FOUND (err u404))
(define-constant ERR_INVALID_DATA (err u400))
(define-constant ERR_EVENT_NOT_FOUND (err u405))
(define-constant ERR_TEAM_NOT_FOUND (err u406))
(define-constant ERR_PLAYER_EXISTS (err u409))
(define-constant ERR_INSUFFICIENT_BALANCE (err u402))

;; Injury severity levels
(define-constant SEVERITY_MINOR u1)
(define-constant SEVERITY_MODERATE u2)
(define-constant SEVERITY_MAJOR u3)
(define-constant SEVERITY_SEASON_ENDING u4)

;; Player importance levels
(define-constant IMPORTANCE_REGULAR u1)
(define-constant IMPORTANCE_KEY u2)
(define-constant IMPORTANCE_STAR u3)
(define-constant IMPORTANCE_SUPERSTAR u4)

;; Data Variables
(define-data-var tracker-admin principal CONTRACT_OWNER)
(define-data-var next-player-id uint u1)
(define-data-var next-team-id uint u1)
(define-data-var injury-report-fee uint u50000)

;; Player Information Structure
(define-map players
  { player-id: uint }
  {
    name: (string-ascii 50),
    team-id: uint,
    position: (string-ascii 20),
    importance-level: uint,
    jersey-number: uint,
    active-status: bool,
    contract-value: uint,
    games-played: uint,
    key-stats: (string-ascii 100)
  }
)

;; Team Information Structure
(define-map teams
  { team-id: uint }
  {
    name: (string-ascii 40),
    sport: (string-ascii 20),
    league: (string-ascii 30),
    city: (string-ascii 30),
    active-players: uint,
    key-players: (list 10 uint)
  }
)

;; Injury Reports Structure
(define-map injury-reports
  { player-id: uint, report-id: uint }
  {
    injury-type: (string-ascii 20),
    severity: uint,
    affected-body-part: (string-ascii 20),
    expected-recovery-time: uint,
    report-date: uint,
    reporter: principal,
    medical-cleared: bool,
    return-date: (optional uint)
  }
)

;; Event Key Players Mapping
(define-map event-key-players
  { event-id: uint }
  {
    team1-key-players: (list 5 uint),
    team2-key-players: (list 5 uint),
    minimum-key-players: uint,
    coverage-threshold: uint
  }
)

;; Player Availability Status
(define-map player-availability
  { player-id: uint }
  {
    available: bool,
    last-updated: uint,
    injury-status: (string-ascii 20),
    expected-return: (optional uint),
    fitness-level: uint
  }
)

;; Authorized Medical Reporters
(define-map authorized-medical-staff
  { reporter: principal }
  {
    active: bool,
    specialty: (string-ascii 30),
    verified: bool,
    reports-submitted: uint
  }
)

;; Historical Player Performance
(define-map player-performance
  { player-id: uint, season: uint }
  {
    games-played: uint,
    injury-days: uint,
    performance-rating: uint,
    market-value: uint
  }
)

;; Public Functions

;; Register a new team
(define-public (register-team 
    (team-name (string-ascii 40))
    (sport (string-ascii 20))
    (league (string-ascii 30))
    (city (string-ascii 30))
  )
  (let
    (
      (team-id (var-get next-team-id))
    )
    (asserts! (is-eq tx-sender (var-get tracker-admin)) ERR_UNAUTHORIZED)
    
    (map-set teams
      { team-id: team-id }
      {
        name: team-name,
        sport: sport,
        league: league,
        city: city,
        active-players: u0,
        key-players: (list)
      }
    )
    
    (var-set next-team-id (+ team-id u1))
    (ok team-id)
  )
)

;; Register a new player
(define-public (register-player
    (name (string-ascii 50))
    (team-id uint)
    (position (string-ascii 20))
    (importance-level uint)
    (jersey-number uint)
    (contract-value uint)
  )
  (let
    (
      (player-id (var-get next-player-id))
      (team-data (unwrap! (map-get? teams { team-id: team-id }) ERR_TEAM_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (var-get tracker-admin)) ERR_UNAUTHORIZED)
    (asserts! (<= importance-level IMPORTANCE_SUPERSTAR) ERR_INVALID_DATA)
    (asserts! (> jersey-number u0) ERR_INVALID_DATA)
    
    (map-set players
      { player-id: player-id }
      {
        name: name,
        team-id: team-id,
        position: position,
        importance-level: importance-level,
        jersey-number: jersey-number,
        active-status: true,
        contract-value: contract-value,
        games-played: u0,
        key-stats: ""
      }
    )
    
    ;; Initialize player availability
    (map-set player-availability
      { player-id: player-id }
      {
        available: true,
        last-updated: stacks-block-height,
        injury-status: "healthy",
        expected-return: none,
        fitness-level: u100
      }
    )
    
    ;; Update team player count
    (map-set teams
      { team-id: team-id }
      (merge team-data { active-players: (+ (get active-players team-data) u1) })
    )
    
    (var-set next-player-id (+ player-id u1))
    (ok player-id)
  )
)

;; Report player injury
(define-public (report-injury
    (player-id uint)
    (injury-type (string-ascii 20))
    (severity uint)
    (affected-body-part (string-ascii 20))
    (expected-recovery-time uint)
  )
  (let
    (
      (report-id stacks-block-height)
      (player-data (unwrap! (map-get? players { player-id: player-id }) ERR_PLAYER_NOT_FOUND))
    )
    (asserts! (is-authorized-medical-staff tx-sender) ERR_UNAUTHORIZED)
    (asserts! (and (>= severity SEVERITY_MINOR) (<= severity SEVERITY_SEASON_ENDING)) ERR_INVALID_DATA)
    
    ;; Record injury report
    (map-set injury-reports
      { player-id: player-id, report-id: report-id }
      {
        injury-type: injury-type,
        severity: severity,
        affected-body-part: affected-body-part,
        expected-recovery-time: expected-recovery-time,
        report-date: stacks-block-height,
        reporter: tx-sender,
        medical-cleared: false,
        return-date: none
      }
    )
    
    ;; Update player availability based on injury severity
    (map-set player-availability
      { player-id: player-id }
      {
        available: (if (< severity SEVERITY_MAJOR) true false),
        last-updated: stacks-block-height,
        injury-status: injury-type,
        expected-return: (if (> expected-recovery-time u0) 
                          (some (+ stacks-block-height expected-recovery-time)) 
                          none),
        fitness-level: (calculate-fitness-after-injury severity)
      }
    )
    
    (ok report-id)
  )
)

;; Update player recovery status
(define-public (update-recovery-status (player-id uint) (report-id uint) (medical-cleared bool))
  (let
    (
      (injury-data (unwrap! (map-get? injury-reports { player-id: player-id, report-id: report-id }) ERR_PLAYER_NOT_FOUND))
    )
    (asserts! (is-authorized-medical-staff tx-sender) ERR_UNAUTHORIZED)
    
    ;; Update injury report
    (map-set injury-reports
      { player-id: player-id, report-id: report-id }
      (merge injury-data {
        medical-cleared: medical-cleared,
        return-date: (if medical-cleared (some stacks-block-height) none)
      })
    )
    
    ;; Update player availability if medically cleared
    (if medical-cleared
      (map-set player-availability
        { player-id: player-id }
        {
          available: true,
          last-updated: stacks-block-height,
          injury-status: "recovered",
          expected-return: none,
          fitness-level: u90 ;; Reduced fitness initially after recovery
        }
      )
      true
    )
    
    (ok true)
  )
)

;; Set key players for an event
(define-public (set-event-key-players
    (event-id uint)
    (team1-key-players (list 5 uint))
    (team2-key-players (list 5 uint))
    (minimum-key-players uint)
  )
  (begin
    (asserts! (is-eq tx-sender (var-get tracker-admin)) ERR_UNAUTHORIZED)
    (asserts! (> minimum-key-players u0) ERR_INVALID_DATA)
    
    (map-set event-key-players
      { event-id: event-id }
      {
        team1-key-players: team1-key-players,
        team2-key-players: team2-key-players,
        minimum-key-players: minimum-key-players,
        coverage-threshold: (calculate-coverage-threshold minimum-key-players)
      }
    )
    
    (ok true)
  )
)

;; Authorize medical staff
(define-public (authorize-medical-staff
    (reporter principal)
    (specialty (string-ascii 30))
  )
  (begin
    (asserts! (is-eq tx-sender (var-get tracker-admin)) ERR_UNAUTHORIZED)
    
    (map-set authorized-medical-staff
      { reporter: reporter }
      {
        active: true,
        specialty: specialty,
        verified: true,
        reports-submitted: u0
      }
    )
    
    (ok true)
  )
)

;; Update player performance data
(define-public (update-player-performance
    (player-id uint)
    (season uint)
    (games-played uint)
    (injury-days uint)
    (performance-rating uint)
    (market-value uint)
  )
  (begin
    (asserts! (is-eq tx-sender (var-get tracker-admin)) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? players { player-id: player-id })) ERR_PLAYER_NOT_FOUND)
    (asserts! (<= performance-rating u100) ERR_INVALID_DATA)
    
    (map-set player-performance
      { player-id: player-id, season: season }
      {
        games-played: games-played,
        injury-days: injury-days,
        performance-rating: performance-rating,
        market-value: market-value
      }
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get player information
(define-read-only (get-player-info (player-id uint))
  (map-get? players { player-id: player-id })
)

;; Get player availability status
(define-read-only (get-player-availability (player-id uint))
  (map-get? player-availability { player-id: player-id })
)

;; Get team information
(define-read-only (get-team-info (team-id uint))
  (map-get? teams { team-id: team-id })
)

;; Get injury report details
(define-read-only (get-injury-report (player-id uint) (report-id uint))
  (map-get? injury-reports { player-id: player-id, report-id: report-id })
)

;; Check if event should be cancelled due to key player injuries
(define-read-only (check-event-cancellation-trigger (event-id uint))
  (let
    (
      (event-data (unwrap! (map-get? event-key-players { event-id: event-id }) (err u404)))
    )
    (let
      (
        (team1-available (count-available-key-players (get team1-key-players event-data)))
        (team2-available (count-available-key-players (get team2-key-players event-data)))
        (min-required (get minimum-key-players event-data))
      )
      (ok (or 
        (< team1-available min-required)
        (< team2-available min-required)
      ))
    )
  )
)

;; Get event key players configuration
(define-read-only (get-event-key-players (event-id uint))
  (map-get? event-key-players { event-id: event-id })
)

;; Calculate team injury impact
(define-read-only (get-team-injury-impact (team-id uint))
  (let
    (
      (team-data (unwrap! (map-get? teams { team-id: team-id }) (err u404)))
    )
    (ok (calculate-team-impact (get key-players team-data)))
  )
)

;; Get player performance history
(define-read-only (get-player-performance (player-id uint) (season uint))
  (map-get? player-performance { player-id: player-id, season: season })
)

;; Private Functions

;; Check if medical staff is authorized
(define-private (is-authorized-medical-staff (reporter principal))
  (match (map-get? authorized-medical-staff { reporter: reporter })
    staff-data (and (get active staff-data) (get verified staff-data))
    false
  )
)

;; Calculate fitness level after injury
(define-private (calculate-fitness-after-injury (severity uint))
  (if (is-eq severity SEVERITY_MINOR)
    u95
    (if (is-eq severity SEVERITY_MODERATE)
      u80
      (if (is-eq severity SEVERITY_MAJOR)
        u60
        u20 ;; Season-ending injury
      )
    )
  )
)

;; Count available key players from list
(define-private (count-available-key-players (player-list (list 5 uint)))
  (fold count-if-available player-list u0)
)

;; Helper function for counting available players
(define-private (count-if-available (player-id uint) (count uint))
  (match (map-get? player-availability { player-id: player-id })
    availability-data
      (if (get available availability-data)
        (+ count u1)
        count
      )
    count
  )
)

;; Calculate coverage threshold based on minimum key players
(define-private (calculate-coverage-threshold (min-players uint))
  (* min-players u2) ;; Coverage threshold is twice the minimum
)

;; Calculate team impact based on injured key players
(define-private (calculate-team-impact (key-players (list 10 uint)))
  (fold sum-impact-values key-players u0)
)

;; Sum impact values for team calculation
(define-private (sum-impact-values (player-id uint) (total-impact uint))
  (match (map-get? player-availability { player-id: player-id })
    availability
      (if (not (get available availability))
        (match (map-get? players { player-id: player-id })
          player-data (+ total-impact (* (get importance-level player-data) u10))
          total-impact
        )
        total-impact
      )
    total-impact
  )
)
