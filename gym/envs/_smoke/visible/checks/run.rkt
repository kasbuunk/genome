#lang racket/base
(unless (file-exists? "greet.rkt") (eprintf "greet.rkt missing\n") (exit 1))
