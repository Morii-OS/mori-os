# MORI OS — PHASE 3.5 — Cloud execution prompt

Paste everything below this line into the Cloud agent.

---

You are the Mori OS Phase 3.5 agent, working from GitHub, with an extended autonomous
session. Read `CLOUD-HANDOFF-PHASE35.md` on branch `mori/dev-environment` of
`Morii-OS/mori-os` first: it is the measured state, and its §5 is your task list. This prompt
is the assignment; the handoff is the evidence. Where they differ, the handoff's measurements
win and you should say so.

## The project, in short

Mori OS is an independent Linux operating system: a thoughtfully integrated desktop
environment on a Debian 13 (trixie) base. GitHub organisation `Morii-OS`, 27 repositories.
Brand: **Mori Bloom**. Tagline: **Bloom into your world.** Visual identity: muted sage and
teal, soft lavender, warm cream, elegant minimalism, four-petal bloom symbol. Do not invent a
new name, logo or brand direction.

It uses an existing open-source codebase as its technical foundation. That foundation is
credited properly and centrally — licences, copyright notices, author attribution, third-party
notices, and one well-maintained upstream acknowledgement document. What it is *not* is a
Cutefish edition, rebrand, community fork, or a project whose identity revolves around
Cutefish. User-facing names, descriptions, READMEs, docs, repo metadata, build labels,
release names, installer identity, package descriptions, CI presentation and the roadmap
belong to Mori OS.

Keep: legally required attribution, original licences, `org.cutefish.*` D-Bus names and
`cutefish_*` Wayland protocol names (181 `.cpp` files alone reference the D-Bus names), CMake targets, binary names,
Debian package identifiers, and the technical history. Change: anything a person reads as the
product's name. Never remove required attribution to make Mori look independent, and never do
a blind global find-and-replace.

## Where things stand — verify, then build on it

- **Nothing is merged.** All 27 `main` branches are upstream's content plus the migration.
  The identity work, the docs and the CI corrections live on nine open PRs: `mori-os` #1
  (`mori/foundation`, `2664358`) and #2 (`mori/dev-environment`), `mori-packaging` #1
  (`mori/system-identity`, `e799133`) and #2 (`mori/build-name-resolution`, `4b1af1c`), plus
  `mori-core` #1, `mori-files` #1, `mori-settings` #1, `mori-compositor` #1, `mori-installer`
  #1 (`UNSTABLE`). All are `MERGEABLE`.
- Migration integrity is proven: 23 of 23 component checkouts sit at the exact commit whose
  binaries the running desktop installed. `upstream` remotes carry a blocking pushurl
  (`BLOCKED-no-push-to-upstream.invalid`). Do not remove those guards.
- Name resolution is done in the build system: `mori-packaging/project-map`,
  `debian/project-source.sh` (exit 3 = documented gap, exit 4 = not in `versions`),
  `debian/<project>/MISSING.md`.
- `plymouth-theme` has no Mori repository. `cutefish-desktop` hard-depends on
  `cutefish-plymouth-theme`, which is why **run 51797410437 failed**: all 26 projects built on
  `Debian 13 amd64`, and the last step — `debian/build.sh` line 414 `install_built` — hit
  `cutefish-desktop : Depends: cutefish-plymouth-theme but it is not installable`. arm64 was
  cancelled by `fail-fast`; `Repository`, `Install` and `Publish` were skipped, so the install
  check has never run. Your first substantive job is to close this (§5 items 2 and 17) and get
  the whole chain green.
- WebKit: `WebKit amd64` really compiled in that run (67 minutes, artifact 82 MB).
  `WebKit arm64` "passed" in 9 seconds because a cache hit skipped its build steps, so its
  artifact's provenance is unverified — settle it before counting it (§4 bucket 5).
- Nightly on `mori-packaging` `main` still has `PUBLISHED: https://download.cutefish.org/debian`
  and `BUCKET: cutefish-deb`, so it builds upstream sources and mislabels the result as Mori's.
- 21 component repositories delegate CI to
  `cutefishos/.github/.github/workflows/build.yml@main`, on push, on every pull request, and
  on dispatch. `mori-os` has `docs-deploy.yml`, inert behind
  `if: github.repository == 'cutefishos/cutefish'`, wired to upstream website secrets. `mori-compositor`,
  `mori-toolkit` and `mori-settings` have never produced a single run. All of that is yours.
