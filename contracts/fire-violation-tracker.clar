;; Fire Violation Tracker Contract
;; Manages fire inspection violations, re-inspections, compliance verification, and escalation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-severity (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-invalid-action (err u106))
(define-constant err-deadline-passed (err u107))

;; Data Variables
(define-data-var violation-counter uint u0)
(define-data-var reinspection-counter uint u0)
(define-data-var escalation-counter uint u0)

;; Data Maps

;; Fire Violation Storage
(define-map fire-violations
  { violation-id: uint }
  {
    property-address: (string-utf8 200),
    property-owner: (string-ascii 100),
    violation-code: (string-ascii 50),
    violation-description: (string-utf8 500),
    severity: (string-ascii 20),
    initial-inspection-date: uint,
    correction-deadline: uint,
    inspector: principal,
    status: (string-ascii 30),
    property-id: (string-ascii 50),
    hazard-level: (string-ascii 20)
  }
)

;; Re-inspection Records
(define-map reinspections
  { reinspection-id: uint }
  {
    violation-id: uint,
    scheduled-date: uint,
    actual-date: uint,
    inspector: principal,
    outcome: (string-ascii 30),
    notes: (string-utf8 500),
    corrections-verified: bool,
    partial-compliance: bool,
    remaining-deficiencies: (string-utf8 300)
  }
)

;; Compliance Verification
(define-map compliance-records
  { violation-id: uint }
  {
    verified-by: principal,
    verification-date: uint,
    fully-compliant: bool,
    evidence-notes: (string-utf8 500),
    certificate-issued: bool,
    certificate-date: uint,
    final-inspector: principal
  }
)

;; Escalation Records
(define-map escalations
  { escalation-id: uint }
  {
    violation-id: uint,
    escalation-date: uint,
    escalated-by: principal,
    escalation-reason: (string-utf8 500),
    enforcement-action: (string-ascii 50),
    assigned-authority: principal,
    status: (string-ascii 30),
    resolution-date: uint,
    resolution-notes: (string-utf8 300)
  }
)

;; Authorized Personnel
(define-map authorized-inspectors
  { user: principal }
  { 
    role: (string-ascii 30),
    jurisdiction: (string-ascii 50),
    authorized: bool,
    authorization-date: uint
  }
)

;; Property Violation History
(define-map property-violations
  { property-id: (string-ascii 50), violation-id: uint }
  { recorded: bool }
)

;; Read-only functions

(define-read-only (get-violation (violation-id uint))
  (map-get? fire-violations { violation-id: violation-id })
)

(define-read-only (get-reinspection (reinspection-id uint))
  (map-get? reinspections { reinspection-id: reinspection-id })
)

(define-read-only (get-compliance-record (violation-id uint))
  (map-get? compliance-records { violation-id: violation-id })
)

(define-read-only (get-escalation (escalation-id uint))
  (map-get? escalations { escalation-id: escalation-id })
)

(define-read-only (get-inspector-authorization (user principal))
  (map-get? authorized-inspectors { user: user })
)

(define-read-only (get-violation-counter)
  (ok (var-get violation-counter))
)

(define-read-only (get-reinspection-counter)
  (ok (var-get reinspection-counter))
)

(define-read-only (get-escalation-counter)
  (ok (var-get escalation-counter))
)

(define-read-only (is-authorized (user principal))
  (match (map-get? authorized-inspectors { user: user })
    inspector (get authorized inspector)
    false
  )
)

(define-read-only (has-property-violation (property-id (string-ascii 50)) (violation-id uint))
  (is-some (map-get? property-violations { property-id: property-id, violation-id: violation-id }))
)

;; Private functions

(define-private (is-valid-severity (severity (string-ascii 20)))
  (or (is-eq severity "low")
      (or (is-eq severity "medium")
          (or (is-eq severity "high")
              (is-eq severity "critical"))))
)

(define-private (is-valid-status (status (string-ascii 30)))
  (or (is-eq status "open")
      (or (is-eq status "pending-correction")
          (or (is-eq status "corrected")
              (or (is-eq status "escalated")
                  (is-eq status "closed")))))
)

(define-private (is-valid-hazard-level (level (string-ascii 20)))
  (or (is-eq level "immediate")
      (or (is-eq level "urgent")
          (or (is-eq level "routine")
              (is-eq level "advisory"))))
)

;; Public functions

;; Authorize inspector
(define-public (authorize-inspector (user principal) (role (string-ascii 30)) (jurisdiction (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-inspectors
      { user: user }
      {
        role: role,
        jurisdiction: jurisdiction,
        authorized: true,
        authorization-date: block-height
      }
    ))
  )
)

;; Revoke inspector authorization
(define-public (revoke-authorization (user principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-inspectors
      { user: user }
      {
        role: "",
        jurisdiction: "",
        authorized: false,
        authorization-date: block-height
      }
    ))
  )
)

;; Document fire violation
(define-public (document-violation
  (property-address (string-utf8 200))
  (property-owner (string-ascii 100))
  (violation-code (string-ascii 50))
  (violation-description (string-utf8 500))
  (severity (string-ascii 20))
  (correction-deadline uint)
  (property-id (string-ascii 50))
  (hazard-level (string-ascii 20)))
  (let
    (
      (new-violation-id (+ (var-get violation-counter) u1))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-valid-severity severity) err-invalid-severity)
    (asserts! (is-valid-hazard-level hazard-level) err-invalid-severity)
    (map-set fire-violations
      { violation-id: new-violation-id }
      {
        property-address: property-address,
        property-owner: property-owner,
        violation-code: violation-code,
        violation-description: violation-description,
        severity: severity,
        initial-inspection-date: block-height,
        correction-deadline: correction-deadline,
        inspector: tx-sender,
        status: "open",
        property-id: property-id,
        hazard-level: hazard-level
      }
    )
    (map-set property-violations
      { property-id: property-id, violation-id: new-violation-id }
      { recorded: true }
    )
    (var-set violation-counter new-violation-id)
    (ok new-violation-id)
  )
)

