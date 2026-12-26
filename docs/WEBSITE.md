# The Mori website and its documentation

A plan for where Mori's public words live, who publishes them, and what has to be
true before any of it goes on the internet. This is a design document, not a record:
nothing in it has been built, no site is published, and no publishing path has been
enabled.

## What exists today

| Thing | State | Evidence |
|---|---|---|
| `https://morii-os.github.io` | **404 — there is no site** | `curl -o /dev/null -w %{http_code} -L` returned 404 on 2026-12-25 |
| `mori-compositor` repository homepage | `https://morii-os.github.io`, i.e. a link to nothing | repository metadata |
| 26 other repositories' homepages | `https://github.com/orgs/Morii-OS/projects`, the default placeholder | repository metadata |
| System documentation | `docs/` in mori-os: architecture, local development, upstream build guide, translating, design rules | this repository |
| Documentation checks | `scripts/check-docs.sh` + `.github/workflows/docs-check.yml`, added in mori-os PR #4 | branch `mori/docs-identity` |
| A deploy workflow for docs | deleted in that same PR — it published to the upstream project's site on a trigger that can never fire here | branch `mori/docs-identity` |
| Download index | `web/index.sh`, `web/publish.sh`, `web/favicon.svg` in mori-packaging, driven by `pages.yml` | branch `mori/iso-identity` |
| Whether that index publishes | never. `BUCKET` is hardcoded empty, and `publish.sh` refuses to run without `MORI_DOWNLOAD_BASE`, which is unset | `pages.yml`, `web/publish.sh` |
| Boot/brand specification | `docs/IDENTITY.md` in mori-boot-theme: the Mori Bloom symbol, palette, surfaces, naming | `main` |
| `Morii-OS/mori-documentation` | empty reserved repository, description says documentation currently lives in mori-os | repository metadata |

So: the content exists and is checked, the brand exists and is specified, the
download tooling exists and is deliberately inert, and there is no site.

## Decisions

### One site, in `mori-documentation`, built by Actions, served by GitHub Pages

Make `Morii-OS/mori-documentation` the website source. It is already reserved for
exactly this, it is empty, and giving it a job ends the awkward state where an
organisation has a repository whose description apologises for being unused.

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

1. Set the repository `homepage` for all 29 repositories once the URL is decided —
   26 currently point at the org projects placeholder and one points at a 404.
   A site is not required to fix metadata, so this can and should happen first.
2. Land the documentation identity work in mori-os (PR #4 and its stack), which is
   what makes the material citable.
3. Write the missing prose: the ~200 remaining Cutefish mentions in
   `ARCHITECTURE.md`, `docs/architecture.md` and `docs/building.md` are mostly
   legitimate identifiers, but the ones that are not must go before the text is
   public.
4. Publish the wallpaper credits, or take the wallpapers out of "release-ready"
   [LICENCES.md](LICENCES.md).
5. Build `mori-documentation` with sections 4 and 5 first — develop and community —
   because they need no downloads, no domain, and no promises.
6. Only then the domain, the install section, and the download index pointing at
   Mori's own images.

## Checks the site workflow must run

A build that only checks that HTML came out is not a check. The site's workflow runs:

- the same relative-link and anchor validation as `scripts/check-docs.sh`, extended
  to links that cross the mori-os → mori-documentation repository boundary;
- an assertion that the attribution sentence is present on the front page, because a
  template edit can delete it silently;
- an assertion that every file listed on the install page has a SHA-256 and a
  signature, and that the fingerprint on the page equals the published key;
- a credential scan over the built output, so no token, bucket URL or signing key
  material reaches a public bucket;
- `npm audit`/`pip audit`-equivalent for the generator's own dependencies, since a
  static site's supply chain is its build machine.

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