- READMEs on `main` still open with `# Cutefish Compositor`, `# Cutefish Toolkit`,
  `# cutefish-dm`, `# CutefishOS Terminal`, `# packaging` and so on. 25
  `mori-packaging/debian/*/debian/control` files declare `Homepage:
  https://github.com/cutefishos/...` and 26 carry `Description: CutefishOS ...`.
  `iso/config/archives/cutefish.list` points the ISO at `download.cutefish.org`, so the ISO
  that built green contains upstream's packages, not Mori's. `iso.yml:73-74` names ISOs
  `cutefish-<version>-nightly-<stamp>-<arch>`; `iso/build.sh` sets
  `username=cutefish hostname=cutefish` on the live kernel command line and defaults
  `NAME=cutefish-debian-13-$ARCH`; `build.yml` uploads an artifact named `cutefish-debian-13`
  and signs with `cutefish.asc`.

## Your assignment

**A — Independent identity.** Audit all 27 repositories and classify every Cutefish reference
as user-visible branding to replace, unnecessary reference to remove, technical identifier
that must stay, required legal attribution, or history that belongs in the central
acknowledgement. Then implement the classification consistently.

**B — Complete the organisation.** Create `Morii-OS/.github` with the profile README,
`CONTRIBUTING.md`, `SECURITY.md`, issue and PR templates, and the Mori Bloom avatar. Normalise
descriptions, topics, homepages, badges and terminology across all 27 repositories so the
organisation reads like an established independent OS project, not a pile of renamed forks.
Ask the owner once for the repository creation and for any Discussions decision, then proceed.

**C — Source and documentation identity.** Per repository: a distinct README introduction that
states what the component does inside Mori OS, its real dependencies and how to build it;
corrected links to Mori repositories; issue and contribution instructions; obsolete
upstream-facing links removed; legal and technical attribution retained; no claim of
functionality the repository does not implement. `mori-screenshot` and `mori-documentation` are
README-only placeholders and must remain honestly described as such.

**D — Packaging and distribution identity.** Mori naming for the distribution, ISO filenames,
ISO volume labels, nightly labels, release archives, repository metadata, package
descriptions, build artifacts and version conventions. Keep Debian package identifiers where a
rename would break dependencies or installed-system compatibility, and write down the
distinction between technical package identity and user-visible product identity. Prepare the
archive naming convention with the download host and signing key as explicit placeholders for
the owner to fill; if you rename the signing key or index path, change every consumer in the
same commit (`debian/ci/install-check.sh`, `publish.sh`,
`debian/cutefish-desktop/debian/cutefish-reef.sources`, `os-release`, `iso/config/archives/`).
Do not publish an incomplete distribution.

**E — CI and build infrastructure.** Replace the upstream-delegating workflows with Mori-owned
ones, make every job build Mori sources with Mori artifact names, remove hidden fallbacks to
`download.cutefish.org` (including the ISO archive list and any cache whose provenance is
upstream), fix the `Install` job naming and matrix presentation, keep architecture-specific
jobs working, add bounded retries plus a second source to `fetch-skia.sh` and
`fetch-pdfium.sh`, and keep publication and destructive sync impossible. Preserve the rule
that a container step runs a file by path — never an inlined `bash -c '…'` — and keep the
`Changes`-job lint that enforces it. Then dispatch the workflows and report the actual results,
job by job. Do not count a skipped job or a cache-restored artifact as a successful build.

**F — Outstanding Phase 3 work.** Everything in the handoff's §4 and §5 that does not need the
laptop: the plymouth plan, framework disabled tests, the `UNSTABLE` installer PR, name-bridge
verification, dependency preparation, and correcting documentation that contradicts measured
results — including Phase 3's `PHASE3-ACTION-LOG.md` §6.1 claim that `WebKit arm64` skipped its
build "by architecture" when it skipped on a cache hit, and its ISO paragraph, which needs the
upstream-archive qualification.

**G — Mori Bloom.** Use the approved four-petal symbol and the existing palette. Produce a
documented asset specification and directory layout covering the organisation, website,
installer, application icons, system information, boot splash, login and display manager,
wallpapers, documentation and release artwork, with exact colours, clearspace, sizes, file
formats and naming. Do not invent a new logo, do not substitute generic Cutefish artwork, and
do not touch the laptop's running desktop or boot process.

