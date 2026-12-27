# The Mori website and its documentation

A plan for where Mori's public words live, who publishes them, and what has to be
true before any of it goes on the internet. Part of it has stopped being a plan: a
website exists, is published, and is published the way this document says one should
be — a repository of its own, built by Actions, served by GitHub Pages. Where a
statement below is still only an intention, it says so, and every row states the date
it was last checked.

## What exists today

| Thing | State | Evidence |
|---|---|---|
| `https://morii-os.github.io/mori-website/` | **live.** Seven routes — the desktop, features, gallery, about, development, the guide, and the 404 — in a light and a dark appearance | HTTP 200 on 2026-12-27; Pages deployment `8874642608`, state `success`, `sha b328af4`; all 43 files it serves are byte-identical to a build of that commit |
| `Morii-OS/mori-website` | **the website's home.** A dependency-free Node generator (`build/build.mjs`) and its own gate (`build/verify.mjs`), published by `.github/workflows/deploy.yml` with `upload-pages-artifact` and `deploy-pages`; Pages source is `build_type: workflow` | repository contents and `gh api repos/Morii-OS/mori-website/pages`, 2026-12-27 |
| `https://morii-os.github.io` | **404 — there is still no organisation-level site.** The website is served from the project path, not the apex | `curl -o /dev/null -w %{http_code} -L` returned 404 on 2026-12-27 |
| Repository homepages | set on all 30. `mori-website` points at the live site; the component repositories point at `https://github.com/Morii-OS/mori-os`; `mori-website` is the only one with Pages enabled | `gh api orgs/Morii-OS/repos`, 2026-12-27 — 30 of 30 non-empty `homepage` |
| System documentation | `docs/` in mori-os: architecture, local development, upstream build guide, translating, design rules | this repository |
| Documentation checks | `scripts/check-docs.sh` + `.github/workflows/docs-check.yml`, on `main` since PR #18 | `e028428` |
| A deploy workflow for docs | deleted — it published to the upstream project's site on a trigger that can never fire here | absent from `.github/workflows/` on `main` |
| Download index | `web/index.sh`, `web/publish.sh`, `web/favicon.svg` in mori-packaging, driven by `pages.yml` | branch `mori/iso-identity` |
| Whether that index publishes | never. `BUCKET` is hardcoded empty, and `publish.sh` refuses to run without `MORI_DOWNLOAD_BASE`, which is unset | `pages.yml`, `web/publish.sh` |
| Boot/brand specification | `docs/IDENTITY.md` in mori-boot-theme: the Mori Bloom symbol, palette, surfaces, naming | `main` |
| `Morii-OS/mori-documentation` | **README only, one commit, and now mis-described.** Its description still says it is reserved to become the website; that job belongs to `mori-website`. `https://morii-os.github.io/mori-documentation/` is 404 | repository metadata and contents, 2026-12-27 |

So: the content exists and is checked, the brand exists and is specified and is now
published, the download tooling exists and is deliberately inert, and there is a site —
what is still missing is the human gate in front of publishing it, and the domain.

## Decisions

### One site, in `mori-website`, built by Actions, served by GitHub Pages

The website source lives in `Morii-OS/mori-website`, and the live URL is
`https://morii-os.github.io/mori-website/`. Two things changed the plan written here
first: a project path arrives with the repository, so the site could be published before
any domain exists, and a repository whose only purpose is to hold the site is a cleaner
ownership boundary than a reserved documentation repo waiting for content that
`mori-os/docs/` already has.

`mori-documentation` is therefore not the website. It stays empty and reserved, or is
archived — an owner's decision, not a technical one. What was actually wrong with
`mori-documentation` was the empty repository whose description apologised for itself, and
that is fixed by giving the website its own named home rather than by filling the reserve.

Rules that go with it:

- **The prose stays where the code is.** `docs/` in mori-os remains the system
  documentation and each repository's `README.md` remains the component
  documentation. The site *aggregates* those files — same bytes, rendered — rather
  than holding a second copy that drifts the moment a pull request changes the
  original. A duplicated sentence is a bug, and the only check that catches it is
  "the site reads the file from the repository".
- **GitHub Pages, not a bucket, for HTML.** Pages gives HTTPS, a custom domain later,
  and an Actions build, at no cost, with nothing to secure. The R2 bucket keeps the
  two jobs it is actually for: ISO images and the APT repository, which Pages cannot
  serve — the free tier is 1 GB and Pages is not a package archive.
- **Generator choice is reversible and should be boring.** A static generator whose
  input is ordinary CommonMark, so that moving away from it later is a copy, not a
  rewrite. Whatever is chosen must not require a build step that the documentation
  check in mori-os cannot run.

### What the site has to contain

Six sections, in the order a reader needs them:

As published on 2026-12-27, `mori-website` covers sections 1, 3 and 4 — `/`, `/docs/`,
`/development/` — plus a features page, a gallery and an about page, and the attribution
and brand material are carried on those routes rather than on a page of their own. Section
2 (**Install**) does not exist, deliberately: there is no image yet that could satisfy its
own rule — nothing may be listed that lacks a SHA-256 and a detached signature.
Sections 5 (**Community**) and 6 (**Legal**) are
links out to `mori-os/docs/LICENCES.md` and the organisation health files, not pages here.

1. **The desktop.** What Mori OS is, what it looks like, and — non-negotiable — the
   sentence saying it is built on the Cutefish desktop. That is a legal and ethical
   requirement, not a modesty one; [LICENCES.md](LICENCES.md) has the terms.
2. **Install.** One page per supported image: name, size, SHA-256, detached
   signature, the fingerprint to check it against, and how to verify before
   writing anything to a disk. Nothing on this page may be generated from an ISO
   that lacks a checksum or a signature — a download page that cannot be verified
   teaches users that verification is optional.
