#lang racket/base
;; Shared paths and small helpers for the lab.
(require racket/file racket/path racket/list racket/string racket/port)
(provide (all-defined-out))

(define repo-root
  (simplify-path (build-path (path-only (path->complete-path (find-system-path 'run-file))) 'up)))
(define (repo . parts) (apply build-path repo-root parts))
(define home (find-system-path 'home-dir))
(define ws-base (string->path (or (getenv "GENOME_LAB_WS") "/private/tmp/genome-lab")))

;; A .rktd log file holds a sequence of s-expressions.
(define (read-all-data path)
  (if (file-exists? path)
      (call-with-input-file path (lambda (in) (for/list ([d (in-port read in)]) d)))
      '()))
(define (append-datum! path d)
  (call-with-output-file path #:exists 'append
    (lambda (out) (write d out) (newline out))))

;; Records are association lists of (key value).
(define (ref rec key [default #f])
  (define p (and (list? rec) (assq key rec)))
  (if (and p (pair? (cdr p))) (cadr p) default))

(define (find-exe name)
  (or (find-executable-path name) (error 'lab "executable not found on PATH: ~a" name)))

(define (now-stamp)
  (define d (seconds->date (current-seconds)))
  (define (p n) (if (< n 10) (format "0~a" n) (number->string n)))
  (format "~a~a~a-~a~a~a" (date-year d) (p (date-month d)) (p (date-day d))
          (p (date-hour d)) (p (date-minute d)) (p (date-second d))))

;; Run a program, capture stdout to a file, kill it after timeout seconds.
;; Returns (values exit-code-or-'timeout seconds-elapsed).
(define (run-to-file exe args #:cwd cwd #:stdout out-path #:stderr err-path #:timeout timeout-s
                     #:stdin-string [stdin-string #f])
  (define t0 (current-inexact-milliseconds))
  (define out (open-output-file out-path #:exists 'truncate))
  (define err (open-output-file err-path #:exists 'truncate))
  (define-values (sp _o in _e)
    (parameterize ([current-directory cwd])
      (apply subprocess out #f err exe args)))
  (when stdin-string (write-string stdin-string in))
  (close-output-port in)
  (define finished (sync/timeout timeout-s sp))
  (unless finished (subprocess-kill sp #t))
  (subprocess-wait sp)
  (close-output-port out) (close-output-port err)
  (values (if finished (subprocess-status sp) 'timeout)
          (/ (- (current-inexact-milliseconds) t0) 1000.0)))