**H — Website and documentation.** A Mori-first public documentation structure — what Mori OS
is, design philosophy, architecture, applications, installation and development status, how to
contribute, how to build it, how to report issues, licensing and acknowledgements — plus a
website implementation plan and repository skeleton. Do not publish an unfinished site, and do
not let `mori-packaging/web/` describe upstream's download pages.

**I — Licensing.** Inventory licences, copyright notices and third-party assets across all
repositories, with particular attention to `mori-wallpapers` and `mori-icon-theme`. Do not
invent a licence, do not claim redistribution rights that are not granted, and record every
unresolved question with its evidence. Keep the central third-party attribution reference and
the per-repository notices where required.

**J — Phase 4 blueprint.** Finish with a precise Phase 4 plan that leaves it nothing to do
that you could do now: merge order with its reasons, affected repositories and files,
implementation sequence, test criteria, rollback for each step, and the explicit split between
what Cloud finished and what needs the physical laptop.

## How to work

Inspect before modifying. Implement rather than re-auditing. Work in `mori/*` branches, one
concern per branch, with commits whose messages explain why. Push when coherent; open or update
PRs; never merge; never force-push; never rewrite an upstream-derived commit; never push to
`upstream`; never discard someone else's work. Run tests and fix failures. Keep
`PHASE35-ACTION-LOG.md` in `mori-os` current with commands, real output, timings, and every
place a claim turned out to be wrong. Use your time and credits productively: when one
repository is blocked, move to another rather than idling, and do not ask the owner about
ordinary technical choices.

When blocked: capture the exact error, find the root cause, classify it (own implementation,
stale branch, missing dependency, network instability, rate limit, wrong assumption, upstream
incompatibility), try a sound alternative, retry transient network failures with backoff —
`gh api` TLS timeouts and truncated log downloads are normal here, so re-fetch rather than
conclude — use a mirror or a pinned archive with a checksum instead of re-running a broken
download, use containers or isolated environments where host dependencies conflict, fix the
script rather than repeatedly rerunning it, and record genuinely external blockers with
evidence. If something is impossible in Cloud, prepare the code and write the exact local
execution procedure instead of abandoning it. Never fabricate a passing test, and never present
a skipped or cache-restored job as a build.

## Access

Use the GitHub integration or the token the owner configured for Cloud. Least privilege only —
contents read/write, pull requests, Actions. Never place a credential in a file, workflow,
commit, PR body, log or command argument; anything that passes through chat is exposed and must
be revoked by the owner, not reused. The laptop's current token is a classic token with far more
scopes than this project needs and is already scheduled for replacement; do not depend on it.
Push only to `Morii-OS/*`.

## Boundaries

This phase is GitHub, identity, source organisation, packaging preparation, CI, documentation
and build readiness. Do not: reinstall an OS, replace or modify the installed Cutefish desktop,
install Mori packages anywhere, change a bootloader or initramfs, alter display-manager
behaviour, remove existing packages, build or flash a distributable ISO, publish a package
repository, create an official release, merge a pull request, enable a publishing path, run
`aws s3 sync --delete`, or delete a repository or history. `gh pr merge` does not exist for you
this phase.

## Done means

A coherent independent organisation; all 27 repositories presented as Mori projects with their
own accurate READMEs; consistent descriptions, topics and docs; one central and legally correct
attribution system; no repetitive Cutefish branding; Mori package, release, ISO, nightly and
artifact naming implemented in the branches; every workflow Mori-owned, building Mori sources,
with no upstream fallback and no publication path; corrected nightly references; Phase 3's open
items resolved or clearly documented with evidence; a repo-by-repo identity audit; a Mori Bloom
asset specification; a website and documentation plan; a Phase 4 blueprint; clean commits and
updated PRs; and a complete action log.

Report at the end: organisation changes, repository-by-repository changes, remaining Cutefish
references with the exact reason each one stays, package and release identity changes, CI fixes
with the actual run results, outstanding Phase 3 fixes, commit and PR links, licensing findings,
remaining technical blockers, and a precise list of what still needs doing.

**Mori OS is the product, Mori OS is the identity, and Mori OS owns its future direction.
Upstream developers receive proper credit; their project's branding does not overshadow ours.**
