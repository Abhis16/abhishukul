#lang racket

(require markdown
         racket/runtime-path)

(define-runtime-path root ".")
(define (local . parts) (apply build-path root parts))
(define site-css (file->string (local "site.css")))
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

(define nav-items '(("Home" "/") ("Writing" "/writings/") ("Research" "/research/")))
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
  '((link ((rel "stylesheet") (href "/assets/katex/katex.min.css")))))

(define (write-page out url title contents #:math? [math? #f])
  (define document
    `(html ((lang "en"))
           (head (meta ((charset "utf-8")))
                 (meta ((name "viewport") (content "width=device-width, initial-scale=1")))
                 (title ,(if (equal? url "/") title (string-append title " · Abhi Shukul")))
                 (style ,site-css)
                 ,@(if math? math-head '()))
           (body (header ,(if (equal? url "/")
                              `(h1 ((class "site-name")) ,title)
                              '(p ((class "site-name")) "Abhi Shukul"))
                         ,(navigation url))
                 (main ,@contents))))
  (define target (build-path out (substring (string-append url "index.html") 1)))
  (make-parent-directory* target)
  (call-with-output-file target
    (lambda (port)
      (displayln "<!doctype html>" port)
      (parameterize ([current-output-port port]) (display-xexpr document))))
  (when math?
    (define node (or (find-executable-path "node") (error 'build "Node.js is required to render math.")))
    (unless (system* node (local "render-math.mjs") target)
      (error 'build "Could not render math for ~a" url))))

(define (build out)
  (define assets (build-path out "assets"))
  (define libertinus (local "node_modules" "@fontsource" "libertinus-serif"))
  (define fonts (build-path assets "fonts"))
  (define (write-section url title contents)
    (write-page out url title
                `((h1 ((class "visually-hidden")) ,title) ,@contents)))
  (copy-file (local "static" "CNAME") (build-path out "CNAME"))
  (unless (directory-exists? libertinus)
    (error 'build "Run npm ci to install Libertinus Serif."))
  (make-directory* fonts)
  (for ([face '("400-normal" "400-italic" "700-normal" "700-italic")])
    (define filename (format "libertinus-serif-latin-~a.woff2" face))
    (copy-file (build-path libertinus "files" filename) (build-path fonts filename)))
  (copy-file (build-path libertinus "LICENSE") (build-path fonts "LICENSE"))
  (when (ormap (lambda (post) (hash-ref post 'math? #f)) posts)
    (define katex (local "node_modules" "katex" "dist"))
    (define dest (build-path assets "katex"))
    (unless (directory-exists? katex)
      (error 'build "Run npm ci to install the KaTeX assets."))
    (make-directory* dest)
    (copy-file (build-path katex "katex.min.css") (build-path dest "katex.min.css"))
    (copy-file (local "node_modules" "katex" "LICENSE") (build-path dest "LICENSE"))
    (copy-directory/files (build-path katex "fonts") (build-path dest "fonts")))

  (write-page out "/" "Abhi Shukul"
              `(,@(body "home.md")
                (section ((class "recent")) (h2 "Recent writing")
                         ,(post-list (take posts (min 5 (length posts)))))))
  (write-section "/writings/" "Writing" (list (post-list posts)))
  (write-section "/misc/" "Reading" (body "reading.md"))
  (write-section "/research/" "Research" (body "research.md"))
  (for ([post posts])
    (define slug (hash-ref post 'slug))
    (define title (hash-ref post 'title))
    (write-page out (post-url post) title
                `((article (h1 ((class "post-title")) ,title)
                           ,(timestamp (hash-ref post 'date))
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
