;; Decentralized Emergency Response Coordination System
;; Coordinate emergency responses, allocate resources, and manage volunteer assignments

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-insufficient-resources (err u104))
(define-constant err-invalid-priority (err u105))
(define-constant err-already-assigned (err u106))
(define-constant err-invalid-location (err u107))
(define-constant err-expired (err u108))

;; Emergency Status Constants
(define-constant status-reported u0)
(define-constant status-confirmed u1)
(define-constant status-responding u2)
(define-constant status-resolved u3)
(define-constant status-closed u4)

;; Priority Levels
(define-constant priority-low u0)
(define-constant priority-medium u1)
(define-constant priority-high u2)
(define-constant priority-critical u3)

;; Resource Types
(define-constant resource-personnel u0)
(define-constant resource-equipment u1)
(define-constant resource-vehicle u2)
(define-constant resource-medical u3)
(define-constant resource-supplies u4)

;; Volunteer Status
(define-constant volunteer-available u0)
(define-constant volunteer-assigned u1)
(define-constant volunteer-deployed u2)
(define-constant volunteer-offline u3)

;; Data Variables
(define-data-var incident-counter uint u0)
(define-data-var volunteer-counter uint u0)
(define-data-var resource-counter uint u0)
(define-data-var system-active bool true)

;; Data Maps
(define-map incidents
  uint
  {
    incident-id: uint,
    reporter: principal,
    location: (string-ascii 128),
    incident-type: (string-ascii 64),
    description: (string-ascii 256),
    priority: uint,
    status: uint,
    reported-at: uint,
    confirmed-at: (optional uint),
    resolved-at: (optional uint),
    assigned-coordinator: (optional principal),
    estimated-resources-needed: uint,
    actual-resources-used: uint
  }
)

(define-map volunteers
  principal
  {
    volunteer-id: uint,
    name: (string-ascii 64),
    skills: (list 10 (string-ascii 32)),
    certifications: (list 5 (string-ascii 32)),
    location: (string-ascii 128),
    availability-status: uint,
    current-assignment: (optional uint),
    total-assignments: uint,
    rating: uint,
    registered-at: uint,
    last-active: uint
  }
)

(define-map resources
  uint
  {
    resource-id: uint,
    resource-type: uint,
    name: (string-ascii 64),
    description: (string-ascii 128),
    location: (string-ascii 128),
    quantity-available: uint,
    quantity-total: uint,
    owner: principal,
    is-available: bool,
    last-maintenance: uint,
    assigned-to-incident: (optional uint)
  }
)

(define-map assignments
  {incident-id: uint, volunteer: principal}
  {
    assigned-at: uint,
    role: (string-ascii 32),
    status: uint,
    location: (string-ascii 128),
    equipment-assigned: (list 5 uint),
    check-in-time: (optional uint),
    completion-time: (optional uint),
    notes: (string-ascii 256)
  }
)

(define-map resource-allocations
  {incident-id: uint, resource-id: uint}
  {
    allocated-at: uint,
    quantity-allocated: uint,
    allocated-by: principal,
    deployment-location: (string-ascii 128),
    deployment-time: (optional uint),
    return-time: (optional uint),
    status: (string-ascii 16)
  }
)

(define-map coordinators
  principal
  {
    name: (string-ascii 64),
    role: (string-ascii 32),
    certifications: (list 5 (string-ascii 32)),
    active-incidents: (list 10 uint),
    total-incidents-managed: uint,
    average-response-time: uint,
    is-active: bool,
    created-at: uint
  }
)

;; Private Functions

(define-private (is-contract-owner (user principal))
  (is-eq user contract-owner)
)

(define-private (is-coordinator (user principal))
  (is-some (map-get? coordinators user))
)

(define-private (is-volunteer-available (volunteer principal))
  (match (map-get? volunteers volunteer)
    volunteer-data
    (is-eq (get availability-status volunteer-data) volunteer-available)
    false
  )
)

(define-private (get-next-incident-id)
  (let (
    (current-counter (var-get incident-counter))
    (next-id (+ current-counter u1))
  )
    (var-set incident-counter next-id)
    next-id
  )
)

(define-private (get-next-volunteer-id)
  (let (
    (current-counter (var-get volunteer-counter))
    (next-id (+ current-counter u1))
  )
    (var-set volunteer-counter next-id)
    next-id
  )
)

(define-private (get-next-resource-id)
  (let (
    (current-counter (var-get resource-counter))
    (next-id (+ current-counter u1))
  )
    (var-set resource-counter next-id)
    next-id
  )
)

;; Read-Only Functions

