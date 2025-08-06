;; Foreign Investment Attraction Contract
;; Promotes local area to international investors and companies

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-OPPORTUNITY-NOT-FOUND (err u301))
(define-constant ERR-INVALID-INPUT (err u302))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u303))
(define-constant ERR-INSUFFICIENT-FUNDS (err u304))

;; Data Variables
(define-data-var next-opportunity-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var total-investment-attracted uint u0)
(define-data-var contract-active bool true)

;; Data Maps
(define-map investment-opportunities
  { opportunity-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    sector: (string-ascii 50),
    investment-range-min: uint,
    investment-range-max: uint,
    expected-returns: uint,
    risk-level: (string-ascii 20),
    location: (string-ascii 100),
    contact-entity: principal,
    incentives: (list 5 (string-ascii 100)),
    requirements: (string-ascii 300),
    created-at: uint,
    status: (string-ascii 20),
    deadline: uint
  }
)

(define-map investment-proposals
  { proposal-id: uint }
  {
    opportunity-id: uint,
    investor: principal,
    investor-name: (string-ascii 100),
    investor-country: (string-ascii 50),
    proposed-amount: uint,
    investment-timeline: uint,
    business-plan: (string-ascii 500),
    experience: (string-ascii 300),
    submitted-at: uint,
    status: (string-ascii 20),
    due-diligence-score: uint
  }
)

(define-map investor-profiles
  { investor: principal }
  {
    name: (string-ascii 100),
    country: (string-ascii 50),
    investment-focus: (list 3 (string-ascii 50)),
    total-investments: uint,
    successful-investments: uint,
    average-investment-size: uint,
    reputation-score: uint,
    verified: bool,
    created-at: uint
  }
)

(define-map investment-matches
  { opportunity-id: uint, investor: principal }
  {
    match-score: uint,
    mutual-interest: bool,
    introduction-made: bool,
    negotiation-status: (string-ascii 20),
    final-investment-amount: uint,
    completion-date: uint
  }
)

(define-map regional-statistics
  { region: (string-ascii 50) }
  {
    total-opportunities: uint,
    total-proposals: uint,
    successful-investments: uint,
    total-investment-value: uint,
    average-deal-size: uint,
    top-sectors: (list 5 (string-ascii 50))
  }
)

;; Public Functions

;; Create investment opportunity
(define-public (create-investment-opportunity
  (title (string-ascii 100))
  (description (string-ascii 500))
  (sector (string-ascii 50))
  (investment-range-min uint)
  (investment-range-max uint)
  (expected-returns uint)
  (risk-level (string-ascii 20))
  (location (string-ascii 100))
  (incentives (list 5 (string-ascii 100)))
  (requirements (string-ascii 300))
  (deadline uint))
  (let ((opportunity-id (var-get next-opportunity-id)))
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (> (len title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len description) u0) ERR-INVALID-INPUT)
    (asserts! (> investment-range-max investment-range-min) ERR-INVALID-INPUT)
    (asserts! (> deadline block-height) ERR-INVALID-INPUT)
    (asserts! (<= expected-returns u100) ERR-INVALID-INPUT)

    (map-set investment-opportunities
      { opportunity-id: opportunity-id }
      {
        title: title,
        description: description,
        sector: sector,
        investment-range-min: investment-range-min,
        investment-range-max: investment-range-max,
        expected-returns: expected-returns,
        risk-level: risk-level,
        location: location,
        contact-entity: tx-sender,
        incentives: incentives,
        requirements: requirements,
        created-at: block-height,
        status: "active",
        deadline: deadline
      }
    )

    (var-set next-opportunity-id (+ opportunity-id u1))
    (ok opportunity-id)
  )
)

;; Register investor profile
(define-public (register-investor
  (name (string-ascii 100))
  (country (string-ascii 50))
  (investment-focus (list 3 (string-ascii 50)))
  (total-investments uint)
  (successful-investments uint)
  (average-investment-size uint))
  (begin
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len country) u0) ERR-INVALID-INPUT)
    (asserts! (<= successful-investments total-investments) ERR-INVALID-INPUT)

    (map-set investor-profiles
      { investor: tx-sender }
      {
        name: name,
        country: country,
        investment-focus: investment-focus,
        total-investments: total-investments,
        successful-investments: successful-investments,
        average-investment-size: average-investment-size,
        reputation-score: (calculate-reputation-score total-investments successful-investments),
        verified: false,
        created-at: block-height
      }
    )

    (ok true)
  )
)