;; Schedule re-inspection
(define-public (schedule-reinspection
  (violation-id uint)
  (scheduled-date uint))
  (let
    (
      (new-reinspection-id (+ (var-get reinspection-counter) u1))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? fire-violations { violation-id: violation-id })) err-not-found)
    (map-set reinspections
      { reinspection-id: new-reinspection-id }
      {
        violation-id: violation-id,
        scheduled-date: scheduled-date,
        actual-date: u0,
        inspector: tx-sender,
        outcome: "scheduled",
        notes: u"",
        corrections-verified: false,
        partial-compliance: false,
        remaining-deficiencies: u""
      }
    )
    (var-set reinspection-counter new-reinspection-id)
    (ok new-reinspection-id)
  )
)

;; Complete re-inspection
(define-public (complete-reinspection
  (reinspection-id uint)
  (outcome (string-ascii 30))
  (notes (string-utf8 500))
  (corrections-verified bool)
  (partial-compliance bool)
  (remaining-deficiencies (string-utf8 300)))
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? reinspections { reinspection-id: reinspection-id })) err-not-found)
    (match (map-get? reinspections { reinspection-id: reinspection-id })
      reinspection
      (ok (map-set reinspections
        { reinspection-id: reinspection-id }
        (merge reinspection {
          actual-date: block-height,
          outcome: outcome,
          notes: notes,
          corrections-verified: corrections-verified,
          partial-compliance: partial-compliance,
          remaining-deficiencies: remaining-deficiencies
        })
      ))
      err-not-found
    )
  )
)

;; Verify compliance
(define-public (verify-compliance
  (violation-id uint)
  (fully-compliant bool)
  (evidence-notes (string-utf8 500)))
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? fire-violations { violation-id: violation-id })) err-not-found)
    (ok (map-set compliance-records
      { violation-id: violation-id }
      {
        verified-by: tx-sender,
        verification-date: block-height,
        fully-compliant: fully-compliant,
        evidence-notes: evidence-notes,
        certificate-issued: false,
        certificate-date: u0,
        final-inspector: tx-sender
      }
    ))
  )
)

;; Issue compliance certificate
(define-public (issue-compliance-certificate (violation-id uint))
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? compliance-records { violation-id: violation-id })) err-not-found)
    (match (map-get? compliance-records { violation-id: violation-id })
      record
      (begin
        (asserts! (get fully-compliant record) err-invalid-action)
        (ok (map-set compliance-records
          { violation-id: violation-id }
          (merge record {
            certificate-issued: true,
            certificate-date: block-height
          })
        ))
      )
      err-not-found
    )
  )
)

;; Escalate violation
(define-public (escalate-violation
  (violation-id uint)
  (escalation-reason (string-utf8 500))
  (enforcement-action (string-ascii 50))
  (assigned-authority principal))
  (let
    (
      (new-escalation-id (+ (var-get escalation-counter) u1))
    )
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? fire-violations { violation-id: violation-id })) err-not-found)
    (map-set escalations
      { escalation-id: new-escalation-id }
      {
        violation-id: violation-id,
        escalation-date: block-height,
        escalated-by: tx-sender,
        escalation-reason: escalation-reason,
        enforcement-action: enforcement-action,
        assigned-authority: assigned-authority,
        status: "pending",
        resolution-date: u0,
        resolution-notes: u""
      }
    )
    (match (map-get? fire-violations { violation-id: violation-id })
      violation
      (map-set fire-violations
        { violation-id: violation-id }
        (merge violation { status: "escalated" })
      )
      false
    )
    (var-set escalation-counter new-escalation-id)
    (ok new-escalation-id)
  )
)

;; Resolve escalation
(define-public (resolve-escalation
  (escalation-id uint)
  (resolution-notes (string-utf8 300)))
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? escalations { escalation-id: escalation-id })) err-not-found)
    (match (map-get? escalations { escalation-id: escalation-id })
      escalation
      (ok (map-set escalations
        { escalation-id: escalation-id }
        (merge escalation {
          status: "resolved",
          resolution-date: block-height,
          resolution-notes: resolution-notes
        })
      ))
      err-not-found
    )
  )
)

;; Update violation status
(define-public (update-violation-status (violation-id uint) (new-status (string-ascii 30)))
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-valid-status new-status) err-invalid-status)
    (asserts! (is-some (map-get? fire-violations { violation-id: violation-id })) err-not-found)
    (match (map-get? fire-violations { violation-id: violation-id })
      violation
      (ok (map-set fire-violations
        { violation-id: violation-id }
        (merge violation { status: new-status })
      ))
      err-not-found
    )
  )
)

;; Extend correction deadline
(define-public (extend-deadline (violation-id uint) (new-deadline uint))
  (begin
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (asserts! (is-some (map-get? fire-violations { violation-id: violation-id })) err-not-found)
    (match (map-get? fire-violations { violation-id: violation-id })
      violation
      (ok (map-set fire-violations
        { violation-id: violation-id }
        (merge violation { correction-deadline: new-deadline })
      ))
      err-not-found
    )
  )
)


;; title: fire-violation-tracker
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

