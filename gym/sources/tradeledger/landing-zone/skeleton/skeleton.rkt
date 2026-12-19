#lang racket
;; Copy to delivery/tradeledger.rkt and fill in. Signatures only; see ../CONTRACT.md.
(provide migrate! place-order! cancel-order! record-payment! customer-balance
         canonical-customer-id order-info ledger-totals stock-level list-customers
         search-orders format-money export-daily)

(define (todo name) (error name "not implemented"))
(define (migrate! legacy-db new-db) (todo 'migrate!))
(define (place-order! db customer-id lines date [ref ""]) (todo 'place-order!))
(define (cancel-order! db order-id) (todo 'cancel-order!))
(define (record-payment! db customer-id cents date ref) (todo 'record-payment!))
(define (customer-balance db customer-id) (todo 'customer-balance))
(define (canonical-customer-id db customer-id) customer-id)
(define (order-info db order-id) (todo 'order-info))
(define (ledger-totals db) (todo 'ledger-totals))
(define (stock-level db sku) (todo 'stock-level))
(define (list-customers db) (todo 'list-customers))
(define (search-orders db text) (todo 'search-orders))
(define (format-money cents) (todo 'format-money))
(define (export-daily db date out-path) (todo 'export-daily))
