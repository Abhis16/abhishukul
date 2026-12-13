# Abhi Shukul’s site

This prototype builds static HTML from Markdown with Racket. Install the Markdown library and local math assets once per checkout environment.

```sh
raco pkg install --auto --skip-installed markdown
npm ci
```

Build from the project directory and serve the result locally.

```sh
racket build.rkt
python3 -m http.server 8765 --bind 127.0.0.1 --directory dist
```

Open <http://127.0.0.1:8765/>. After an edit, run `racket build.rkt` again and refresh the page.

Add posts under `content/posts/` and enter their slug, title, and ISO date in `posts.rktd`. The slug determines the filename and public URL. Set `(math? . #t)` on entries that use KaTeX. The Stokes’ theorem post demonstrates the inline and display delimiters.
