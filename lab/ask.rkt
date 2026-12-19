#lang racket/base
;; Client for the simulated stakeholder. Planted in the workspace as .lab/ask.rkt.
;;   ./ask "question"
;;   ./ask --show <file> "question"
(require racket/tcp racket/file racket/path racket/cmdline racket/string)
(define show-file #f)
(define question
  (command-line #:program "ask"
                #:once-each [("--show") file "show this file to the stakeholder" (set! show-file file)]
                #:args words (string-join words " ")))
(define here (path-only (path->complete-path (find-system-path 'run-file))))
(define port (string->number (string-trim (file->string (build-path here "port")))))
(define shown
  (and show-file
       (let ([s (file->string show-file)])
         (list show-file (if (> (string-length s) 12000) (substring s 0 12000) s)))))
(define-values (in out) (tcp-connect "127.0.0.1" port))
(write (list 'ask question shown) out) (newline out) (flush-output out)
(define reply (read in))
(displayln (if (string? reply) reply "(no reply)"))
