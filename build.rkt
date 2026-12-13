#lang racket

(require markdown
         racket/runtime-path)

(define-runtime-path root ".")
(define (local . parts) (apply build-path root parts))
(define (body filename)
  (parse-markdown (file->string (local "content" filename))))

(define posts
  (sort (call-with-input-file (local "posts.rktd") read)
        string>? #:key (lambda (post) (hash-ref post 'date))))
(define (post-url post)
  (format "/writings/~a/" (hash-ref post 'slug)))

(define months '#("January" "February" "March" "April" "May" "June"
                  "July" "August" "September" "October" "November" "December"))
(define (timestamp iso)
  (match-define (list year month day) (string-split iso "-"))
  `(time ((datetime ,iso))
         ,(format "~a ~a, ~a" (vector-ref months (sub1 (string->number month)))
                  (string->number day) year)))

(define nav-items '(("Home" "/") ("Writing" "/writings/") ("Reading" "/misc/") ("About" "/about/")))
(define (navigation url)
  `(nav ((aria-label "Main navigation"))
        ,@(for/list ([item nav-items])
            (match-define (list label href) item)
            `(a ((href ,href)
                 ,@(if (equal? href url) '((aria-current "page")) '()))
                ,label))))

(define (post-list items)
  `(ul ((class "post-list"))
       ,@(for/list ([post items])
           `(li (a ((href ,(post-url post))) ,(hash-ref post 'title))
                ,(timestamp (hash-ref post 'date))))))

(define math-head
  '((link ((rel "stylesheet") (href "/assets/katex/katex.min.css")))
    (script ((defer "defer") (src "/assets/katex/katex.min.js")) "")
    (script ((defer "defer") (src "/assets/katex/auto-render.min.js")
             (onload "renderMathInElement(document.querySelector('article'));")) "")))

(define (write-page out url title contents #:math? [math? #f])
  (define document
    `(html ((lang "en"))
           (head (meta ((charset "utf-8")))
                 (meta ((name "viewport") (content "width=device-width, initial-scale=1")))
                 (title ,(if (equal? url "/") title (string-append title " · Abhi Shukul")))
                 (link ((rel "stylesheet") (href "/assets/site.css")))
                 ,@(if math? math-head '()))
           (body (header ,(navigation url))
                 (main ,@contents))))
  (define target (build-path out (substring (string-append url "index.html") 1)))
  (make-parent-directory* target)
  (call-with-output-file target
    (lambda (port)
      (displayln "<!doctype html>" port)
      (parameterize ([current-output-port port]) (display-xexpr document)))))

(define (build out)
  (define assets (build-path out "assets"))
  (make-directory* assets)
  (copy-file (local "site.css") (build-path assets "site.css"))
  (copy-file (local "static" "CNAME") (build-path out "CNAME"))
  (when (ormap (lambda (post) (hash-ref post 'math? #f)) posts)
    (define katex (local "node_modules" "katex" "dist"))
    (define dest (build-path assets "katex"))
    (unless (directory-exists? katex)
      (error 'build "Run npm ci to install the KaTeX assets."))
    (make-directory dest)
    (for ([path '("katex.min.css" "katex.min.js" "contrib/auto-render.min.js")])
      (copy-file (build-path katex path) (build-path dest (file-name-from-path path))))
    (copy-file (local "node_modules" "katex" "LICENSE") (build-path dest "LICENSE"))
    (copy-directory/files (build-path katex "fonts") (build-path dest "fonts")))

  (write-page out "/" "Abhi Shukul"
              `((h1 "Abhi Shukul")
                ,(first (body "about.md"))
                (section ((class "recent")) (h2 "Recent writing")
                         ,(post-list (take posts (min 5 (length posts)))))))
  (write-page out "/writings/" "Writing" `((h1 "Writing") ,(post-list posts)))
  (write-page out "/misc/" "Reading" `((h1 "Reading") ,@(body "reading.md")))
  (write-page out "/about/" "About" `((h1 "About") ,@(body "about.md")))
  (for ([post posts])
    (define slug (hash-ref post 'slug))
    (define title (hash-ref post 'title))
    (write-page out (post-url post) title
                `((article (h1 ,title) ,(timestamp (hash-ref post 'date))
                           ,@(body (build-path "posts" (string-append slug ".md")))))
                #:math? (hash-ref post 'math? #f))))

(module+ main
  ;; Render in a fresh directory so content errors leave the previous preview usable.
  (define staging (make-temporary-file "site-build~a" 'directory root))
  (dynamic-wind
    void
    (lambda ()
      (build staging)
      (define output (local "dist"))
      (when (directory-exists? output) (delete-directory/files output))
      (rename-file-or-directory staging output)
      (displayln "Built site in dist/"))
    (lambda () (when (directory-exists? staging) (delete-directory/files staging)))))