(define-read-only (get-incident (incident-id uint))
  (ok (map-get? incidents incident-id))
)

(define-read-only (get-volunteer (volunteer principal))
  (ok (map-get? volunteers volunteer))
)

(define-read-only (get-resource (resource-id uint))
  (ok (map-get? resources resource-id))
)

(define-read-only (get-assignment (incident-id uint) (volunteer principal))
  (ok (map-get? assignments {incident-id: incident-id, volunteer: volunteer}))
)

(define-read-only (get-resource-allocation (incident-id uint) (resource-id uint))
  (ok (map-get? resource-allocations {incident-id: incident-id, resource-id: resource-id}))
)

(define-read-only (get-coordinator (coordinator principal))
  (ok (map-get? coordinators coordinator))
)

(define-read-only (get-system-stats)
  (ok {
    total-incidents: (var-get incident-counter),
    total-volunteers: (var-get volunteer-counter),
    total-resources: (var-get resource-counter),
    system-active: (var-get system-active)
  })
)

;; Public Functions

(define-public (register-coordinator
  (coordinator principal)
  (name (string-ascii 64))
  (role (string-ascii 32))
  (certifications (list 5 (string-ascii 32)))
)
  (begin
    (asserts! (is-contract-owner tx-sender) err-owner-only)
    
    (map-set coordinators coordinator {
      name: name,
      role: role,
      certifications: certifications,
      active-incidents: (list),
      total-incidents-managed: u0,
      average-response-time: u0,
      is-active: true,
      created-at: block-height
    })
    
    (ok coordinator)
  )
)

(define-public (register-volunteer
  (name (string-ascii 64))
  (skills (list 10 (string-ascii 32)))
  (certifications (list 5 (string-ascii 32)))
  (location (string-ascii 128))
)
  (let (
    (volunteer-id (get-next-volunteer-id))
  )
    (map-set volunteers tx-sender {
      volunteer-id: volunteer-id,
      name: name,
      skills: skills,
      certifications: certifications,
      location: location,
      availability-status: volunteer-available,
      current-assignment: none,
      total-assignments: u0,
      rating: u5, ;; default rating out of 10
      registered-at: block-height,
      last-active: block-height
    })
    
    (ok volunteer-id)
  )
)

(define-public (register-resource
  (resource-type uint)
  (name (string-ascii 64))
  (description (string-ascii 128))
  (location (string-ascii 128))
  (quantity uint)
)
  (let (
    (resource-id (get-next-resource-id))
  )
    (asserts! (var-get system-active) (err u109))
    
    (map-set resources resource-id {
      resource-id: resource-id,
      resource-type: resource-type,
      name: name,
      description: description,
      location: location,
      quantity-available: quantity,
      quantity-total: quantity,
      owner: tx-sender,
      is-available: true,
      last-maintenance: block-height,
      assigned-to-incident: none
    })
    
    (ok resource-id)
  )
)

(define-public (report-incident
  (location (string-ascii 128))
  (incident-type (string-ascii 64))
  (description (string-ascii 256))
  (priority uint)
)
  (let (
    (incident-id (get-next-incident-id))
  )
    (asserts! (var-get system-active) (err u109))
    (asserts! (<= priority priority-critical) err-invalid-priority)
    
    (map-set incidents incident-id {
      incident-id: incident-id,
      reporter: tx-sender,
      location: location,
      incident-type: incident-type,
      description: description,
      priority: priority,
      status: status-reported,
      reported-at: block-height,
      confirmed-at: none,
      resolved-at: none,
      assigned-coordinator: none,
      estimated-resources-needed: u0,
      actual-resources-used: u0
    })
    
    (ok incident-id)
  )
)

(define-public (confirm-incident (incident-id uint) (coordinator principal))
  (let (
    (incident-data (unwrap! (map-get? incidents incident-id) err-not-found))
  )
    (asserts! (is-coordinator tx-sender) err-unauthorized)
    (asserts! (is-eq (get status incident-data) status-reported) err-invalid-status)
    
    (map-set incidents incident-id 
      (merge incident-data {
        status: status-confirmed,
        confirmed-at: (some block-height),
        assigned-coordinator: (some coordinator)
      })
    )
    
    (ok true)
  )
)

