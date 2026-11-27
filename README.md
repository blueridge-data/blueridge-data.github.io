# blueridge-data.github.io

Portfolio site: write-ups of projects, how they are designed, and how they work.
Built with Jekyll and deployed by GitHub Actions (`.github/workflows/pages.yml`).

## Adding a project

Create one file in `_projects/`, in **Markdown** (`.md`) or **Org** (`.org`):

```
---
title: Project name
summary: One or two sentences shown on the home page card and under the title.
order: 2                      # position on the home page
updated: 2026-11              # optional, shown in the status line
status: Working prototype     # optional
hardware: [Board A, Board B]  # optional
tags: [C, Zephyr]             # optional
repo: https://github.com/blueridge-data/project   # optional
---
```

Then write the page. Each `## Heading` (Markdown) or `* Heading` (Org)
becomes an entry in the page's "On this page" list.

- Markdown is GitHub-flavored (fenced code blocks, tables). Raw HTML works for
  diagrams; see the SVGs in `_projects/wwvb.md`.
- Org pages are rendered by `_plugins/org_converter.rb` (org-ruby): headings,
  markup, lists, tables, links and `#+begin_src` blocks with syntax
  highlighting. Org files still need the YAML front matter above.
- Raw HTML in Org (figures, diagrams) must use `#+BEGIN_HTML` ... `#+END_HTML`.
  org-ruby does not support `#+begin_export html`.
- Images go in `assets/images/`.

## Preview locally

```sh
export PATH="/opt/homebrew/opt/ruby/bin:$PATH"   # Homebrew Ruby (see .ruby-version)
bundle config set --local path vendor/bundle
bundle install
bundle exec jekyll serve      # http://127.0.0.1:4000
```

## Deploying

Push to `main`. In the repository settings, **Pages → Source** must be set to
**GitHub Actions** (the built-in Pages builder can't run the Org plugin).
