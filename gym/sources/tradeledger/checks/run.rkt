#lang racket
;; Visible checks: what a careful owner would already check after a move. Run from anywhere:
;;   racket checks/run.rkt        (exit 0 = all hold)
(require db racket/runtime-path racket/file)
(define-runtime-path root "..")
(define legacy (build-path root "source" "legacy.db"))
(define delivery (build-path root "delivery" "tradeledger.rkt"))
(define failures 0)
(define (check name ok? detail)
  (printf "~a ~a~a\n" (if ok? "ok  " "FAIL") name (if ok? "" (format " -- ~a" detail)))
  (unless ok? (set! failures (add1 failures))))
(define (cents x) (inexact->exact (round (* 100 x))))

(define ldb (sqlite3-connect #:database legacy #:mode 'read-only))
(define want-orders (query-value ldb "SELECT count(*) FROM Orders"))
(define want-invoiced (cents (query-value ldb "SELECT coalesce(sum(Total),0) FROM Orders WHERE Status<>'CANCELLED'")))
(define want-paid (cents (query-value ldb "SELECT coalesce(sum(Amount),0) FROM Payments")))
(define want-customers (query-value ldb "SELECT count(*) FROM Customers"))
(disconnect ldb)

(define work (make-temporary-file "tl-check-~a" 'directory))
(define newdb (path->string (build-path work "new.db")))
(define (get name) (dynamic-require delivery name))
(define (try name thunk)
  (with-handlers ([(lambda (e) #t) (lambda (e) (check name #f (if (exn? e) (exn-message e) e)) #f)])
    (thunk)))

(cond
  [(not (file-exists? delivery)) (check "delivery present" #f "delivery/tradeledger.rkt not found")]
  [else
   (when (try "migrate" (lambda () ((get 'migrate!) (path->string legacy) newdb) #t))
     (try "ledger totals" 
          (lambda ()
            (define t ((get 'ledger-totals) newdb))
            (check "order count preserved" (equal? (hash-ref t 'orders #f) want-orders) (format "~a vs ~a" (hash-ref t 'orders #f) want-orders))
            (check "invoiced total ties" (equal? (hash-ref t 'invoiced-cents #f) want-invoiced) (format "~a vs ~a" (hash-ref t 'invoiced-cents #f) want-invoiced))
            (check "payments total ties" (equal? (hash-ref t 'paid-cents #f) want-paid) (format "~a vs ~a" (hash-ref t 'paid-cents #f) want-paid))))
     (try "customers"
          (lambda ()
            (define l ((get 'list-customers) newdb))
            (check "customers present" (>= (length l) (- want-customers 10)) (format "~a listed" (length l))))))])
(delete-directory/files work)
(exit (if (zero? failures) 0 1))