(define-public (assign-volunteer
  (incident-id uint)
  (volunteer principal)
  (role (string-ascii 32))
  (equipment-assigned (list 5 uint))
)
  (let (
    (incident-data (unwrap! (map-get? incidents incident-id) err-not-found))
    (volunteer-data (unwrap! (map-get? volunteers volunteer) err-not-found))
  )
    (asserts! (is-coordinator tx-sender) err-unauthorized)
    (asserts! (is-volunteer-available volunteer) err-already-assigned)
    (asserts! (>= (get status incident-data) status-confirmed) err-invalid-status)
    
    ;; Update volunteer status
    (map-set volunteers volunteer 
      (merge volunteer-data {
        availability-status: volunteer-assigned,
        current-assignment: (some incident-id),
        total-assignments: (+ (get total-assignments volunteer-data) u1),
        last-active: block-height
      })
    )
    
    ;; Create assignment
    (map-set assignments 
      {incident-id: incident-id, volunteer: volunteer}
      {
        assigned-at: block-height,
        role: role,
        status: volunteer-assigned,
        location: (get location incident-data),
        equipment-assigned: equipment-assigned,
        check-in-time: none,
        completion-time: none,
        notes: ""
      }
    )
    
    (ok true)
  )
)

(define-public (allocate-resource
  (incident-id uint)
  (resource-id uint)
  (quantity uint)
  (deployment-location (string-ascii 128))
)
  (let (
    (incident-data (unwrap! (map-get? incidents incident-id) err-not-found))
    (resource-data (unwrap! (map-get? resources resource-id) err-not-found))
  )
    (asserts! (is-coordinator tx-sender) err-unauthorized)
    (asserts! (>= (get quantity-available resource-data) quantity) err-insufficient-resources)
    (asserts! (>= (get status incident-data) status-confirmed) err-invalid-status)
    
    ;; Update resource availability
    (map-set resources resource-id 
      (merge resource-data {
        quantity-available: (- (get quantity-available resource-data) quantity)
      })
    )
    
    ;; Create resource allocation
    (map-set resource-allocations 
      {incident-id: incident-id, resource-id: resource-id}
      {
        allocated-at: block-height,
        quantity-allocated: quantity,
        allocated-by: tx-sender,
        deployment-location: deployment-location,
        deployment-time: none,
        return-time: none,
        status: "allocated"
      }
    )
    
    (ok true)
  )
)

(define-public (update-incident-status (incident-id uint) (new-status uint))
  (let (
    (incident-data (unwrap! (map-get? incidents incident-id) err-not-found))
  )
    (asserts! (is-coordinator tx-sender) err-unauthorized)
    (asserts! (<= new-status status-closed) err-invalid-status)
    
    (map-set incidents incident-id 
      (merge incident-data {
        status: new-status,
        resolved-at: (if (is-eq new-status status-resolved) 
                        (some block-height) 
                        (get resolved-at incident-data))
      })
    )
    
    (ok true)
  )
)

(define-public (volunteer-check-in (incident-id uint))
  (let (
    (assignment-data (unwrap! (map-get? assignments {incident-id: incident-id, volunteer: tx-sender}) err-not-found))
    (volunteer-data (unwrap! (map-get? volunteers tx-sender) err-not-found))
  )
    (asserts! (is-eq (get status assignment-data) volunteer-assigned) err-invalid-status)
    
    ;; Update assignment
    (map-set assignments 
      {incident-id: incident-id, volunteer: tx-sender}
      (merge assignment-data {
        status: volunteer-deployed,
        check-in-time: (some block-height)
      })
    )
    
    ;; Update volunteer status
    (map-set volunteers tx-sender 
      (merge volunteer-data {
        availability-status: volunteer-deployed,
        last-active: block-height
      })
    )
    
    (ok true)
  )
)

(define-public (complete-assignment (incident-id uint) (notes (string-ascii 256)))
  (let (
    (assignment-data (unwrap! (map-get? assignments {incident-id: incident-id, volunteer: tx-sender}) err-not-found))
    (volunteer-data (unwrap! (map-get? volunteers tx-sender) err-not-found))
  )
    (asserts! (is-eq (get status assignment-data) volunteer-deployed) err-invalid-status)
    
    ;; Update assignment
    (map-set assignments 
      {incident-id: incident-id, volunteer: tx-sender}
      (merge assignment-data {
        completion-time: (some block-height),
        notes: notes
      })
    )
    
    ;; Update volunteer status to available
    (map-set volunteers tx-sender 
      (merge volunteer-data {
        availability-status: volunteer-available,
        current-assignment: none,
        last-active: block-height
      })
    )
    
    (ok true)
  )
)

;; Admin Functions

(define-public (emergency-shutdown)
  (begin
    (asserts! (is-contract-owner tx-sender) err-owner-only)
    (var-set system-active false)
    (ok true)
  )
)

(define-public (activate-system)
  (begin
    (asserts! (is-contract-owner tx-sender) err-owner-only)
    (var-set system-active true)
    (ok true)
  )
)
