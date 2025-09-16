;; Weather Venue Oracle Contract
;; Monitors weather conditions and venue status for sports event insurance
;; Provides real-time data feeds for parametric insurance triggers

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_INVALID_EVENT (err u404))
(define-constant ERR_INVALID_DATA (err u400))
(define-constant ERR_EVENT_EXISTS (err u409))
(define-constant ERR_VENUE_NOT_FOUND (err u410))
(define-constant ERR_OUTDATED_DATA (err u411))

;; Weather condition thresholds
(define-constant MIN_TEMPERATURE -20)
(define-constant MAX_TEMPERATURE 50)
(define-constant MAX_PRECIPITATION u100)
(define-constant MAX_WIND_SPEED u60)
(define-constant MIN_VISIBILITY u100)

;; Data Variables
(define-data-var oracle-admin principal CONTRACT_OWNER)
(define-data-var data-update-fee uint u100000)
(define-data-var venue-count uint u0)

;; Weather Data Structure
(define-map weather-data
  { event-id: uint }
  {
    temperature: int,
    precipitation: uint,
    wind-speed: uint,
    visibility: uint,
    humidity: uint,
    condition: (string-ascii 20),
    last-updated: uint,
    reporter: principal
  }
)

;; Venue Status Structure
(define-map venue-status
  { venue-id: uint }
  {
    name: (string-ascii 50),
    operational: bool,
    capacity: uint,
    current-capacity: uint,
    safety-status: (string-ascii 20),
    last-inspection: uint,
    maintenance-scheduled: bool,
    address: (string-ascii 100)
  }
)

;; Event-Venue Mapping
(define-map event-venue
  { event-id: uint }
  { venue-id: uint, sport-type: (string-ascii 20) }
)

;; Weather Threshold Configuration
(define-map weather-thresholds
  { event-id: uint }
  {
    min-temp: int,
    max-temp: int,
    max-precipitation: uint,
    max-wind: uint,
    min-visibility: uint
  }
)

;; Authorized Oracle Reporters
(define-map authorized-reporters
  { reporter: principal }
  { active: bool, reputation: uint }
)

;; Weather Alert History
(define-map weather-alerts
  { event-id: uint, alert-id: uint }
  {
    alert-type: (string-ascii 20),
    severity: uint,
    timestamp: uint,
    resolved: bool
  }
)

;; Public Functions

;; Register a new venue with detailed information
(define-public (register-venue (venue-name (string-ascii 50)) (capacity uint) (address (string-ascii 100)))
  (let
    (
      (venue-id (+ (var-get venue-count) u1))
    )
    (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR_UNAUTHORIZED)
    (asserts! (> capacity u0) ERR_INVALID_DATA)
    
    (map-set venue-status
      { venue-id: venue-id }
      {
        name: venue-name,
        operational: true,
        capacity: capacity,
        current-capacity: capacity,
        safety-status: "excellent",
        last-inspection: stacks-block-height,
        maintenance-scheduled: false,
        address: address
      }
    )
    
    (var-set venue-count venue-id)
    (ok venue-id)
  )
)

;; Associate an event with a venue and sport type
(define-public (register-event-venue (event-id uint) (venue-id uint) (sport-type (string-ascii 20)))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? venue-status { venue-id: venue-id })) ERR_VENUE_NOT_FOUND)
    (asserts! (is-none (map-get? event-venue { event-id: event-id })) ERR_EVENT_EXISTS)
    
    (map-set event-venue
      { event-id: event-id }
      { venue-id: venue-id, sport-type: sport-type }
    )
    
    ;; Set default weather thresholds based on sport type
    (map-set weather-thresholds
      { event-id: event-id }
      (get-default-thresholds sport-type)
    )
    
    (ok true)
  )
)

;; Update weather data for a specific event
(define-public (update-weather-data 
    (event-id uint) 
    (temperature int) 
    (precipitation uint) 
    (wind-speed uint) 
    (visibility uint) 
    (humidity uint) 
    (condition (string-ascii 20))
  )
  (begin
    (asserts! (is-reporter-authorized tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? event-venue { event-id: event-id })) ERR_INVALID_EVENT)
    (asserts! (and (>= temperature MIN_TEMPERATURE) (<= temperature MAX_TEMPERATURE)) ERR_INVALID_DATA)
    (asserts! (<= precipitation MAX_PRECIPITATION) ERR_INVALID_DATA)
    (asserts! (<= wind-speed MAX_WIND_SPEED) ERR_INVALID_DATA)
    (asserts! (>= visibility u0) ERR_INVALID_DATA)
    (asserts! (<= humidity u100) ERR_INVALID_DATA)
    
    (map-set weather-data
      { event-id: event-id }
      {
        temperature: temperature,
        precipitation: precipitation,
        wind-speed: wind-speed,
        visibility: visibility,
        humidity: humidity,
        condition: condition,
        last-updated: stacks-block-height,
        reporter: tx-sender
      }
    )
    
    ;; Check for weather alerts
    (try! (check-weather-alerts event-id))
    
    (ok true)
  )
)

