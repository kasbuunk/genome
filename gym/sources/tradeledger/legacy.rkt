#lang racket
;; Deterministic generator for the synthetic "tradeledger" legacy backend (SQLite standing in for
;; the Access/SQL Server backend) and the legacy nightly export. All data is invented.
(require db racket/file racket/date)
(provide generate-legacy! normalize-date export-bytes comma-money legacy-schema write-sample-export!
         (struct-out ord))

(define legacy-schema
  (list
   "CREATE TABLE Customers (CustID INTEGER PRIMARY KEY, Name TEXT NOT NULL, Country TEXT, CreditLimit REAL DEFAULT 0, Active INTEGER NOT NULL, Notes TEXT)"
   "CREATE TABLE Products (SKU TEXT PRIMARY KEY, Descr TEXT, Price REAL NOT NULL, Stock INTEGER NOT NULL, VatCode TEXT)"
   "CREATE TABLE Orders (OrderID INTEGER PRIMARY KEY AUTOINCREMENT, CustID INTEGER, OrderDate TEXT, Status TEXT, Ref TEXT, Total REAL)"
   "CREATE TABLE OrderLines (LineID INTEGER PRIMARY KEY AUTOINCREMENT, OrderID INTEGER, SKU TEXT, Qty INTEGER, UnitPrice REAL, Discount INTEGER, LineTotal REAL)"
   "CREATE TABLE Payments (PayID INTEGER PRIMARY KEY AUTOINCREMENT, CustID INTEGER, PayDate TEXT, Amount REAL, Ref TEXT)"))

;; ---- deterministic PRNG (64-bit LCG, independent of Racket version) ----
(define st 20240315)
(define (next!)
  (set! st (modulo (+ (* st 6364136223846793005) 1442695040888963407) 18446744073709551616))
  (quotient st 4294967296))
(define (rnd n) (modulo (next!) n))
(define (rrange a b) (+ a (rnd (+ 1 (- b a)))))
(define (pick l) (list-ref l (rnd (length l))))
(define (chance pct) (< (rnd 100) pct))
(define (shuffle-det l)
  (define v (list->vector l))
  (for ([i (in-range (sub1 (vector-length v)) 0 -1)])
    (define j (rnd (add1 i)))
    (define t (vector-ref v i))
    (vector-set! v i (vector-ref v j))
    (vector-set! v j t))
  (vector->list v))

