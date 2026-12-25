# Mori OS — Phase 3.5 Cloud Handoff

Prepared 2026-12-25 15:55 UTC on the development laptop (`~/Projects/Mori-OS/`), by the
Phase 3 agent, for the Phase 3.5 Cloud agent. Everything below was read out of the
repositories, the GitHub API and the CI logs at that time; nothing is carried over from a
summary. Where a claim could not be verified it says so, and the command that would settle
it is named.

This document is the state. `CLOUD-PROMPT-PHASE35.md` beside it is the assignment.

---

## 1. Exact current project state

**Organisation:** [github.com/Morii-OS](https://github.com/Morii-OS), 27 repositories, all
private-or-public as migrated (they are public). Every repository except
`mori-screenshot` and `mori-documentation` has an `upstream` remote pointing at
`github.com/cutefishos/*` with `remote.upstream.pushurl` set to
`BLOCKED-no-push-to-upstream.invalid`. Verified repo by repo, 25 of 27 guarded, 2 with no
upstream remote because they have no upstream.

**Lineage:** the migration preserved upstream history and, more importantly, upstream
*commits*: 23 of 23 component checkouts are at the exact commit whose binaries the running
desktop installed (`mori-compositor 0419151`, `mori-core edf144f`, `mori-display-manager
4e6adca`, `mori-files 1e7ae30`, `mori-framework 9c61873`, `mori-toolkit ffbc7e7`, and the
rest — full table in `PHASE3-ACTION-LOG.md` §8.4).

**Identity already implemented:**

| What | Where | State |
|---|---|---|
| `ID=mori`, `ID_LIKE=debian`, `VERSION_CODENAME=trixie` | `mori-packaging` branch `mori/system-identity`, `debian/cutefish-desktop/debian/os-release` | PR #1, unmerged |
| Session label `Mori OS` in the display manager | `mori-core` branch `mori/session-branding` | PR #1, unmerged |
| `ID=mori` accepted by the file manager | `mori-files` branch `mori/os-release-compat` | PR #1, unmerged |
| Visible product name in Settings | `mori-settings` branch `mori/branding` | PR #1, unmerged, 6 `tr()` strings, translations stale |
| Shell self-reporting (notification server, `_NET_WM_NAME`, inhibitor `who`) | `mori-compositor` branch `mori/branding` | PR #1, unmerged |
| Installer branding | `mori-installer` branch `mori/branding` | PR #1, unmerged, **never compiled** |
| Documentation hub, vision, architecture, repository map, attribution, roadmap | `mori-os` branch `mori/foundation` | PR #1, unmerged — **none of these exist on `main`** |
| Local development guide + Phase 2/3 action logs | `mori-os` branch `mori/dev-environment` | PR #2, unmerged |
| Build-time name resolution + CI corrections | `mori-packaging` branch `mori/build-name-resolution` | PR #2, unmerged |

**Nothing is merged.** `main` in all 27 repositories is still upstream's content plus the
migration. That single fact explains most of §5 below: on `main`, Mori has no docs, no
`ID=mori`, no corrected CI, and a nightly that builds upstream sources.

**Builds proven locally (laptop, `--snapshot --build`, not installed):** toolkit, framework,
`cutefish-ghostty-vt`, and the consumers that do not need a blocked dependency. 39 `.deb`
files, 379 MB, in `mori-packaging/out/debian/`. Skia (114 MB) and PDFium (29 MB) trees in
`third_party/`, pinned Zig 0.17.1 (412 MB) in `.build/zig`. All of it reproducible; none of
it needs transferring.

## 2. Repository and branch inventory

Local workspace (`~/Projects/Mori-OS/`, 27 checkouts): **every worktree clean** — zero
staged, zero unstaged, zero untracked files, zero commits ahead of `origin`. There is no
unpushed work anywhere. Phase 2's four staged files were committed on `mori/dev-environment`
and are inside PR #2.

| Repo | Local branch | HEAD | Pushed | Open PR | Notes |
|---|---|---|---|---|---|
| `mori-os` | `mori/dev-environment` | `9a304d9` | yes | #2 (CLEAN) | also holds local `main`, `mori/foundation` (`2664358`, PR #1, CLEAN) |
| `mori-packaging` | `mori/build-name-resolution` | `4b1af1c` | yes | #2 (CLEAN) | local `mori/ci-guard-probe` is throwaway: 8 commits, **never pushed**, safe to delete |
| `mori-compositor` | `main` | `0419151` | yes | #1 `mori/branding` (`91c068e`) | branch exists on origin only |
| `mori-core` | `main` | `edf144f` | yes | #1 `mori/session-branding` (`2ab121c`) | branch on origin only |
| `mori-files` | `main` | `1e7ae30` | yes | #1 `mori/os-release-compat` (`6dd3356`) | branch on origin only |
| `mori-settings` | `main` | `2b1163e` | yes | #1 `mori/branding` (`514bc35`) | branch on origin only |
| `mori-installer` | `main` | `1d27859` | yes | #1 `mori/branding` (`f26b625`) | **`mergeStateStatus=UNSTABLE`** — the only one |
| `mori-packaging` | | | | #1 `mori/system-identity` (`e799133`) | |
| the other 19 repos | `main` | = upstream | yes | none | |

All nine PRs are `MERGEABLE`. Sizes: `mori-os` #2 9 files +2148/−8, `mori-os` #1 10 files
+1354/−20, `mori-packaging` #2 13 files +605/−111, `mori-packaging` #1 3 files +23/−9, and
the five component PRs at 1–8 files each.

**Consequence for the Cloud agent:** 25 of 27 checkouts are on `main` locally, so the
identity work is only visible on branches. Read PR heads from origin, not from `main`.

## 3. Work that exists only on the laptop, and how to transfer it

Nothing needs transferring for the code. Two things exist only here:

1. **Evidence logs.** The full text of the failing CI jobs was pulled here and analysed
   here. The same logs are on GitHub (`gh run view 51797410437 --repo
   Morii-OS/mori-packaging -j 160137968779 --log`); the root cause is quoted in §4 so the
   Cloud agent does not need to re-fetch them.
2. **Build outputs** (`mori-packaging/out`, `third_party`, `.build/zig`). Deliberately
   excluded from git (`third_party` is in `.git/info/exclude`). Cloud should rebuild in a
   container rather than expect these.

If Cloud needs a host-verified fact that cannot be re-derived from GitHub — for example
which package version the running desktop has, or what `apt-get -s install libmpv-dev`
would remove — it must be listed for the laptop instead of guessed.

## 4. Outstanding Phase 3 work, classified

The eight buckets the owner asked for. Each row says what is *measured*, not what a document
claims.

**(1) Complete**

- Repository migration with commit-for-commit integrity, upstream push guards, no history
  rewrite.
- `mori-packaging/project-map` + `debian/project-source.sh`: 23 renames resolved inside the
  build; `build.sh --map` prints project → checkout → commit; exit 3 = documented gap, exit
  4 = not in `versions`.
- Container-script extraction (`debian/ci/build-packages.sh`, `build-webkit.sh`,
  `index-repository.sh`, `install-check.sh`, `iso/ci-build.sh`) and the `Changes`-job lint
  that rejects an inlined `bash -e…o pipefail -c '`. Verified: run 51797410437 got past the
  point where the previous run died at 46 seconds.
- Publish guards: `BUCKET: ""`, `PUBLISHED: ""`, upload gated on `workflow_dispatch` +
  `publish: true`, on the branch.
- `iso.yml` plumbing: run 51799836088 built both architectures in 9 m 48 s with nothing
  uploaded. See §5 item 12 for what that image actually contains.
- Local development documentation, Phase 2 and Phase 3 action logs, PR descriptions.

**(2) Partially complete**

- **Package identity.** `ID=mori` exists on a branch; package names, D-Bus names, Wayland
  protocol names, binary names and CMake targets are still upstream's — intentionally, since
  renaming them breaks dependencies. 25 `debian/*/debian/control` files carry
  `Homepage: https://github.com/cutefishos/...` and 26 `Description:` lines say
  "CutefishOS". Not started.
- **Branding PRs.** Reviewed, recommended for merge, unmerged, and `mori-installer` #1 is
  `UNSTABLE`.
- **Documentation.** `mori-os` holds the right content on the wrong branch; `main` has none
  of it.

**(3) Not started**

- Organisation profile repository (`Morii-OS/.github`) and community health files.
- Per-repository README introductions (see §5 for the current H1s).
- Mori archive/ISO/release naming conventions.
- Mori Bloom asset specification; boot splash; login/DM branding; website structure.
- Third-party licence audit of wallpapers, icons and fonts.
- `po/` refresh after the branding string changes.

**(4) Failed and needs repair**

- **Run 51797410437 `Debian 13 amd64` — failed at 15:10:33 UTC, and it is not a script bug.**
  All 26 projects built; the job died at the last one, when `debian/build.sh`'s
  `install_built` (line 414) ran `apt-get install --yes --reinstall` on the metapackage:

  ```
  The following packages have unmet dependencies:
   cutefish-desktop : Depends: cutefish-plymouth-theme but it is not installable
                      Recommends: fonts-inter but it is not going to be installed
  E: Unable to correct problems, you have held broken packages.
     1. cutefish-desktop:amd64=1.0+git20261225140930.4b1af1c+ci20261225142323 is selected for install
     2. cutefish-desktop:amd64 Depends cutefish-plymouth-theme
        but none of the choices are installable: [no choices]
  ```

  This is the documented `plymouth-theme` gap (`debian/plymouth-theme/MISSING.md`) meeting a
  hard dependency. Mori cannot produce an installable desktop metapackage until a Mori
  plymouth theme exists or the dependency is restructured. Fix options are in §5 item 2.
- `Debian 13 arm64` was cancelled 15 s later by the matrix `fail-fast` default, so arm64
  packages are unverified — the quoting fix is proven on amd64 only.
- `Repository`, `Install` and `Publish` were **skipped**, so the install check that Phase 3
  wrote has still never executed. Note the jobs API renders the skipped entry with its
  unexpanded name `Install ${{ matrix.arch }}`; confirm the matrix fans out to
  `Install amd64` and `Install arm64` on a run where `Repository` succeeds.

**(5) Waiting for external CI / awaiting a run**

- Tonight's 18:00 UTC nightly on `mori-packaging` `main` will queue behind the manual runs on
  `group: packages` and then build **upstream** projects, because `main` still carries
  `PUBLISHED: https://download.cutefish.org/debian` (line 30) and `BUCKET: cutefish-deb`
  (line 29). It cannot publish — no secrets are configured — but its artifacts are upstream's,
  and its logs will look like a Mori nightly. Either merge `mori-packaging` #2 or accept the
  mislabel.
- WebKit: `WebKit amd64` genuinely compiled in run 51797410437 — `Free disk space`,
  `Check out WebKit` and `Build` all ran and passed, 14:23 → 15:30:53 UTC, artifact
  `webkit-amd64` at 82,116,691 bytes. `WebKit arm64` reported success in 9 seconds because
  `steps.cache.outputs.cache-hit == 'true'` skipped `Free disk space`, `Check out WebKit` and
  `Build`, then `Upload packages` published `webkit-arm64` (79,500,888 bytes) from the
  restored cache. **The provenance of that cache is unverified.** Settle it with:

  ```console
  $ gh api repos/Morii-OS/mori-packaging/actions/caches --jq '.caches[] | "\(.key) \(.size_in_bytes) \(.created_at)"'
  $ gh run view 51788614703 --repo Morii-OS/mori-packaging -j <webkit-arm64 job id> --log | grep -E "Cache the packages|cache-hit|Build"
  ```

  Until then, Phase 3's line that both architectures built an ISO and both WebKit jobs passed
  must be read as: amd64 WebKit verified by a real compile, arm64 WebKit verified by nothing.

  One caution learned while watching this run: a poller of
  `/actions/runs/<id>/jobs` recorded `WebKit amd64=failure` at 15:30 while `/actions/jobs/<id>`
  for the same job says `success` with every step passing. Trust the per-job step data, and
  read the run object twice before writing a conclusion down.

**(6) Requires the physical laptop**

- Any install test against the live dpkg database (`scripts/check-deb-contents.sh`).
- Re-running `zig build test-lib-vt` for `cutefish-ghostty-vt` on an idle machine, and
  recording its exit code. The packaged build produced `.deb`s while its test step printed
  two `failed command:` shard lines, so no document may say upstream's tests passed.
- Anything needing `mmdebstrap`: **absent on this host** (`command -v mmdebstrap` → nothing),
  and installing it is a `sudo apt-get install` of 6 packages, 0 removals in simulation, which
  is the owner's call.
- `rustc`/`cargo` are absent; `mori-computer-use` cannot build here without them.
- `libmpv-dev` still cannot be installed here: `apt-get -s` removes `libjack-jackd2-0` and
  substitutes `libjack0`, which would damage the running desktop's audio stack.
- Boot splash, login screen and session behaviour can only be *seen* here, and only ever in a
  chroot or a VM, never by replacing the installed Cutefish session.

**(7) Requires the owner's approval**

- Merging any of the nine PRs; recommended order is `PHASE3-ACTION-LOG.md` §9.1
  (`mori-files` + `mori-settings` → `mori-core` → `mori-packaging` #1 → `mori-compositor` →
  `mori-installer`).
- Revoking both chat-exposed GitHub tokens (the classic token now in the keyring has `repo`,
  `workflow`, `delete_repo`, `admin:org`, `admin:repo_hook`, `write:packages`) and issuing a
  fine-grained one limited to `Morii-OS` + Contents: Read and write.
- Changing the sudo password, which another session passed as a `sudo -S` argument on this
  machine (`PHASE3-ACTION-LOG.md` §13.1).
- `sudo apt-get install -y mmdebstrap`.
- Naming Mori's download host, signing key and keyring path — everything in §5 items 10–13
  depends on that decision.
- Whether to add R2 secrets. **Not before `mori-packaging` #2 merges**: an unattended nightly
  would then run `aws s3 sync --delete` against a distribution that is not Mori's.
- Enabling GitHub Discussions, and creating the `Morii-OS/.github` repository (it makes the
  organisation profile page change publicly).

**(8) Can be completed autonomously by Cloud**

Everything in §5 except the items marked (6) and (7): all repository metadata and README
work, the organisation repository and community files, the 21 component workflow files, the
packaging identity changes that live in text (control descriptions, Homepage fields, ISO and
artifact naming, nightly labels), attribution centralisation, licence inventory of files that
are already public in the repos, the branding asset spec, the website plan, retry logic in
`fetch-skia.sh`/`fetch-pdfium.sh`, and re-dispatching CI to prove each fix.

## 5. What to do and fix — the concrete list

Ordered by dependency. Line references are the state at the SHAs in §2.

1. **Create `Morii-OS/.github`.** Profile README, `CONTRIBUTING.md`, `SECURITY.md`,
   `ISSUE_TEMPLATE/*`, `PULL_REQUEST_TEMPLATE.md`, `CODE_OF_CONDUCT.md`, and the org avatar
   from the approved four-petal Mori Bloom symbol. Org-level defaults so the 27 repositories
   do not each need a copy. Owner approval for the repo creation itself.
2. **Solve the metapackage gap that just failed CI.** Either (a) create `mori-plymouth-theme`
   — a real Mori boot splash, which is also §9 branding work and Phase 4's "system identity" —
   with a `versions` entry and `debian/plymouth-theme/` packaging, or (b) split
   `cutefish-plymouth-theme` out of the metapackage's `Depends` into `Recommends` and record
   that as a deliberate decision. Whichever is chosen, re-dispatch `build.yml` on the branch
   and get both `Debian 13` jobs green, then `Repository`, then `Install`.
3. **Replace the 21 component `build.yml` files.** Each is a 15-line stub delegating to
   `cutefishos/.github/.github/workflows/build.yml@main`, triggered on `push` to `main`, on
   every `pull_request`, and on dispatch. Mori CI therefore runs *upstream's* workflow code
   against Mori's repositories, and Mori's branding PRs are being judged by upstream's
   recipe. Replace with a Mori-owned reusable workflow (in `Morii-OS/.github`) or with local
   jobs that call `mori-packaging`. Also explain the three repos that have never produced a
   run at all — `mori-compositor`, `mori-toolkit`, `mori-settings`, `runs=0` — while 18
   identical ones ran on 2026-12-24 18:20 UTC.
4. **Fix `mori-os/.github/workflows/docs-deploy.yml`.** Line 18 is
   `if: github.repository == 'cutefishos/cutefish'`, so the job is inert, but it exists to
   dispatch a deploy to the *upstream* website using `WEBSITE_DISPATCH_TOKEN` and
   `WEBSITE_REPO` secrets (lines 23–24). Delete it or rewrite it for Mori's own site.
5. **Resolve `mori-installer` #1's `UNSTABLE` state** and compile the installer somewhere —
   it is the only Phase 1 change that has never been built.
6. **`mori-os` documentation onto `main`-ready branches.** `PROJECT_VISION.md`,
   `ARCHITECTURE.md`, `REPOSITORY_MAP.md`, `UPSTREAM_ATTRIBUTION.md`, `DEVELOPMENT_SETUP.md`,
   `MIGRATION_STATUS.md`, `ROADMAP.md` exist only on `mori/foundation`; `LOCAL_DEVELOPMENT.md`
   and the action logs only on `mori/dev-environment`.
7. **Centralise attribution, then de-emphasise Cutefish.** One upstream acknowledgement
   document (`mori-os/UPSTREAM_ATTRIBUTION.md`) holds the origin story, the licence table and
   the contributor credit. Ordinary documentation describes Mori and mentions upstream only
   where technically relevant. Keep: `LICENSE`/`copyright` files (25 repos have one),
   `org.cutefish.*` D-Bus names (181 `.cpp` files, more in headers and QML), `cutefish_*`
   Wayland protocols, CMake targets,
   binary names, Debian package names.
8. **Rewrite the 26 repository READMEs.** Current H1s on `main`: `# Cutefish Compositor`,
   `# Cutefish Framework`, `# Cutefish Toolkit`, `# Cutefish Icon Theme`,
   `# Cutefish Installer`, `# CutefishOS Terminal`, `# CutefishOS Wallpaper`,
   `# Cutefish WebKit`, `# cutefish-dm`, `# xdg-desktop-portal-cutefish`, `# packaging`,
   `# mori-documentation`, `# mori-screenshot`. Each replacement states what the component
   does inside Mori OS, its real dependencies, how to build it here, and no invented
   functionality. `mori-screenshot` and `mori-documentation` are README-only placeholders and
   must stay described that way.
9. **Fix repository metadata.** 27 descriptions and 27 topic sets: most descriptions read
   "The Mori OS X. Based on Cutefish OS X." — Mori first, but §2 of the brief forbids making
   upstream the subject of every introduction, so move the provenance to the attribution
   document and use the space for purpose. Homepages: 26 point at
   `https://github.com/orgs/Morii-OS/projects`, `mori-compositor` alone at
   `https://morii-os.github.io`; make them consistent and real. Add Actions badges only for
   workflows Mori owns.
10. **Package and release identity.** 25 `Homepage: https://github.com/cutefishos/*` fields in
    `mori-packaging/debian/*/debian/control` and 26 `Description: CutefishOS …` lines. Rewrite
    descriptions as Mori product text; for `Homepage`, decide between Mori's repository and
    keeping upstream's as a source pointer in a separate field — do not silently drop the
    origin, `debian/copyright` is where that belongs.
11. **ISO naming and labels.** `.github/workflows/iso.yml:73-74` builds the name as
    `cutefish-$version-nightly-$STAMP-$arch` from the `cutefish-desktop` version, which is why
    run 51799836088 produced `cutefish-1.0-nightly-20261225-1429-{amd64,arm64}`. Define
    `mori-os-<version>-<date>-<arch>` (or the release-name scheme from §14), and change
    `iso/build.sh`'s default `NAME="${1:-cutefish-debian-13-$ARCH}"` and its
    `--bootappend-live "... username=cutefish hostname=cutefish"` to Mori values. The live
    user and hostname are what an installer shows; they are user-visible identity.
12. **Kill the ISO's silent upstream dependency.** `iso/config/archives/cutefish.list` is
    `deb https://download.cutefish.org/debian trixie-nightly main`, signed by
    `iso/config/archives/cutefish.key`. That is why the green ISO job is *plumbing* proof
    only: the image it produced contains upstream's Cutefish packages, not Mori's, and the
    Phase 3 log's statement that two architectures built an installable image needs that
    qualification added. Make the fallback explicit: rename to a Mori archive file, refuse to
    build unless an override flag names the upstream archive, and label any job that uses it in
    the step summary so nobody reads it as a Mori image.
13. **Artifact and index names.** `build.yml:483`, `:512`, `:551` upload an artifact called
    `cutefish-debian-13`; `:519` writes `signed-by=/repo/cutefish.asc`; `:579` copies
    `repo/cutefish.asc` to `s3://$BUCKET/debian/cutefish.asc`. Rename to Mori equivalents
    *consistently*: `debian/ci/install-check.sh` reads the `Packages` index by that key path,
    `publish.sh` signs and uploads it, and `mori-packaging/debian/cutefish-desktop/debian/`
    ships `cutefish-reef.sources` (`URIs: https://download.cutefish.org/reef`, `Signed-By:
    /usr/share/keyrings/cutefish-reef.asc`) plus an `os-release` with
    `HOME_URL="https://cutefish.org/"`. Those two are **conffiles**, so on a machine that
    already has them a Mori rebuild silently keeps Cutefish's repository. Any rename must cover
    the whole chain or none of it.
14. **Nightly presentation.** `main`'s `build.yml` keeps `BUCKET: cutefish-deb` and
    `PUBLISHED: https://download.cutefish.org/debian` (lines 29–30). Until the branch merges,
    prepare the minimal main-branch change that stops the nightly pretending to be Mori's —
    as a separate PR, since this agent does not merge.
15. **Fetch reliability.** `mori-toolkit/scripts/fetch-skia.sh` and
    `mori-framework/scripts/fetch-pdfium.sh` are single-shot `git clone`s against hosts that
    reset connections; Phase 3 hit `Recv failure: Connection reset by peer` then
    `GnuTLS recv error (-110)` and had to re-run by hand. Add bounded retries with backoff and
    a second source (mirror or pinned archive with a checked checksum). The CI steps
    `Fetch Skia` and `Fetch PDFium` did pass in run 51797410437 on both arches, so this is
    robustness, not a live failure.
16. **Framework tests.** `cutefish-framework`'s `debian/rules` sets `-DBUILD_TESTING=OFF` and
    empties `dh_auto_test`, because its client tests take well-known D-Bus names and
    `clients/audio/tests` starts its own PipeWire and WirePlumber. Run them in a container with
    a private `XDG_RUNTIME_DIR` and record the exit code, or leave the packaging note and make
    the CI say "compiled, not tested".
17. **`plymouth-theme` source plan.** `debian/plymouth-theme/MISSING.md` is correct about the
    gap but proposes nothing. Write the design and packaging plan for a Mori theme (it is also
    §9's boot splash and §5 item 2's blocker).
18. **Website and public documentation structure.** `mori-packaging/web/` is upstream's
    download front page; `pages.yml` runs on `web/**`. Plan Mori's structure in a Mori
    repository, do not publish it, and do not let `web/` describe
    `download.cutefish.org`.
19. **Licence and asset audit.** `mori-wallpapers` (20,930 KB) and `mori-icon-theme`
    (17,213 KB) carry third-party artwork whose redistribution terms are not recorded anywhere
    in Mori. Inventory each asset, its licence, its source URL, and mark unresolved items.
    Public accessibility is not a redistribution grant.
20. **Correct the documentation that overstates results.** Besides the ISO qualification in
    item 12 and the WebKit arm64 cache question in §4(5), `PHASE3-ACTION-LOG.md` §6.1 says
    `WebKit arm64` is green "by design: its build steps are conditional on the architecture".
    That sentence is wrong — the steps are conditional on the *cache hit*, and the arch
    condition is not what skipped them. Fix it with the cache evidence.
21. **Delete the leftover local branch** `mori/ci-guard-probe` in `mori-packaging` (8 commits,
    never pushed, its remote twin already removed) — laptop-only cleanup, listed so the probe
    commits are not mistaken for pending work.
22. **Know the allowlist `.gitignore` before writing any new document.** `mori-os/.gitignore`
    opens with `/*` and then un-ignores specific paths, so a new top-level file is invisible to
    `git add` and `git status` until it is added to that list — the first attempt to commit the
    two handoff files here failed exactly that way. Same pattern upstream uses elsewhere; check
    `git check-ignore -v <path>` before concluding a file was committed.

## 6. Cloud access and permissions

- The owner will configure Cloud's own credential. Use least privilege: repository contents
  (read/write), pull requests, Actions metadata. `delete_repo`, `admin:org` and
  `admin:repo_hook` are not needed by anything in §5 and must not be granted because a step
  looks easier with them.
- Never put a token in a file, workflow, commit, PR body, log or command argument. Anything
  that transits a chat message is spent and must be revoked. The laptop's current credential
  is exactly that case and is scheduled for revocation; do not assume it works from Cloud.
- Push only to `Morii-OS/*`. There is no `upstream` remote in Cloud unless Cloud clones
  `cutefishos/*` deliberately; if it does, set the same blocking pushurl:
  `git config remote.upstream.pushurl BLOCKED-no-push-to-upstream.invalid`.
- Never force-push a shared branch, never rewrite an upstream-derived commit, never merge a
  PR, never create a release, never upload to a bucket, never publish a package index.
- Creating `Morii-OS/.github` changes the organisation's public profile. Ask once, then it is
  in scope for the rest of the phase.

## 7. Autonomous work policy for Cloud

Inspect before modifying; implement rather than re-audit; work repository by repository with a
branch per concern (`mori/<topic>`); commit with messages that say why; push when a branch is
coherent; open or update PRs; dispatch the workflows that prove the change; keep an action log
in `mori-os` (`PHASE35-ACTION-LOG.md`) recording commands, output, and every place a claim
turned out to be wrong. Do not stop at the first failed build or API call, and do not ask the
owner about ordinary technical choices. When one repository is blocked, move to another.

## 8. Blocker recovery strategy

1. Capture the real error text, then name the root cause; a stack trace is not a diagnosis.
2. Read the script, the workflow and the log around the failure, not just its last line.
3. Classify: own implementation, stale branch, missing dependency, network instability, rate
   limit, wrong assumption, or upstream incompatibility.
4. Retry transient failures with backoff; `gh api` TLS handshake timeouts are routine here —
   three attempts with sleep is normal, and a redirecting log endpoint may need a restart
   rather than a retry.
5. Prefer an alternative download (mirror, pinned archive + checksum) over re-running a broken
   fetch.
6. Use a container or a disposable chroot when host dependencies conflict; never resolve a
   dependency conflict by installing over a working desktop.
7. Fix the script so the class of failure cannot return — Phase 3's quoting bug was closed this
   way: extract the script to a file, call it by path, then make CI fail on the pattern. A
   single-quoted heredoc-style `bash -c '…'` ends at the next apostrophe, *including one inside
   a comment*, so the lines below it silently run on the runner host.
8. Beware a green job that proved nothing: check whether the interesting steps ran or were
   `skipped`, and whether a cache hit replaced a build.
9. Matrix jobs are `fail-fast` by default: read the job that failed, not the one cancelled.
10. `workflow_dispatch` cannot start a file that exists only on a non-default branch unless
    the branch is given with `--ref`, and job logs are unreadable until the job completes.
11. Record unresolved external blockers with exact evidence; never fabricate a passing test.

## 9. Explicit safety boundaries

No OS reinstallation, no changes to the installed Cutefish desktop, no Mori packages over a
running session, no bootloader or initramfs edits, no display-manager behaviour changes, no
removal of existing packages, no ISO built or flashed for distribution, no public package
repository, no official release, no merges without the owner, no repository or history
deletion. `gh pr merge`, `aws s3 sync`, `publish.sh --sign`, and any `--delete` are out of
scope for this phase.

## 10. Completion criteria for Phase 3.5

1. A coherent, independent Mori OS organisation with a profile, community files and consistent
   topics and descriptions.
2. Every repository presented as a Mori project with its own accurate README.
3. One central attribution document; no repetitive Cutefish framing; all legal notices intact.
4. Mori package, ISO, nightly and artifact naming defined and implemented in the branch, with
   the archive-host decision recorded as pending.
5. Every workflow owned by Mori, building Mori sources, with no upstream fallback and no
   publication path.
6. `build.yml` green on both architectures through `Repository` and `Install`, or a written
   root cause explaining each remaining failure.
7. Outstanding Phase 3 items resolved or explicitly documented.
8. Repo-by-repo identity audit, licence findings, branding asset specification, website plan.
9. Clean commits, updated PRs, and a complete `PHASE35-ACTION-LOG.md`.

## 11. Phase 4 blueprint

Phase 4 should be integration and the running system, not GitHub hygiene.

- **Prerequisite chain:** `mori-files` #1 and `mori-settings` #1 → `mori-core` #1 →
  `mori-packaging` #1 → `mori-compositor` #1 → `mori-installer` #1; then `mori-packaging` #2;
  then `mori-os` #1 and #2. Every merge is the owner's.
- **Boot splash:** `mori-plymouth-theme` as a real repository with packaging and a `versions`
  entry, which unblocks the metapackage (§5 item 2) and Phase 4's first boot test.
- **Mori archive:** owner picks download host + key; then `PUBLISHED`, `BUCKET`,
  `cutefish-reef.sources`, `cutefish.asc`, `HOME_URL`, and `iso/config/archives/` all move
  together (§5 item 13). Verify with `Repository` + `Install` in CI, then an ISO from Mori
  packages only.
- **Isolated builds:** `mmdebstrap` on the laptop (owner), or a container in Cloud, for
  `mori-video-player` (`libmpv-dev`), `mori-computer-use` (Rust), `mori-terminal`
  (`cutefish-ghostty-vt-dev`), and the framework test suite.
- **Installer:** compile and run it in a VM, never on the laptop; it is the one Phase 1 change
  with no build evidence.
- **Translations:** refresh `po/` after the branding strings settle; ~20 `.po` files per
  affected application.
- **Web engine:** `mori-webkit` needs both architectures built in CI, not cache-restored.
- **Desktop validation on hardware:** session start, dock, notifications, portal, inhibitor
  names, `systemd-inhibit --list`, `wmctrl -m`, About page — laptop-only, last.

## 12. Tasks that genuinely need the laptop

Live-dpkg package inspection; `zig build test-lib-vt` on idle hardware; `mmdebstrap`
installation and any first chroot bootstrap; the `libmpv-dev`/`libjack-jackd2-0` simulation;
Rust toolchain install; visual boot, login and session checks; installer runs; audio-session
side effects of the framework tests; and any `apt` transaction that the owner has not
approved. Everything else in this document is Cloud-addressable.