;; Update venue operational status
(define-public (update-venue-status 
    (venue-id uint) 
    (operational bool) 
    (current-capacity uint) 
    (safety-status (string-ascii 20))
  )
  (let
    (
      (venue-data (unwrap! (map-get? venue-status { venue-id: venue-id }) ERR_VENUE_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR_UNAUTHORIZED)
    (asserts! (<= current-capacity (get capacity venue-data)) ERR_INVALID_DATA)
    
    (map-set venue-status
      { venue-id: venue-id }
      (merge venue-data {
        operational: operational,
        current-capacity: current-capacity,
        safety-status: safety-status,
        last-inspection: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Schedule venue maintenance
(define-public (schedule-venue-maintenance (venue-id uint) (scheduled bool))
  (let
    (
      (venue-data (unwrap! (map-get? venue-status { venue-id: venue-id }) ERR_VENUE_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR_UNAUTHORIZED)
    
    (map-set venue-status
      { venue-id: venue-id }
      (merge venue-data { maintenance-scheduled: scheduled })
    )
    
    (ok true)
  )
)

;; Authorize a new oracle reporter
(define-public (authorize-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR_UNAUTHORIZED)
    
    (map-set authorized-reporters
      { reporter: reporter }
      { active: true, reputation: u100 }
    )
    
    (ok true)
  )
)

;; Revoke reporter authorization
(define-public (revoke-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get oracle-admin)) ERR_UNAUTHORIZED)
    
    (map-set authorized-reporters
      { reporter: reporter }
      { active: false, reputation: u0 }
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get weather data for an event
(define-read-only (get-weather-data (event-id uint))
  (map-get? weather-data { event-id: event-id })
)

;; Get venue status
(define-read-only (get-venue-status (venue-id uint))
  (map-get? venue-status { venue-id: venue-id })
)

;; Get event venue mapping
(define-read-only (get-event-venue (event-id uint))
  (map-get? event-venue { event-id: event-id })
)

;; Check if weather conditions trigger cancellation
(define-read-only (check-cancellation-trigger (event-id uint))
  (let
    (
      (weather (unwrap! (map-get? weather-data { event-id: event-id }) (err u404)))
      (thresholds (unwrap! (map-get? weather-thresholds { event-id: event-id }) (err u404)))
    )
    (ok (or
      (< (get temperature weather) (get min-temp thresholds))
      (> (get temperature weather) (get max-temp thresholds))
      (> (get precipitation weather) (get max-precipitation thresholds))
      (> (get wind-speed weather) (get max-wind thresholds))
      (< (get visibility weather) (get min-visibility thresholds))
    ))
  )
)

;; Check venue availability for event
(define-read-only (check-venue-availability (event-id uint))
  (let
    (
      (event-venue-data (unwrap! (map-get? event-venue { event-id: event-id }) (err u404)))
      (venue (unwrap! (map-get? venue-status { venue-id: (get venue-id event-venue-data) }) (err u404)))
    )
    (ok (and
      (get operational venue)
      (not (get maintenance-scheduled venue))
      (> (get current-capacity venue) u0)
    ))
  )
)

;; Get weather alert severity
(define-read-only (get-weather-severity (event-id uint))
  (let
    (
      (weather (unwrap! (map-get? weather-data { event-id: event-id }) (err u404)))
      (thresholds (unwrap! (map-get? weather-thresholds { event-id: event-id }) (err u404)))
    )
    (let
      (
        (temp-violation (if (or (< (get temperature weather) (get min-temp thresholds))
                               (> (get temperature weather) (get max-temp thresholds))) u3 u0))
        (precip-violation (if (> (get precipitation weather) (get max-precipitation thresholds)) u2 u0))
        (wind-violation (if (> (get wind-speed weather) (get max-wind thresholds)) u2 u0))
        (visibility-violation (if (< (get visibility weather) (get min-visibility thresholds)) u1 u0))
      )
      (ok (+ temp-violation precip-violation wind-violation visibility-violation))
    )
  )
)

;; Private Functions

;; Check if reporter is authorized
(define-private (is-reporter-authorized (reporter principal))
  (match (map-get? authorized-reporters { reporter: reporter })
    reporter-data (get active reporter-data)
    false
  )
)

;; Get default weather thresholds based on sport type
(define-private (get-default-thresholds (sport-type (string-ascii 20)))
  (if (is-eq sport-type "football")
    { min-temp: 5, max-temp: 45, max-precipitation: u5, max-wind: u25, min-visibility: u1000 }
    (if (is-eq sport-type "baseball")
      { min-temp: 10, max-temp: 40, max-precipitation: u2, max-wind: u20, min-visibility: u1500 }
      (if (is-eq sport-type "tennis")
        { min-temp: 15, max-temp: 35, max-precipitation: u1, max-wind: u15, min-visibility: u2000 }
        ;; Default thresholds for other sports
        { min-temp: 0, max-temp: 40, max-precipitation: u10, max-wind: u30, min-visibility: u500 }
      )
    )
  )
)

;; Check and create weather alerts
(define-private (check-weather-alerts (event-id uint))
  (let
    (
      (severity-result (try! (get-weather-severity event-id)))
    )
    (if (> severity-result u2)
      ;; Create high severity alert
      (map-set weather-alerts
        { event-id: event-id, alert-id: stacks-block-height }
        {
          alert-type: "severe-weather",
          severity: severity-result,
          timestamp: stacks-block-height,
          resolved: false
        }
      )
      true
    )
    (ok true)
  )
)