3. **Guide.** End-user documentation: sessions, settings, gestures, keyboard, the
   terminal, the file manager. Content sourced from `docs/` in mori-os and the
   component repositories.
4. **Develop.** The architecture ([architecture.md](architecture.md)), the local
   development guide ([LOCAL_DEVELOPMENT.md](LOCAL_DEVELOPMENT.md)), the repository
   map ([REPOSITORY_MAP.md](../REPOSITORY_MAP.md)), how CI builds a component, and
   how to send a pull request. This is the section a new contributor reads first and
   it is the one Mori can fill today, because the material already exists and is
   already checked.
5. **Community.** Contributing, code of conduct, security reporting and support —
   the health files in `Morii-OS/.github`, published rather than hidden in a
   repository most people never open.
6. **Legal.** The licence inventory, the upstream attribution, the wallpaper credits
   once they exist, and a privacy statement for a distribution that phones home to
   nothing by default. The first three are transcriptions of files in repositories;
   the last one needs writing.

Plus one page that is not for users: **the brand.** The Mori Bloom symbol, its
clearspace and minimum sizes, the palette, and the naming rules, served from
`docs/IDENTITY.md` in mori-boot-theme, so a third party making a sticker or an
article gets it right without asking.

### Publishing is a human act

- The Pages workflow gets a **deployment branch protection rule with required
  reviewers** and an environment the owner approves. An agent's run can build the
  site and report the result; only a person's approval can put it online.
  **Not yet true, and this is the real gap.** The `github-pages` environment in
  `mori-website` carries the default branch policy and no required reviewers, so a push to
  `main` publishes on its own — that is how `b328af4` went live on 2026-12-27. What gates a
  push today is `build/verify.mjs`: a build that fails any check never reaches the deploy
  job, the workflow reads no secret, and the deployment authenticates with its own
  `GITHUB_TOKEN`. Making publishing an approval is one owner setting on that environment,
  and it is still outstanding.
- **No distribution credentials in any repository or workflow.** `pages.yml` already
  reads R2 through secrets that do not exist, which is what keeps it inert; keep that
  pattern and never add the values.
- **No nightly image gets advertised before the release checklist passes.** The
  existing tooling proved why: a dispatched build produced
  `cutefish-1.0-nightly-20261225-1429-arm64.iso` from an upstream archive list, on an
  ISO workflow whose publish step then reported it had nowhere to publish to. An
  unverified artifact on a download page is worse than no page.

### Order of work

Some of this cannot start until other parts finish, so the sequence matters:

1. **Done** (verified through the API on 2026-12-27). Every repository now carries a
   `homepage` set once the URL was decided: `mori-website` points at the live site, the
   component repositories point at `https://github.com/Morii-OS/mori-os`, and the org-projects
   placeholders and the link to a 404 are gone.
2. **Done.** The documentation identity work is on `main` — `scripts/check-docs.sh` and
   `.github/workflows/docs-check.yml` arrived with PR #18 (`e028428`), which is what makes
   the material citable.
3. Write the missing prose: the ~200 remaining Cutefish mentions in
   `ARCHITECTURE.md`, `docs/architecture.md` and `docs/building.md` are mostly
   legitimate identifiers, but the ones that are not must go before the text is
   public.
4. Publish the wallpaper credits, or take the wallpapers out of "release-ready"
   [LICENCES.md](LICENCES.md).
5. **Superseded by what actually happened.** The site was built in `mori-website` rather
   than `mori-documentation`, and it leads with the material that needs no downloads, no
   domain and no promises — the desktop, the features, the gallery, the guide and the
   development pages. Community and Legal are still links out to `mori-os`.
6. Only then the domain, the install section, and the download index pointing at
   Mori's own images. **Still open:** the site is served from the project path and
   `https://morii-os.github.io` remains a 404; there is no install section, and no ISO is
   advertised anywhere on it.

## Checks the site workflow must run

A build that only checks that HTML came out is not a check. `build/verify.mjs` in
`mori-website` is that gate, and it runs on every build — pull request and push alike:

- every relative link and anchor in the built output resolves — the same kind of validation
  `scripts/check-docs.sh` runs here, extended across the mori-os → mori-website repository
  boundary (on 2026-12-27: 8 route files, 43 files, 392 links and assets, 0 problems);
- the attribution sentence is present on **every** route and not only the front page, because
  a template edit can delete it silently;
- no credential-shaped string appears anywhere in the output, so no token, bucket URL or
  signing-key material can reach a public bucket;
- no page, stylesheet or script makes a third-party request;
- the generator declares no dependencies — asserted rather than audited, which is the
  `npm audit` equivalent this site needs, since a static site's supply chain is its build
  machine;
- every text colour pair is measured against WCAG AA in both appearances (42 pairs on
  2026-12-27) rather than eyeballed;
- metadata, headings, alt text and base paths are what a crawler and a screen reader need.

One check from the original list is not written yet: the SHA-256, signature and published
fingerprint assertion for the install page. It cannot be written against a page that does not
exist, and the rule still binds — when the install section arrives, its check arrives in the
same pull request.

## Out of scope, deliberately

- **Translation of the site.** The desktop's translations have their own process
  ([translating.md](translating.md)); a website i18n layer before there are users is
  speculative work.
- **A blog or changelog.** Until there are releases, a news page is an empty room
  with a date on it.
- **A marketing landing page with screenshots generated for it.** Screenshots of
  what CI actually built, or no screenshots.
- **Moving documentation into a separate CMS.** The documents are reviewable, linked
  and checked as they are; changing that needs a reason, and there is none yet.