;; Submit investment proposal
(define-public (submit-investment-proposal
  (opportunity-id uint)
  (investor-name (string-ascii 100))
  (investor-country (string-ascii 50))
  (proposed-amount uint)
  (investment-timeline uint)
  (business-plan (string-ascii 500))
  (experience (string-ascii 300)))
  (let (
    (opportunity (unwrap! (map-get? investment-opportunities { opportunity-id: opportunity-id }) ERR-OPPORTUNITY-NOT-FOUND))
    (proposal-id (var-get next-proposal-id))
  )
    (asserts! (is-eq (get status opportunity) "active") ERR-INVALID-INPUT)
    (asserts! (>= proposed-amount (get investment-range-min opportunity)) ERR-INVALID-INPUT)
    (asserts! (<= proposed-amount (get investment-range-max opportunity)) ERR-INVALID-INPUT)
    (asserts! (> (len business-plan) u0) ERR-INVALID-INPUT)

    (map-set investment-proposals
      { proposal-id: proposal-id }
      {
        opportunity-id: opportunity-id,
        investor: tx-sender,
        investor-name: investor-name,
        investor-country: investor-country,
        proposed-amount: proposed-amount,
        investment-timeline: investment-timeline,
        business-plan: business-plan,
        experience: experience,
        submitted-at: block-height,
        status: "submitted",
        due-diligence-score: u0
      }
    )

    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

;; Evaluate proposal
(define-public (evaluate-proposal
  (proposal-id uint)
  (due-diligence-score uint)
  (new-status (string-ascii 20)))
  (let ((proposal (unwrap! (map-get? investment-proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= due-diligence-score u100) ERR-INVALID-INPUT)

    (map-set investment-proposals
      { proposal-id: proposal-id }
      (merge proposal {
        due-diligence-score: due-diligence-score,
        status: new-status
      })
    )

    (ok true)
  )
)

;; Create investment match
(define-public (create-investment-match
  (opportunity-id uint)
  (investor principal)
  (match-score uint))
  (let ((opportunity (unwrap! (map-get? investment-opportunities { opportunity-id: opportunity-id }) ERR-OPPORTUNITY-NOT-FOUND)))
    (asserts! (is-eq (get contact-entity opportunity) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= match-score u100) ERR-INVALID-INPUT)

    (map-set investment-matches
      { opportunity-id: opportunity-id, investor: investor }
      {
        match-score: match-score,
        mutual-interest: false,
        introduction-made: false,
        negotiation-status: "pending",
        final-investment-amount: u0,
        completion-date: u0
      }
    )

    (ok true)
  )
)

;; Finalize investment
(define-public (finalize-investment
  (opportunity-id uint)
  (investor principal)
  (final-amount uint))
  (let (
    (opportunity (unwrap! (map-get? investment-opportunities { opportunity-id: opportunity-id }) ERR-OPPORTUNITY-NOT-FOUND))
    (match (unwrap! (map-get? investment-matches { opportunity-id: opportunity-id, investor: investor }) ERR-INVALID-INPUT))
  )
    (asserts! (is-eq (get contact-entity opportunity) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> final-amount u0) ERR-INVALID-INPUT)

    (map-set investment-matches
      { opportunity-id: opportunity-id, investor: investor }
      (merge match {
        negotiation-status: "completed",
        final-investment-amount: final-amount,
        completion-date: block-height
      })
    )

    (var-set total-investment-attracted (+ (var-get total-investment-attracted) final-amount))

    (ok true)
  )
)

;; Read-only functions

(define-read-only (get-investment-opportunity (opportunity-id uint))
  (map-get? investment-opportunities { opportunity-id: opportunity-id })
)

(define-read-only (get-investment-proposal (proposal-id uint))
  (map-get? investment-proposals { proposal-id: proposal-id })
)

(define-read-only (get-investor-profile (investor principal))
  (map-get? investor-profiles { investor: investor })
)

(define-read-only (get-investment-match (opportunity-id uint) (investor principal))
  (map-get? investment-matches { opportunity-id: opportunity-id, investor: investor })
)

(define-read-only (get-total-investment-attracted)
  (var-get total-investment-attracted)
)

(define-read-only (get-regional-statistics (region (string-ascii 50)))
  (map-get? regional-statistics { region: region })
)

;; Private functions

(define-private (calculate-reputation-score (total uint) (successful uint))
  (if (> total u0)
    (/ (* successful u100) total)
    u0
  )
)

(define-private (calculate-match-score (opportunity-sector (string-ascii 50)) (investor-focus (list 3 (string-ascii 50))))
  ;; Simplified matching algorithm - in practice would be more sophisticated
  (if (is-some (index-of investor-focus opportunity-sector))
    u85
    u25
  )
)
