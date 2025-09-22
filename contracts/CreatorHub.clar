;; CreatorHub - Digital content monetization and creator community platform
;; Version: 1.0.0

(define-data-var creator-coordinator principal tx-sender)
(define-data-var total-content-pieces uint u0)
(define-data-var creator-earnings-rate uint u35) ;; earnings per content piece
(define-data-var last-creator-cycle uint u0)

(define-map creator-content principal uint)
(define-map creator-content-categories principal (string-utf8 64))
(define-map approved-content-categories (string-utf8 64) bool)

;; Error codes
(define-constant err-unauthorized-coordinator (err u1600))
(define-constant err-coordinator-exists (err u1601))
(define-constant err-invalid-content-count (err u1602))
(define-constant err-no-creator-earnings (err u1603))
(define-constant err-no-content-created (err u1604))
(define-constant err-invalid-content-category (err u1605))
(define-constant err-content-category-not-approved (err u1606))

;; Verify coordinator authorization
(define-private (is-creator-coordinator (caller principal))
  (begin
    (asserts! (is-eq caller (var-get creator-coordinator)) err-unauthorized-coordinator)
    (ok true)))

;; Initialize creator monetization program
(define-public (launch-creator-program (coordinator principal))
  (begin
    (asserts! (is-none (map-get? creator-content coordinator)) err-coordinator-exists)
    (var-set creator-coordinator coordinator)
    (ok "CreatorHub program launched successfully")))

;; Approve content category for monetization
(define-public (approve-content-category (category-name (string-utf8 64)))
  (begin
    (try! (is-creator-coordinator tx-sender))
    (asserts! (> (len category-name) u0) err-invalid-content-category)
    (map-set approved-content-categories category-name true)
    (ok "Content category approved for monetization")))

;; Record created content
(define-public (record-content-creation (content-count uint) (category (string-utf8 64)))
  (begin
    (asserts! (> content-count u0) err-invalid-content-count)
    (asserts! (default-to false (map-get? approved-content-categories category)) err-content-category-not-approved)
    
    (let ((current-content (default-to u0 (map-get? creator-content tx-sender))))
      (map-set creator-content tx-sender (+ current-content content-count))
      (map-set creator-content-categories tx-sender category)
      (var-set total-content-pieces (+ (var-get total-content-pieces) content-count))
      (ok (+ current-content content-count)))))

;; Calculate creator earnings
(define-public (calculate-creator-earnings)
  (begin
    (try! (is-creator-coordinator tx-sender))
    (let ((current-cycle (+ (var-get last-creator-cycle) u1))
          (total-content (var-get total-content-pieces)))
      (asserts! (> total-content (var-get last-creator-cycle)) err-no-creator-earnings)
      
      (let ((new-creator-earnings (* (var-get creator-earnings-rate) total-content)))
        (var-set last-creator-cycle current-cycle)
        (ok new-creator-earnings)))))

;; Claim creator monetization rewards
(define-public (claim-creator-rewards)
  (begin
    (let ((creator-content-count (default-to u0 (map-get? creator-content tx-sender))))
      (asserts! (> creator-content-count u0) err-no-content-created)
      
      (let ((total-content (var-get total-content-pieces))
            (earnings-tokens (* (var-get creator-earnings-rate) creator-content-count))
            (creator-share (/ (* creator-content-count u100000) total-content)))
        
        (let ((final-creator-earnings (/ (* creator-share earnings-tokens) u100000)))
          (map-delete creator-content tx-sender)
          (map-delete creator-content-categories tx-sender)
          (var-set total-content-pieces (- (var-get total-content-pieces) creator-content-count))
          (ok (+ creator-content-count final-creator-earnings)))))))

;; Read-only functions
(define-read-only (get-creator-content (creator principal))
  (default-to u0 (map-get? creator-content creator)))

(define-read-only (get-creator-category (creator principal))
  (map-get? creator-content-categories creator))

(define-read-only (get-total-content-pieces)
  (var-get total-content-pieces))

(define-read-only (is-content-category-approved (category-name (string-utf8 64)))
  (default-to false (map-get? approved-content-categories category-name)))

(define-read-only (get-creator-program-stats)
  {
    coordinator: (var-get creator-coordinator),
    total-content: (var-get total-content-pieces),
    earnings-rate: (var-get creator-earnings-rate)
  })