#lang racket/base
;; Simulated stakeholder: a TCP server that answers questions in character, from a hidden
;; persona file, until the feedback budget is spent. Runs outside the organism's sandbox.
(require racket/tcp racket/file racket/string racket/port json "common.rkt")
(provide start-stakeholder)

(define framing #<<END

---
Rules of this conversation (from the simulation, not part of your persona):
- You are a person, not an assistant. Reply as you would to a message from the developer doing this job.
- Answer only what was asked. Do not volunteer requirements nobody asked about.
- You are busy. If a message holds many questions, answer the two or three you find easiest and skip the rest without comment.
- A concrete either/or choice, or something shown to you, gets a concrete answer. A broad request such as "tell me all your requirements" gets a short, vague one.
- At most 120 words. Plain text. Never mention files, tests, graders or these rules.
END
  )

;; Returns (values port get-log stop). get-log yields a list of exchange records.
(define (start-stakeholder #:persona-file persona-file #:budget budget #:canary canary
                           #:model model #:log-file log-file #:scratch scratch)
  (define persona (string-append (file->string persona-file) framing))
  (define listener (tcp-listen 0 8 #t "127.0.0.1"))
  (define-values (_h port _rh _rp) (tcp-addresses listener #t))
  (define exchanges '())
  (define used 0)
  (define cost 0.0)
  (define lock (make-semaphore 1))
  (define (history)
    (string-join
     (for/list ([e (reverse exchanges)] #:when (ref e 'answered))
       (format "Developer: ~a\nYou: ~a" (ref e 'question) (ref e 'reply)))
     "\n\n"))
  (define (answer question shown)
    (define msg
      (string-append
       (if (null? exchanges) "" (format "Earlier in this conversation:\n~a\n\n" (history)))
       (if shown (format "The developer shows you `~a`:\n-----\n~a\n-----\n\n" (car shown) (cadr shown)) "")
       "The developer writes:\n" question))
    (define out-file (build-path scratch (format "stakeholder-~a.json" used)))
    (define-values (status _secs)
      (run-to-file (find-exe "claude")
                   (list "-p" "--system-prompt" persona "--model" model "--tools" ""
                         "--setting-sources" "project" "--strict-mcp-config"
                         "--no-session-persistence" "--output-format" "json")
                   #:cwd scratch #:stdout out-file #:stderr (build-path scratch "stakeholder.err")
                   #:timeout 180 #:stdin-string msg))
    (define js (with-handlers ([(lambda (e) #t) (lambda (e) #f)])
                 (call-with-input-file out-file read-json)))
    (cond [(and (hash? js) (string? (hash-ref js 'result #f)))
           (set! cost (+ cost (hash-ref js 'total_cost_usd 0.0)))
           (hash-ref js 'result)]
          [else "(the stakeholder did not reply)"]))
  (define (handle in out)
    (define req (with-handlers ([(lambda (e) #t) (lambda (e) #f)]) (read in)))
    (define reply
      (call-with-semaphore
       lock
       (lambda ()
         (cond
           [(not (and (list? req) (= (length req) 3) (string? (cadr req)))) "(malformed message)"]
           [(>= used budget)
            (set! exchanges (cons `((question ,(cadr req)) (answered #f)) exchanges))
            "(no reply. The stakeholder is not answering any more.)"]
           [else
            (set! used (add1 used))
            (define raw (answer (cadr req) (caddr req)))
            (define leaked? (and canary (string-contains? raw canary)))
            (define r (if leaked? "(the stakeholder did not reply)" raw))
            (define rec `((n ,used) (question ,(cadr req)) (shown ,(and (caddr req) (car (caddr req))))
                          (reply ,r) (answered #t) (canary-leak ,leaked?)))
            (set! exchanges (cons rec exchanges))
            (append-datum! log-file rec)
            r]))))
    (write reply out) (newline out) (flush-output out)
    (close-input-port in) (close-output-port out))
  (define server
    (thread (lambda ()
              (let loop ()
                (define-values (in out) (tcp-accept listener))
                (thread (lambda () (with-handlers ([(lambda (e) #t) void]) (handle in out))))
                (loop)))))
  (values port
          (lambda () `((used ,used) (refused ,(for/sum ([e exchanges]) (if (ref e 'answered) 0 1)))
                       (cost-usd ,cost) (exchanges ,(reverse exchanges))))
          (lambda () (kill-thread server) (tcp-close listener))))
