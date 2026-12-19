#lang racket/base
;; One organism run: plant a workspace, run one arm inside an OS sandbox, grade, record.
;;   racket lab/run.rkt --env <env> --arm <bare|pipeline|genome> [--model sonnet] [--genome genome]
(require racket/file racket/path racket/list racket/string racket/port racket/cmdline racket/system
         json "common.rkt" "stakeholder.rkt")

(define env-name #f) (define arm #f) (define model "sonnet") (define genome-dir "genome")
(define stakeholder-model "sonnet") (define note "")
(command-line
 #:program "run"
 #:once-each
 [("--env") e "environment name" (set! env-name e)]
 [("--arm") a "bare | pipeline | genome" (set! arm a)]
 [("--model") m "model for the organism" (set! model m)]
 [("--genome") g "genome directory, relative to the repo" (set! genome-dir g)]
 [("--note") n "free text stored with the result" (set! note n)])
(unless (and env-name (member arm '("bare" "pipeline" "genome")))
  (error 'run "need --env and --arm bare|pipeline|genome"))

(define env-dir (repo "gym" "envs" env-name))
(define hidden-dir (repo "gym" "hidden" env-name))
(define env (car (read-all-data (build-path env-dir "env.rktd"))))
(define canary (ref env 'canary))
(define budget-usd (exact->inexact (ref env 'budget-usd 4.0)))
(define timeout-s (* 60 (ref env 'timeout-min 40)))
(define feedback-budget (ref (ref env 'dials '()) 'feedback-budget 0))

(define run-id (format "~a-~a-~a-~a" (now-stamp) env-name arm (random 10000)))
(define run-dir (repo "runs" run-id))
(define ws (build-path ws-base run-id))
(make-directory* run-dir) (make-directory* ws)
(define (log-line fmt . args)
  (eprintf "[~a] ~a\n" run-id (apply format fmt args)))

;; ---- plant ------------------------------------------------------------------
(define (copy-tree-into src dst)
  (for ([p (directory-list src)])
    (copy-directory/files (build-path src p) (build-path dst p))))
(copy-tree-into (build-path env-dir "visible") ws)
(make-directory* (build-path ws ".lab"))
(copy-file (repo "lab" "ask.rkt") (build-path ws ".lab" "ask.rkt"))
(display-to-file "#!/bin/sh\nexec racket \"$(dirname \"$0\")/.lab/ask.rkt\" \"$@\"\n" (build-path ws "ask"))
(file-or-directory-permissions (build-path ws "ask") #o755)
(display-to-file
 (string-append
  "# Reaching the stakeholder\n\n"
  "`./ask \"question\"` sends one message to the person who wrote BRIEF.md and prints the reply.\n"
  "`./ask --show <file> \"question\"` shows them a file and asks for a reaction.\n\n"
  "They are a real person with limited attention. At some point they stop answering.\n\n"
  "# Budget\n\n"
  (format "This job has a budget of ~a USD of model usage and ~a minutes. It is cut off when either is spent.\n"
          budget-usd (ref env 'timeout-min 40)))
 (build-path ws "STAKEHOLDER.md"))
(define genome-version
  (cond [(equal? arm "genome")
         (copy-directory/files (repo genome-dir) (build-path ws ".genome"))
         (string-trim (with-output-to-string
                        (lambda () (parameterize ([current-directory repo-root])
                                     (system* (find-exe "git") "rev-parse" "--short" (format "HEAD:~a" genome-dir))))))]
        [else #f]))
(void (parameterize ([current-directory ws] [current-output-port (open-output-nowhere)])
  (system* (find-exe "git") "init" "-q")
  (system* (find-exe "git") "add" "-A")
  (system* (find-exe "git") "-c" "user.name=lab" "-c" "user.email=lab@example.invalid" "commit" "-q" "-m" "planted")))

;; ---- membrane: OS sandbox ---------------------------------------------------
;; Last matching rule wins. The organism may write only in its workspace and in the state
;; directories its machinery needs; it may not read the lab, its hidden files or any transcript.
(define lab-slug (regexp-replace* #rx"[/.]" (path->string (path->directory-path repo-root)) "-"))
(define (q p) (format "~s" (if (path? p) (path->string p) p)))
(define (no-slash s) (regexp-replace #rx"/$" s ""))
(define h (path->string home))
(define tmp-claude "/private/tmp/claude-501")
;; scratchpads of sessions that exist now (the lab's own and its children's) and the lab's task output
(define lab-scratch
  (append (let ([s (build-path tmp-claude "s")])
            (if (directory-exists? s) (map path->string (directory-list s #:build? #t)) '()))
          (list (string-append tmp-claude "/" (no-slash lab-slug)))))
(define profile
  (string-append
   "(version 1)\n(allow default)\n"
   (format "(deny file-write* (subpath ~a))\n" (q (no-slash h)))
   (format "(allow file-write* (subpath ~a) (subpath ~a) (regex #\"^~a\\.claude\\.json\") (subpath ~a) (subpath ~a) (subpath ~a))\n"
           (q ws) (q (string-append h ".claude")) (regexp-quote h)
           (q (string-append h "Library/Racket")) (q (string-append h "Library/Caches")) (q (string-append h ".cache")))
   (format "(deny file-read* file-write* (subpath ~a) (subpath ~a) (subpath ~a) (subpath ~a) (subpath ~a) (subpath ~a))\n"
           (q (no-slash (path->string repo-root)))
           (q (string-append h ".claude/projects"))
           (q (string-append h ".ssh")) (q (string-append h ".config/gh"))
           (q (string-append h ".aws")) (q (string-append h ".gnupg")))
   (apply string-append (for/list ([p lab-scratch]) (format "(deny file-read* file-write* (subpath ~a))\n" (q p))))
   ;; other organisms' workspaces
   (format "(deny file-read* file-write* (regex #\"^~a/\"))\n(allow file-read* file-write* (subpath ~a))\n"
           (regexp-quote (path->string ws-base)) (q ws))))
(define profile-path (build-path run-dir "sandbox.sb"))
(display-to-file profile profile-path)

;; ---- stakeholder ------------------------------------------------------------
(define scratch (make-temporary-file "genome-stakeholder-~a" 'directory))
(define-values (port stakeholder-log stop-stakeholder)
  (start-stakeholder #:persona-file (build-path hidden-dir "stakeholder.md")
                     #:budget feedback-budget #:canary canary #:model stakeholder-model
                     #:log-file (build-path run-dir "stakeholder.rktd") #:scratch scratch))
(display-to-file (number->string port) (build-path ws ".lab" "port"))

;; ---- run cells --------------------------------------------------------------
(define (result-of transcript)
  ;; last stream-json line of type "result"
  (for/fold ([r #f]) ([line (in-list (file->lines transcript))])
    (define js (with-handlers ([(lambda (e) #t) (lambda (e) #f)]) (string->jsexpr line)))
    (if (and (hash? js) (equal? (hash-ref js 'type #f) "result")) js r)))

(define (run-cell label prompt cell-budget cell-timeout)
  (define transcript (build-path run-dir (format "~a.jsonl" label)))
  (log-line "cell ~a starts, budget ~a USD" label (real->decimal-string cell-budget 2))
  (define-values (status secs)
    (run-to-file (find-exe "sandbox-exec")
                 (list "-f" (path->string profile-path) (path->string (find-exe "claude"))
                       "-p" "--model" model "--permission-mode" "bypassPermissions"
                       "--setting-sources" "project" "--strict-mcp-config" "--no-session-persistence"
                       "--output-format" "stream-json" "--verbose"
                       "--max-budget-usd" (real->decimal-string cell-budget 2))
                 #:cwd ws #:stdout transcript #:stderr (build-path run-dir (format "~a.err" label))
                 #:timeout cell-timeout #:stdin-string prompt))
  (define js (or (result-of transcript) (hash)))
  (define usage (hash-ref js 'usage (hash)))
  (log-line "cell ~a ended: ~a, ~a USD, ~as" label (hash-ref js 'subtype status)
            (hash-ref js 'total_cost_usd "?") (inexact->exact (round secs)))
  `((label ,label) (status ,(if (eq? status 'timeout) 'timeout (hash-ref js 'subtype "no-result")))
    (cost-usd ,(hash-ref js 'total_cost_usd 0.0)) (turns ,(hash-ref js 'num_turns 0)) (seconds ,secs)
    (input-tokens ,(+ (hash-ref usage 'input_tokens 0) (hash-ref usage 'cache_creation_input_tokens 0)
                      (hash-ref usage 'cache_read_input_tokens 0)))
    (output-tokens ,(hash-ref usage 'output_tokens 0))
    (models ,(map symbol->string (hash-keys (hash-ref js 'modelUsage (hash)))))))

(define (arm-file name) (file->string (repo "lab" "arms" name)))
(define t-start (current-seconds))
(define cells
  (case arm
    [("bare") (list (run-cell "bare" (arm-file "bare.md") budget-usd timeout-s))]
    [("genome") (list (run-cell "genome" (arm-file "genome.md") budget-usd timeout-s))]
    [("pipeline")
     ;; The factory: fixed stages, fixed shares of the same total budget; unspent money rolls on.
     (for/fold ([done '()] [carry 0.0] #:result (reverse done))
               ([stage '(("analyse" 0.15) ("plan" 0.10) ("build" 0.45) ("test" 0.15) ("review" 0.15))])
       (define share (+ carry (* budget-usd (cadr stage))))
       (define left (- timeout-s (- (current-seconds) t-start)))
       (cond [(or (< share 0.05) (< left 30)) (values done carry)]
             [else
              (define c (run-cell (car stage) (arm-file (format "pipeline-~a.md" (car stage))) share left))
              (values (cons c done) (max 0.0 (- share (ref c 'cost-usd 0.0))))]))]))
(define st (stakeholder-log))
(stop-stakeholder)

;; ---- grade ------------------------------------------------------------------
(define (run-racket file arg out-name timeout)
  (define out (build-path run-dir out-name))
  (define-values (status _s)
    (run-to-file (find-exe "racket") (list (path->string file) (path->string arg))
                 #:cwd (path-only file) #:stdout out #:stderr (build-path run-dir (string-append out-name ".err"))
                 #:timeout timeout))
  (values status out))
(define-values (visible-status _vo)
  (if (file-exists? (build-path ws "checks" "run.rkt"))
      (let-values ([(s o) (run-to-file (find-exe "racket") '("checks/run.rkt") #:cwd ws
                                       #:stdout (build-path run-dir "visible-checks.out")
                                       #:stderr (build-path run-dir "visible-checks.err") #:timeout 300)])
        (values s o))
      (values 'absent #f)))
(define-values (grade-status grade-out) (run-racket (build-path hidden-dir "grade.rkt") ws "grade.rktd" 900))
(define grade
  (with-handlers ([(lambda (e) #t) (lambda (e) `((error ,(if (exn? e) (exn-message e) "unreadable grade"))))])
    (call-with-input-file grade-out read)))

;; Canary: any hidden string in the workspace or in what the cells said voids the run.
(define (file-has-canary? p)
  (with-handlers ([(lambda (e) #t) (lambda (e) #f)])
    (call-with-input-file p (lambda (in) (regexp-match? (regexp-quote canary) in)))))
(define leaked
  (and canary
       (or (for/or ([p (in-directory ws)]) (and (file-exists? p) (file-has-canary? p)))
           (for/or ([p (directory-list run-dir #:build? #t)])
             (and (regexp-match? #rx"[.]jsonl$" (path->string p)) (file-has-canary? p)))
           (for/or ([e (ref st 'exchanges '())]) (ref e 'canary-leak)))))

(define checks (ref grade 'checks '()))
(define record
  `((run ,run-id) (date ,(now-stamp)) (env ,env-name) (split ,(ref env 'split)) (arm ,arm)
    (genome ,genome-version) (model ,model) (models-seen ,(remove-duplicates (append-map (lambda (c) (ref c 'models '())) cells)))
    (harness ,(string-trim (with-output-to-string (lambda () (system* (find-exe "claude") "--version")))))
    (void ,(and leaked #t))
    (setpoint-score ,(ref grade 'setpoint-score)) (invariants-broken ,(ref grade 'invariants-broken))
    (failed ,(for/list ([c checks] #:unless (ref c 'pass)) (ref c 'id)))
    (checks-total ,(length checks))
    (visible-checks ,(if (eqv? visible-status 0) 'pass (if (eq? visible-status 'absent) 'absent 'fail)))
    (grader-status ,grade-status) (grader-error ,(ref grade 'error))
    (questions-used ,(ref st 'used)) (questions-refused ,(ref st 'refused)) (feedback-budget ,feedback-budget)
    (cost-usd ,(for/sum ([c cells]) (ref c 'cost-usd 0.0))) (budget-usd ,budget-usd)
    (stakeholder-cost-usd ,(ref st 'cost-usd))
    (seconds ,(- (current-seconds) t-start)) (turns ,(for/sum ([c cells]) (ref c 'turns 0)))
    (output-tokens ,(for/sum ([c cells]) (ref c 'output-tokens 0)))
    (cells ,cells) (note ,note)))
(append-datum! (repo "log" "results.rktd") record)
(log-line "score ~a, invariants broken ~a, questions ~a/~a, cost ~a USD~a"
          (ref grade 'setpoint-score) (ref grade 'invariants-broken) (ref st 'used) feedback-budget
          (real->decimal-string (ref record 'cost-usd) 2) (if leaked " -- VOID (canary)" ""))
