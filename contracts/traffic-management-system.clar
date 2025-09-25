;; Traffic Management System
;; Monitor traffic patterns, adjust congestion pricing, and optimize traffic flow

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-INPUT (err u102))
(define-constant ERR-SENSOR-OFFLINE (err u103))
(define-constant ERR-ZONE-NOT-ACTIVE (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-INVALID-PRICING (err u106))
(define-constant ERR-INCIDENT-ACTIVE (err u107))
(define-constant ERR-ALREADY-EXISTS (err u108))
(define-constant ERR-CALIBRATION-FAILED (err u109))
(define-constant ERR-EMERGENCY-MODE (err u110))

;; Data Variables
(define-data-var next-sensor-id uint u1)
(define-data-var next-zone-id uint u1)
(define-data-var next-incident-id uint u1)
(define-data-var base-congestion-rate uint u1000000) ;; 1 STX base rate
(define-data-var emergency-mode-active bool false)
(define-data-var system-maintenance bool false)
(define-data-var revenue-pool uint u0)

;; Data Maps

;; IoT Traffic Sensors
(define-map traffic-sensors
    { sensor-id: uint }
    {
        location: (string-ascii 100),
        sensor-type: (string-ascii 30), ;; "traffic-counter", "speed-detector", "air-quality"
        status: (string-ascii 20), ;; "active", "offline", "maintenance", "calibrating"
        last-reading: uint,
        reading-timestamp: uint,
        accuracy-score: uint, ;; 0-100
        installation-date: uint,
        maintenance-due: uint,
        operator: principal
    }
)

;; Real-time sensor data readings
(define-map sensor-readings
    { sensor-id: uint, timestamp: uint }
    {
        vehicle-count: uint,
        average-speed: uint,
        congestion-level: uint, ;; 0-100 scale
        air-quality-index: uint,
        noise-level: uint,
        weather-condition: (string-ascii 20),
        validation-score: uint
    }
)

;; Congestion pricing zones
(define-map congestion-zones
    { zone-id: uint }
    {
        name: (string-ascii 50),
        boundaries: (string-ascii 200), ;; Simplified coordinate representation
        base-price: uint,
        current-multiplier: uint, ;; Percentage multiplier (100 = 1.0x)
        peak-multiplier: uint,
        off-peak-multiplier: uint,
        is-active: bool,
        vehicle-capacity: uint,
        current-occupancy: uint,
        revenue-generated: uint
    }
)

;; Traffic incidents and emergencies
(define-map traffic-incidents
    { incident-id: uint }
    {
        location: (string-ascii 100),
        incident-type: (string-ascii 50), ;; "accident", "construction", "emergency", "weather"
        severity: (string-ascii 20), ;; "low", "medium", "high", "critical"
        status: (string-ascii 20), ;; "reported", "responding", "resolved"
        reporter: principal,
        response-team: (optional principal),
        reported-time: uint,
        estimated-duration: uint,
        resolution-time: (optional uint),
        affected-zones: (list 5 uint)
    }
)

;; Dynamic traffic signal timing
(define-map traffic-signals
    { signal-id: uint }
    {
        location: (string-ascii 100),
        current-timing: uint, ;; Seconds per cycle
        optimal-timing: uint,
        last-optimization: uint,
        traffic-flow-score: uint, ;; 0-100
        connected-sensors: (list 4 uint),
        override-active: bool,
        emergency-priority: bool
    }
)

;; Vehicle tracking (anonymous)
(define-map vehicle-sessions
    { session-id: uint }
    {
        vehicle-type: (string-ascii 20), ;; "car", "truck", "bus", "motorcycle", "emergency"
        entry-zone: uint,
        entry-time: uint,
        exit-zone: (optional uint),
        exit-time: (optional uint),
        total-fee: uint,
        route-efficiency: uint,
        emissions-category: (string-ascii 10) ;; "low", "medium", "high"
    }
)

;; Revenue tracking and distribution
(define-map zone-revenue
    { zone-id: uint, date: uint }
    {
        total-collected: uint,
        vehicle-count: uint,
        average-occupancy: uint,
        peak-revenue: uint,
        off-peak-revenue: uint
    }
)

;; System administrators and operators
(define-map system-operators
    { operator: principal }
    {
        name: (string-ascii 50),
        role: (string-ascii 30), ;; "admin", "traffic-engineer", "sensor-tech", "emergency-responder"
        authorized-zones: (list 10 uint),
        permissions: (list 5 (string-ascii 20)),
        active-status: bool,
        last-activity: uint
    }
)

;; Environmental impact tracking
(define-map environmental-data
    { zone-id: uint, date: uint }
    {
        emissions-reduction: uint, ;; Percentage
        air-quality-improvement: uint,
        noise-reduction: uint,
        energy-savings: uint,
        sustainability-score: uint
    }
)

;; Read-only functions

;; Get sensor information and status
(define-read-only (get-sensor-info (sensor-id uint))
    (map-get? traffic-sensors { sensor-id: sensor-id })
)

;; Get latest sensor reading
(define-read-only (get-latest-reading (sensor-id uint))
    (match (map-get? traffic-sensors { sensor-id: sensor-id })
        sensor-data
        (map-get? sensor-readings { sensor-id: sensor-id, timestamp: (get reading-timestamp sensor-data) })
        none
    )
)

;; Get congestion zone details
(define-read-only (get-zone-info (zone-id uint))
    (map-get? congestion-zones { zone-id: zone-id })
)

;; Calculate current zone pricing
(define-read-only (get-current-zone-price (zone-id uint))
    (match (get-zone-info zone-id)
        zone-data
        (let ((base-price (get base-price zone-data))
              (multiplier (get current-multiplier zone-data)))
            (some (/ (* base-price multiplier) u100))
        )
        none
    )
)

;; Get traffic incident details
(define-read-only (get-incident-info (incident-id uint))
    (map-get? traffic-incidents { incident-id: incident-id })
)

;; Check if zone is currently congested
(define-read-only (is-zone-congested (zone-id uint))
    (match (get-zone-info zone-id)
        zone-data
        (let ((occupancy (get current-occupancy zone-data))
              (capacity (get vehicle-capacity zone-data)))
            (> (/ (* occupancy u100) capacity) u70) ;; >70% occupancy = congested
        )
        false
    )
)

;; Get system status
(define-read-only (get-system-status)
    {
        emergency-mode: (var-get emergency-mode-active),
        maintenance-mode: (var-get system-maintenance),
        total-revenue: (var-get revenue-pool),
        active-sensors: u0, ;; Would be calculated
        active-incidents: u0 ;; Would be calculated
    }
)

;; Check operator permissions
(define-read-only (has-permission (operator principal) (permission (string-ascii 20)))
    (match (map-get? system-operators { operator: operator })
        operator-data
        (is-some (index-of (get permissions operator-data) permission))
        false
    )
)

;; Public functions

;; Register new traffic sensor
(define-public (register-sensor (location (string-ascii 100)) (sensor-type (string-ascii 30)))
    (let ((sensor-id (var-get next-sensor-id)))
        ;; Check authorization
        (asserts! (has-permission tx-sender "manage-sensors") ERR-NOT-AUTHORIZED)
        
        ;; Validate input
        (asserts! (> (len location) u0) ERR-INVALID-INPUT)
        
        ;; Create sensor record
        (map-set traffic-sensors
            { sensor-id: sensor-id }
            {
                location: location,
                sensor-type: sensor-type,
                status: "calibrating",
                last-reading: u0,
                reading-timestamp: block-height,
                accuracy-score: u50,
                installation-date: block-height,
                maintenance-due: (+ block-height u52560), ;; ~1 year
                operator: tx-sender
            }
        )
        
        ;; Increment sensor ID
        (var-set next-sensor-id (+ sensor-id u1))
        
        (ok sensor-id)
    )
)

;; Update sensor reading
(define-public (update-sensor-reading (sensor-id uint) (vehicle-count uint) (average-speed uint)
                                      (congestion-level uint) (air-quality-index uint))
    (let ((sensor-data (unwrap! (map-get? traffic-sensors { sensor-id: sensor-id }) ERR-NOT-FOUND)))
        ;; Check sensor status
        (asserts! (is-eq (get status sensor-data) "active") ERR-SENSOR-OFFLINE)
        
        ;; Validate data ranges
        (asserts! (<= congestion-level u100) ERR-INVALID-INPUT)
        (asserts! (<= air-quality-index u500) ERR-INVALID-INPUT)
        
        ;; Create sensor reading
        (map-set sensor-readings
            { sensor-id: sensor-id, timestamp: block-height }
            {
                vehicle-count: vehicle-count,
                average-speed: average-speed,
                congestion-level: congestion-level,
                air-quality-index: air-quality-index,
                noise-level: u50, ;; Default value
                weather-condition: "clear",
                validation-score: u90
            }
        )
        
        ;; Update sensor timestamp
        (map-set traffic-sensors
            { sensor-id: sensor-id }
            (merge sensor-data { reading-timestamp: block-height })
        )
        
        ;; Trigger dynamic pricing update
        (unwrap! (update-zone-pricing-from-sensor sensor-id congestion-level) ERR-INVALID-INPUT)
        
        (ok true)
    )
)

;; Create congestion pricing zone
(define-public (create-congestion-zone (name (string-ascii 50)) (boundaries (string-ascii 200))
                                       (base-price uint) (vehicle-capacity uint))
    (let ((zone-id (var-get next-zone-id)))
        ;; Check authorization
        (asserts! (has-permission tx-sender "manage-zones") ERR-NOT-AUTHORIZED)
        
        ;; Validate inputs
        (asserts! (> base-price u0) ERR-INVALID-INPUT)
        (asserts! (> vehicle-capacity u0) ERR-INVALID-INPUT)
        
        ;; Create zone
        (map-set congestion-zones
            { zone-id: zone-id }
            {
                name: name,
                boundaries: boundaries,
                base-price: base-price,
                current-multiplier: u100,
                peak-multiplier: u150,
                off-peak-multiplier: u75,
                is-active: true,
                vehicle-capacity: vehicle-capacity,
                current-occupancy: u0,
                revenue-generated: u0
            }
        )
        
        ;; Increment zone ID
        (var-set next-zone-id (+ zone-id u1))
        
        (ok zone-id)
    )
)

;; Report traffic incident
(define-public (report-incident (location (string-ascii 100)) (incident-type (string-ascii 50))
                                (severity (string-ascii 20)) (affected-zones (list 5 uint)))
    (let ((incident-id (var-get next-incident-id)))
        ;; Validate inputs
        (asserts! (> (len location) u0) ERR-INVALID-INPUT)
        
        ;; Create incident record
        (map-set traffic-incidents
            { incident-id: incident-id }
            {
                location: location,
                incident-type: incident-type,
                severity: severity,
                status: "reported",
                reporter: tx-sender,
                response-team: none,
                reported-time: block-height,
                estimated-duration: u144, ;; Default 24 hours
                resolution-time: none,
                affected-zones: affected-zones
            }
        )
        
        ;; Activate emergency mode for critical incidents
        (if (is-eq severity "critical")
            (var-set emergency-mode-active true)
            true
        )
        
        ;; Increment incident ID
        (var-set next-incident-id (+ incident-id u1))
        
        (ok incident-id)
    )
)

;; Process zone entry and calculate fee
(define-public (enter-zone (zone-id uint) (vehicle-type (string-ascii 20)) (emissions-category (string-ascii 10)))
    (let ((zone-data (unwrap! (get-zone-info zone-id) ERR-NOT-FOUND))
          (current-price (unwrap! (get-current-zone-price zone-id) ERR-INVALID-PRICING)))
        
        ;; Check zone is active
        (asserts! (get is-active zone-data) ERR-ZONE-NOT-ACTIVE)
        
        ;; Calculate adjusted price based on vehicle type and emissions
        (let ((price-adjustment (get-vehicle-price-multiplier vehicle-type emissions-category))
              (final-price (/ (* current-price price-adjustment) u100)))
            
            ;; Collect fee
            (try! (stx-transfer? final-price tx-sender (as-contract tx-sender)))
            
            ;; Update zone occupancy
            (map-set congestion-zones
                { zone-id: zone-id }
                (merge zone-data {
                    current-occupancy: (+ (get current-occupancy zone-data) u1),
                    revenue-generated: (+ (get revenue-generated zone-data) final-price)
                })
            )
            
            ;; Update revenue pool
            (var-set revenue-pool (+ (var-get revenue-pool) final-price))
            
            (ok final-price)
        )
    )
)

;; Process zone exit
(define-public (exit-zone (zone-id uint))
    (let ((zone-data (unwrap! (get-zone-info zone-id) ERR-NOT-FOUND)))
        ;; Update zone occupancy
        (map-set congestion-zones
            { zone-id: zone-id }
            (merge zone-data {
                current-occupancy: (if (> (get current-occupancy zone-data) u0)
                                     (- (get current-occupancy zone-data) u1)
                                     u0)
            })
        )
        
        (ok true)
    )
)

;; Register system operator
(define-public (register-operator (operator principal) (name (string-ascii 50))
                                  (role (string-ascii 30)) (permissions (list 5 (string-ascii 20))))
    (if (is-eq tx-sender CONTRACT-OWNER)
        (begin
            (map-set system-operators
                { operator: operator }
                {
                    name: name,
                    role: role,
                    authorized-zones: (list),
                    permissions: permissions,
                    active-status: true,
                    last-activity: block-height
                }
            )
            (ok true)
        )
        ERR-NOT-AUTHORIZED
    )
)

;; Private helper functions

;; Update zone pricing based on sensor data
(define-private (update-zone-pricing-from-sensor (sensor-id uint) (congestion-level uint))
    ;; Simplified implementation - would normally map sensors to zones
    ;; and update pricing based on congestion levels
    (ok true)
)

;; Get vehicle price multiplier based on type and emissions
(define-private (get-vehicle-price-multiplier (vehicle-type (string-ascii 20)) (emissions-category (string-ascii 10)))
    ;; Electric vehicles get discount, high-emission vehicles pay premium
    (if (is-eq emissions-category "low")
        u75  ;; 25% discount for low-emission vehicles
        (if (is-eq emissions-category "high")
            u125 ;; 25% premium for high-emission vehicles
            u100 ;; Standard rate for medium-emission vehicles
        )
    )
)

;; Optimize traffic signal timing
(define-private (optimize-signal-timing (signal-id uint) (traffic-data uint))
    ;; Simplified optimization algorithm
    ;; Would implement more sophisticated traffic flow optimization
    (ok true)
)

;; Administrative functions

;; Activate emergency mode
(define-public (activate-emergency-mode)
    (if (has-permission tx-sender "emergency-control")
        (begin
            (var-set emergency-mode-active true)
            (ok true)
        )
        ERR-NOT-AUTHORIZED
    )
)

;; Deactivate emergency mode
(define-public (deactivate-emergency-mode)
    (if (has-permission tx-sender "emergency-control")
        (begin
            (var-set emergency-mode-active false)
            (ok true)
        )
        ERR-NOT-AUTHORIZED
    )
)

;; Distribute revenue for infrastructure improvements
(define-public (distribute-revenue (infrastructure-fund uint) (public-transport uint)
                                   (environmental-programs uint))
    (if (is-eq tx-sender CONTRACT-OWNER)
        (let ((total-distribution (+ infrastructure-fund (+ public-transport environmental-programs)))
              (available-revenue (var-get revenue-pool)))
            
            ;; Check sufficient funds
            (asserts! (>= available-revenue total-distribution) ERR-INSUFFICIENT-BALANCE)
            
            ;; Distribute funds (simplified - would transfer to specific accounts)
            (var-set revenue-pool (- available-revenue total-distribution))
            
            (ok true)
        )
        ERR-NOT-AUTHORIZED
    )
)

;; Update base congestion rate
(define-public (update-base-rate (new-rate uint))
    (if (is-eq tx-sender CONTRACT-OWNER)
        (begin
            (var-set base-congestion-rate new-rate)
            (ok true)
        )
        ERR-NOT-AUTHORIZED
    )
)


;; title: traffic-management-system
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