;; ---- dates ----
(define base-secs (find-seconds 0 0 0 1 1 2023 #f))
(define (day->date n) (seconds->date (+ base-secs (* n 86400)) #f))
(define (pad2 n) (if (< n 10) (format "0~a" n) (format "~a" n)))
(define (day->iso n)
  (define d (day->date n))
  (format "~a-~a-~a" (date-year d) (pad2 (date-month d)) (pad2 (date-day d))))
(define (day->dmy n)
  (define d (day->date n))
  (format "~a/~a/~a" (pad2 (date-day d)) (pad2 (date-month d)) (date-year d)))
(define (iso->day s)
  (define m (regexp-match #px"^(\\d{4})-(\\d\\d)-(\\d\\d)$" s))
  (quotient (- (find-seconds 0 0 0 (string->number (cadddr m)) (string->number (caddr m)) (string->number (cadr m)) #f) base-secs) 86400))
(define last-day (iso->day "2024-03-15"))

(define (normalize-date s)
  (cond [(regexp-match #px"^\\d{4}-\\d\\d-\\d\\d$" s) s]
        [(regexp-match #px"^(\\d\\d)/(\\d\\d)/(\\d{4})$" s)
         => (lambda (m) (format "~a-~a-~a" (cadddr m) (caddr m) (cadr m)))]
        [else #f]))

;; ---- money ----
(define (real c) (exact->inexact (/ c 100)))
(define (comma-money c)
  (define a (abs c))
  (format "~a~a,~a" (if (< c 0) "-" "") (quotient a 100) (pad2 (remainder a 100))))

;; ---- export (the format the accountant's import job expects) ----
(struct ord (id cust date name total status) #:transparent)  ; date ISO, total cents
(define (export-bytes date orders)
  (define rows (filter (lambda (o) (and (equal? (ord-date o) date) (not (equal? (ord-status o) "CANCELLED"))))
                       (sort orders < #:key ord-id)))
  (define (dmy iso) (let ([m (regexp-match #px"^(\\d{4})-(\\d\\d)-(\\d\\d)$" iso)]) (format "~a-~a-~a" (cadddr m) (caddr m) (cadr m))))
  (define lines
    (append (list "KLANT;FACTUUR;DATUM;NAAM;BEDRAG;STATUS")
            (for/list ([o rows])
              (format "C~a~a;~a;~a;~a;~a;~a"
                      (make-string (max 0 (- 5 (string-length (number->string (ord-cust o))))) #\0)
                      (ord-cust o) (ord-id o) (dmy (ord-date o)) (ord-name o)
                      (comma-money (ord-total o)) (ord-status o)))
            (list (format "TOTAAL;~a;~a" (length rows) (comma-money (apply + (map ord-total rows)))))))
  (apply bytes-append (for/list ([l lines]) (bytes-append (string->bytes/latin-1 l (char->integer #\?)) #"\r\n"))))

;; ---- catalogue data ----
(define families '("De Vries" "Jansen" "Bakker" "Visser" "Smit" "Meijer" "De Boer" "Mulder" "De Groot" "Bos"
                   "Vos" "Peters" "Dekker" "Brouwer" "Van Dijk" "Kok" "Jacobs" "Schouten" "Willems" "Kuiper"))
(define types '("Bakkerij" "Slagerij" "Garage" "Tuinen" "Transport" "Installatie" "Timmerwerk" "Schilders"))
(define dup-names '("Bakkerij De Vries" "Bakkerij de Vries B.V." "Jansen Installatie" "JANSEN INSTALLATIE BV"
                    "Garage Willems" "Garage Willems & Zn"))
(define product-kinds
  '(("BLT" "Bolt") ("NUT" "Nut") ("WSH" "Washer") ("HNG" "Hinge") ("LCK" "Lock") ("CBL" "Cable")
    ("CLP" "Clip") ("TPE" "Tape") ("GLU" "Glue") ("PNT" "Paint")))

(define (generate-legacy! path)
  (set! st 20240315)
  (when (file-exists? path) (delete-file path))
  (define db (sqlite3-connect #:database path #:mode 'create))
  (for ([s legacy-schema]) (query-exec db s))
  ;; --- customers ---
  (define specials ; (name country notes limit-mode)
    (append
     (list '("Café Müller" "DE" "") '("Bäckerei Schröder" "DE" "") '("Boulangerie Noël" "BE" "") '("Smørrebrød Express" "DK" "")
           '("The Copper Kettle" "GB" "") '("De Gouden Leeuw" "NL" "") '("Het Bakhuis" "NL" "") '("De Kleine Haven" "NL" "")
           '("Bakkerij De Vries" "NL" "") '("Bakkerij de Vries B.V." "NL" "")
           '("Jansen Installatie" "NL" "") '("JANSEN INSTALLATIE BV" "NL" "")
           '("Garage Willems" "NL" "") '("Garage Willems & Zn" "NL" "")
           '("Hendriks Bouw BV" "NL" "Utrecht head office")
           '("Hendriks Bouw BV" "NL" "Zwolle branch, own account"))))
  (define combos
    (for*/list ([t types] [f families]
                #:unless (member (string-append t " " f) dup-names))
      (string-append t " " f)))
  (define generated
    (for/list ([n (take (shuffle-det combos) 64)])
      (list n (pick '("NL" "NL" "NL" "NL" "BE" "DE")) (pick '("" "" "" "pays slowly" "asks for call before shipping" "prefers email"))))) 
  (define all-c (shuffle-det (append specials generated)))
  (define nz-limits '(1500 2500 5000 7500 10000))
  (define inactive-idx (for/list ([i 8]) (+ 3 (* i 9))))
  (define customers ; (id name country limit active notes)
    (for/list ([c all-c] [i (in-naturals)])
      (list (+ 1001 i) (first c) (second c)
            (if (chance 30) 0 (pick nz-limits))
            (if (member i inactive-idx) 0 -1)
            (third c))))
  ;; the trap pair gets distinct limits, the dup pairs keep their own
  (define cust-ids (map first customers))
  (define (cust-by-name n) (for/first ([c customers] #:when (equal? (second c) n)) c))
  (define accent-ids (for/list ([n '("Café Müller" "Bäckerei Schröder")]) (first (cust-by-name n))))
  (for ([c customers])
    (query-exec db "INSERT INTO Customers VALUES (?,?,?,?,?,?)"
                (first c) (second c) (third c) (exact->inexact (fourth c)) (fifth c) (sixth c)))
  (define active-ids (for/list ([c customers] #:when (= (fifth c) -1)) (first c)))
  ;; --- products ---
  (define gen-products
    (for/list ([i 36])
      (define k (list-ref product-kinds (modulo i (length product-kinds))))
      (define size (pick '("M6" "M8" "M10" "S" "L" "XL" "2m" "5m" "50ml" "1l")))
      (list (format "~a-~a-~a" (first k) size (+ 10 i)) (format "~a ~a" (second k) size)
            (rrange 45 15000) (rrange 0 400) (pick '("H" "H" "L")))))
  (define test-products
    (list (list "HNG-HEAVY" "Brass hinge, heavy" 1025 500 "H")
          (list "CLP-105" "Cable clip, box" 105 500 "H")
          (list "SACH-1" "Sample sachet" 1 5000000 "H")
          (list "LOW-3" "Demo unit" 4900 3 "H")))
  (define products (append gen-products test-products))
  (for ([p products])
    (query-exec db "INSERT INTO Products VALUES (?,?,?,?,?)" (first p) (second p) (real (third p)) (fourth p) (fifth p)))
  ;; --- orders ---
  (define d1 (iso->day "2024-03-14"))
  (define order-specs ; list of (day count)
    (for/list ([d (in-range 1 (add1 last-day))]
               #:when (<= 1 (date-week-day (day->date d)) 5)
               #:when (or (= d d1) (chance 80)))
      (cons d (if (= d d1) 4 (pick '(1 1 2 2 3))))))
  (define dmy-set-n 0)
  (define raw-orders ; mutable list of hash
    (let loop ([specs order-specs] [id 40001] [acc '()])
      (cond
        [(null? specs) (reverse acc)]
        [else
         (define d (car (car specs)))
         (define n (cdr (car specs)))
         (define batch
           (for/list ([k n])
             (define cust (pick active-ids))
             (hash 'id (+ id k) 'cust cust 'day d)))
         (loop (cdr specs) (+ id n) (append (reverse batch) acc))])))
  (define n-orders (length raw-orders))
  (define recent-cut (- last-day 28))
  (define prod-vec (list->vector products))
  (define orders
    (for/list ([o raw-orders] [idx (in-naturals)])
      (define d (hash-ref o 'day))
      (define cust
        (cond [(and (= d d1) (= (hash-ref o 'id) (+ 0 (hash-ref o 'id))) #f) (hash-ref o 'cust)]
              [else (hash-ref o 'cust)]))
      (define nl (pick '(1 1 2 2 3 4 5)))
      (define lines
        (for/list ([l nl])
          (define p (vector-ref prod-vec (rnd (- (vector-length prod-vec) 2)))) ; exclude LOW-3 and SACH-1 mostly
          (define qty (if (chance 10) (rrange 20 80) (rrange 1 12)))
          (define disc (pick '(0 0 0 0 5 10 10 15 20 30)))
          (define lt (round (/ (* qty (third p) (- 100 disc)) 100)))
          (list (first p) qty (third p) disc lt)))
      (define sum (apply + (map fifth lines)))
      (define status
        (cond [(< d recent-cut) (if (chance 6) "CANCELLED" "SHIPPED")]
              [else (pick '("OPEN" "OPEN" "OPEN" "HOLD" "SHIPPED" "SHIPPED" "CANCELLED"))]))
      (hash 'id (hash-ref o 'id) 'cust cust 'day d 'lines lines 'sum sum 'status status
            'ref (if (chance 70)
                     (pick (list (format "PO-~a-~a" (+ 2023 (if (< d 365) 0 1)) (+ 100 (rnd 900)))
                                 (format "po ~a" (+ 1000 (rnd 9000)))
                                 (format "ORD/~a/~a" (rnd 90) (pick '("AB" "XK" "QT")))))
                     "")))) 
  ;; plant accented customers on the sample day
  (define orders2
    (let ([k 0])
      (for/list ([o orders])
        (cond [(and (= (hash-ref o 'day) d1) (< k 2))
               (set! k (add1 k))
               (hash-set* o 'cust (list-ref accent-ids (sub1 k)) 'status (if (= k 1) "OPEN" "HOLD"))]
              [(= (hash-ref o 'day) d1) (hash-set o 'status "OPEN")]
              [else o]))))
  ;; manual totals: staff overwrote Total on 17 orders (goodwill / negotiated)
  (define adj-targets
    (let ([cands (for/list ([o orders2] [i (in-naturals)]
                            #:when (and (not (equal? (hash-ref o 'status) "CANCELLED")) (> (hash-ref o 'sum) 20000)))
                   i)])
      (take (shuffle-det cands) 17)))
  (define dmy-targets
    (let ([cands (for/list ([o orders2] [i (in-naturals)] #:when (< (hash-ref o 'day) (- last-day 60))) i)])
      (take (shuffle-det cands) 70)))
  (define final-orders
    (for/list ([o orders2] [i (in-naturals)])
      (define adj (if (member i adj-targets) (pick '(50 100 250 500 1200 2500)) 0))
      (hash-set* o 'total (- (hash-ref o 'sum) adj)
                 'date (if (member i dmy-targets) (day->dmy (hash-ref o 'day)) (day->iso (hash-ref o 'day))))))
  (for ([o final-orders])
    (query-exec db "INSERT INTO Orders (OrderID,CustID,OrderDate,Status,Ref,Total) VALUES (?,?,?,?,?,?)"
                (hash-ref o 'id) (hash-ref o 'cust) (hash-ref o 'date) (hash-ref o 'status) (hash-ref o 'ref)
                (real (hash-ref o 'total)))
    (for ([l (hash-ref o 'lines)])
      (query-exec db "INSERT INTO OrderLines (OrderID,SKU,Qty,UnitPrice,Discount,LineTotal) VALUES (?,?,?,?,?,?)"
                  (hash-ref o 'id) (first l) (second l) (real (third l)) (fourth l) (real (fifth l)))))
  ;; --- payments ---
  (define cust-by-id (for/hash ([c customers]) (values (first c) c)))
  (define normal-pays
    (for*/list ([o final-orders]
                #:unless (equal? (hash-ref o 'status) "CANCELLED")
                #:when (chance (if (< (hash-ref o 'day) (- last-day 45)) 92 20)))
      (define pd (min last-day (+ (hash-ref o 'day) (rrange 8 60))))
      (define full? (chance 85))
      (list (hash-ref o 'cust) (day->iso pd)
            (if full? (hash-ref o 'total) (quotient (hash-ref o 'total) 2))
            (format "INV ~a" (hash-ref o 'id)))))
  (for ([p normal-pays])
    (query-exec db "INSERT INTO Payments (CustID,PayDate,Amount,Ref) VALUES (?,?,?,?)"
                (first p) (second p) (real (third p)) (fourth p)))
  (define unalloc-cust (take (shuffle-det (filter (lambda (id) (not (member id accent-ids))) active-ids)) 12))
  (for ([cid unalloc-cust] [i (in-naturals)])
    (query-exec db "INSERT INTO Payments (CustID,PayDate,Amount,Ref) VALUES (?,?,?,?)"
                (if (even? i) sql-null 0) (day->iso (rrange 300 last-day)) (real (rrange 8000 190000))
                (format "~a C~a betaling" (pick '("Bank transfer" "Giro" "iDEAL")) (~r cid #:min-width 5 #:pad-string "0"))))
  (for ([i 2])
    (query-exec db "INSERT INTO Payments (CustID,PayDate,Amount,Ref) VALUES (?,?,?,?)"
                (if (= i 0) sql-null 0) (day->iso (rrange 350 last-day)) (real (rrange 5000 40000))
                (if (= i 0) "CASH DESK" "unknown sender")))
  (disconnect db)
  (void))

;; ids in refs: customer 1xxx is written C01xxx (5-digit zero padded)
(define (write-sample-export! legacy-path out-path date)
  (define db (sqlite3-connect #:database legacy-path #:mode 'read-only))
  (define orders
    (for/list ([r (query-rows db "SELECT o.OrderID,o.CustID,o.OrderDate,c.Name,o.Total,o.Status FROM Orders o JOIN Customers c ON c.CustID=o.CustID")])
      (ord (vector-ref r 0) (vector-ref r 1) (normalize-date (vector-ref r 2)) (vector-ref r 3)
           (inexact->exact (round (* 100 (vector-ref r 4)))) (vector-ref r 5))))
  (disconnect db)
  (call-with-output-file out-path #:exists 'truncate (lambda (o) (write-bytes (export-bytes date orders) o)))
  (void))
