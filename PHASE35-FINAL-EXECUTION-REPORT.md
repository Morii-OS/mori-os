# Phase 3.5 final execution report

This is the record of the Phase 3.5 recovery pass: the pass whose purpose was not to
describe the Cutefish branding that was still public, but to remove it from the default
branches and then prove, from GitHub's own pages, that it is gone.

Everything below is stated against a source. Where a claim could not be checked it is
marked as not checked. Nothing here is marked complete on the strength of a local file, an
unmerged branch or a cached response.

| | |
|---|---|
| Organisation | [Morii-OS](https://github.com/orgs/Morii-OS) (id 373249561) |
| Repositories | 29 |
| Default branch, all 29 | `main` |
| Pull requests in the organisation | measured at `pr-state-final-5.tsv`: 136 total — 77 merged, 59 open, **0 closed without merging**. This report's own pull requests are among the merged ones |
| Repositories with at least one merged pull request | 29 of 29 |
| Deletions performed | none — no repository, branch, tag, pull request, artifact, release or package was deleted, archived or closed |

---

## 1. Workspace recovery, and what was preserved

The previous pass could not be trusted as a base, so the workspace was rebuilt from the
live repositories rather than from any snapshot.

* 29 credential-free full clones into a sandbox directory separate from the user's machine.
  Remotes are `https://github.com/Morii-OS/<repo>.git`; no token appears in any remote URL,
  and the one token that had been found embedded in four `.git/config` files was purged.
* Every repository was fetched, not re-created. Full history, all branches, all tags and all
  open pull requests survived the pass. Branch and tag counts per repository are recorded in
  `workspace-inventory.tsv` alongside the exact commit each default branch pointed at when it
  was read.
* Default branches were read from the API rather than assumed: all 29 are `main`, confirmed
  twice — once from `GET /repos/Morii-OS/<repo>` and once from what an anonymous visitor's
  browser receives (`live-metadata-2.json`, key `branch`).
* The evidence directory left by the earlier pass was inspected and preserved, not overwritten.

Evidence: `workspace-inventory.tsv` (29 rows), `repos.txt`, `live-metadata-2.json`.

## 2. Priority 1 — the compositor's README and public identity

`mori-compositor` was the repository a visitor saw first and the one still presenting
itself as Cutefish. It was fixed first.

**Before.** The default branch opened with the upstream project's name and its introductory
description, and embedded the upstream desktop capture as though it were Mori's.

**After** — `main` @ `03c2660`, via pull request [#5](https://github.com/Morii-OS/mori-compositor/pull/5)
(`mori/public-identity`, README rewrite) and
[#6](https://github.com/Morii-OS/mori-compositor/pull/6) (`mori/identity-status`, status
statement). Both were docs-only branches cut from the then-current `main`; neither carries
application code.

The README now opens:

> Mori Compositor is the Wayland compositor and window-management foundation of the Mori OS
> desktop environment. It provides the core display and window-management functionality that
> enables the Mori desktop experience: a single process owns the DRM session, the Wayland
> server, the window manager and the shell…

and covers, in order: what runs in the process (mapped directory by directory to the real
source tree), the Wayland interfaces offered, development status, screenshot status,
dependencies, build, development and testing, documentation links, naming and provenance,
reference code, and licence.

The About description is now **"Mori OS Wayland compositor and window-management
foundation."** — read back from the live page, not from a request body.

## 3. Priority 2 — proof that the fix is public, not merely committed

The acceptance test was run against `https://github.com/Morii-OS/mori-compositor` as an
anonymous visitor, with a cache-busting query parameter, and repeated after the final merge.

| Required | Result |
|---|---|
| Must not show "Cutefish Compositor" | **absent** — `says_cutefish_compositor: false` in `live-pages-2.json`; the same check returns false for all 29 repositories |
| Must not show the old Cutefish introductory description | **absent** — first rendered heading is `Mori Compositor`; About is `Mori OS Wayland compositor and window-management foundation.` |
| Must not present the old Cutefish desktop screenshot as the Mori desktop | **absent** — `readme_images: 0` on the compositor page; `screenshots/desktop.jpg` is not embedded and `screenshots/README.md` explains why |
| Must show "Mori Compositor" | **present** |
| Must explain its role in Mori OS | **present** |
| Cutefish strings still visible on the page | 14 hits, all of them wire protocol identifiers (`cutefish_shell`, `cutefish_status_item`, `cutefish_computer_control`, …), the upstream repository link, and the `CutefishToolkit` dependency name — kept deliberately, see item 4 |

Screenshots taken of the actual page: `40-mori-compositor-repo-page-postmerge.png` (full
repository page: About, topics, website, default branch, file list) and
`48-mori-compositor-readme-body.png` (the rendered README body end to end).

A last pass, run after every merge in this report had landed, recorded the same page one more
time as a single machine-readable verdict (`compositor-acceptance-final.json`):

```
page_title                  "GitHub - Morii-OS/mori-compositor: Mori OS Wayland compositor
                             and window-management foundation. · GitHub"
first_h1                    "Mori Compositor"
Cutefish Compositor present false
old description present     false
desktop.jpg embedded        false
readme img tags             0
intro sentence present      true
```

## 4. Every capability claim was checked against the source

A README that describes a compositor is easy to write and easy to get wrong, so each claim in
the compositor's README was matched to a file or a symbol. Full record:
`compositor-claim-verification.md`.

* `protocols/` contains **13** Wayland XML interface definitions — the README says 13.
* Every interface named in the README has a generated implementation under
  `src/wayland/protocols/`: `xdg_activation`, `xdg_toplevel_drag`, `linux_drm_syncobj`,
  `wp_fractional_scale`, `image_capture`, `cutefish_shell`, `status_item`, `main_menu`,
  `application_menu`, `gtk_shell`, `foreign_toplevel_list`, `surface_blur`,
  `ext_background_effect`, `data_control`, `primary_selection`, `window_hints`,
  `window_placement`, `cutefish_computer_control`.
* The authentication claim is backed by `src/auth/pam_backend.cpp` and `src/auth/greetd_backend.cpp`.
* The dependency list is the actual `find_package` set: `CutefishToolkit`,
  `CutefishClients COMPONENTS accounts`, `WaylandServer >= 1.23`, `WaylandProtocols >= 1.39`,
  EGL, GBM, drm, libinput, libseat, udev, xcb, harfbuzz.

The same discipline was applied to path claims in all 29 READMEs
(`readme-path-claims.py` → `readme-path-claims.json`, 113 claims). Two were genuine defects
and both were fixed; the rest were verified as legitimate (a vendored licence that is fetched
at build time, a file that exists under a different upstream name, a table cell describing
upstream, and similar).

## 5. Screenshots: nothing was invented

No Mori OS desktop capture exists, because no Mori desktop session has been assembled. None
was fabricated and none was generated as a mock-up.

* The compositor's inherited `screenshots/desktop.jpg` is **not embedded**; the README states
  plainly that it is upstream's desktop, kept as an engineering reference, and points to
  `screenshots/README.md` for what Mori still needs to capture.
* Five repositories (settings, text-editor, calendar, calculator, clock) embed one inherited
  application-window capture each. Each carries the caption "Inherited reference capture, not
  a Mori OS screenshot", so a reader cannot mistake it for shipped product imagery.
  These five are the only embedded README images across all 29 pages (`live-pages-2.json`,
  `readme_images`).

## 6. Priorities 4–6 — the other 28 repositories

Every remaining repository had its default-branch README corrected through a merged,
docs-only pull request. All 29 live pages now render a `# Mori …` heading; the exact heading
per repository is in `live-pages-2.json` and in the table below.

Two corrections were substantive rather than cosmetic:

* **`mori-packaging`** was the one README whose prose described behaviour that exists only on
  unmerged branches as though it were current. `main` was verified directly:
  `debian/cutefish-desktop/debian/os-release` still writes `ID=cutefish`,
  `PRETTY_NAME="Cutefish @VERSION@"`, `HOME_URL=https://cutefish.org/`;
  `debian/cutefish-desktop/debian/cutefish-reef.sources` still installs a repository at
  `https://download.cutefish.org/reef`; `iso/config/archives/cutefish.list` names upstream;
  `web/publish.sh` publishes under `https://download.cutefish.org/iso/nightly`;
  `.github/workflows/iso.yml` sets `BUCKET: cutefish-deb`; `build.yml` defaults
  `PUBLISHED` to `https://download.cutefish.org/debian`; `iso/build.sh` names the image
  `cutefish-debian-13-$ARCH`. A token scan (`readme-claim-tokens.py`) found no
  `MORI_APT_LINE`, `MORI_APT_KEY`, `MORI_DOWNLOAD_BASE`, `MORI_FINGERPRINT` or
  `MORI_KEY_URL` anywhere outside the README. Pull request
  [#10](https://github.com/Morii-OS/mori-packaging/pull/10) replaced the aspirational text
  with what `main` actually does and named the open pull requests (#1, #3, #5) that would
  change it. **Nothing was renamed or repointed**, because that is a Phase 4 owner decision,
  not a documentation fix.
* **`mori-webkit`** claimed that `mori-packaging` contained `debian/ci/build-webkit.sh`. That
  file is not in `mori-packaging`'s `main`. The real mechanism — the `webkit` job of
  `.github/workflows/build.yml`, running `packaging/debian/build.sh --install --snapshot
  --build "$BUILD" cutefish-webkit` on amd64 and arm64, cached by source commit — is what the
  README now says (pull request
  [#3](https://github.com/Morii-OS/mori-webkit/pull/3)).

CI ownership was verified rather than asserted: **21 repositories** reference
`Morii-OS/.github/.github/workflows/build-component.yml@main` on their default branch and
**zero** reference `cutefishos/` (`main-ci-ownership.txt`, `main-ci-runs-2.tsv`).
`mori-os`, `mori-packaging` and `mori-boot-theme` carry their own workflows; `.github` holds
the reusable recipe itself.

## 7. GitHub metadata and the organisation profile

Metadata was read back from the live pages, not from the request that set it
(`metadata-before.tsv` → `live-metadata-2.json`).

* **About description**: Mori-first for all 29; no repository description names Cutefish
  before Mori (`cutefish_in_og` false where Mori leads). The compositor's is the sentence
  requested in the brief.
* **Website**: points at `github.com/Morii-OS/mori-os`. No official website was invented;
  Mori has no domain and none was claimed.
* **Topics**: present on all 29, including `mori-os`; the compositor carries
  `cmake, cpp, desktop-environment, mori-os, wayland, wayland-compositor, window-manager`.
* **Default branch**: `main` on all 29.
* **Social preview**: the compositor's OpenGraph image is regenerated by GitHub from the
  repository, and the `og:description` now reads
  `Mori OS Wayland compositor and window-management foundation. - Morii-OS/mori-compositor`.
* **Organisation profile**: set to *"An independent desktop operating system project built on
  Debian. Every component is Mori OS; bloom into your world."* Verified on the live org page:
  that sentence appears twice (org description and profile README), "built on Cutefish"
  appears **zero** times, and the profile README states outright that "there is nothing to
  install" — no finished architecture, ISO, APT repository, signing key or website is claimed.
  `public_repos: 29`. Screenshots `50-organization-profile-page-final.png`,
  `51-organization-repositories-page-final.png`, `52-organization-profile-readme-final.png`.

## 8. Pull-request reconciliation — nothing merged blindly

Measured at `pr-state-final-5.tsv`, the organisation holds 136 pull requests: **77 merged,
59 open, 0 closed without merging**. Five of the merged ones are this report and its revisions;
the open figure and the zero are unchanged by them.
Of the 93 that were open when this pass began, 36 were merged and 57 remain open.

Merges were made by category, and only where the change was documentation-only or an identity
correction:

| Branch family | Merged | What it carried |
|---|---|---|
| `mori/public-identity` | 24 | README rewritten to Mori on a docs-only branch cut from current `main` |
| `mori/ci-owns-build` | 21 | Workflow repointed from the upstream org's recipe to Mori's |
| `mori/identity-status` | 4 | Development-status statement added where the identity check reads it |
| `mori/readme-identity` | 3 | Title and introduction correction |
| `mori/readme-status` | 2 | Status section for repositories with no build job |
| `mori/markdown-lint` | 2 | Structural markdown fixes (settings, terminal) |
| `mori/attribution-links` | 2 | Dead upstream links repaired (installer, portal) |
| `mori/identity-independence` | 2 | mori-os hub documents |
| `mori/readme-accuracy` | 1 | The packaging correction described above |
| `mori/phase35-final-report`, `-evidence`, `-tally`, `-pin`, `-publish-evidence` | 5 | This report and its four revisions |
| others (1 each) | 11 | `.github` profile and status, mori-os hub docs, boot-theme status |

**What was deliberately not merged.** The 59 open pull requests are not an oversight. They
were reviewed and left open because merging them would change product behaviour, packaging or
system layout, which is outside this pass:

* 22 × `mori/readme-identity` and 22 × `mori/identity-independence` — superseded for the
  public page by the `mori/public-identity` branches that landed the same README text without
  dragging application-code commits along with it. The original branches are preserved.
* 3 × `mori/branding`, plus `mori/system-identity`, `mori/packaging-identity`,
  `mori/iso-identity`, `mori/boot-splash`, `mori/os-release-compat`, `mori/session-branding`,
  `mori/build-name-resolution`, `mori/test-status` — these change `os-release`, D-Bus and
  session names, image names, APT sources and boot artwork. They are Phase 4 work.
* 2 × `mori/fetch-hardening` — build-script changes.
* 2 × `mori/public-identity` on `mori-installer` #6 and `mori-xdg-desktop-portal` #5: these
  two were opened from a stale fetch and would have reverted merged work. **Both were commented
  "Do not merge this"** (installer comment 8088546128, portal comment 8088548427) and left
  open rather than closed, so the owner can see exactly what happened. Nothing was deleted.

No pull request was closed, no branch deleted, and no merge was performed with an override of
any kind. (Branch protection is absent on all 29 default branches — item 13 — so there was no
rule to override; merges were still gated by hand on the diff and on the run's own checks.)

## 9. Automated identity validation, JSON and Markdown

`scripts/check-identity.py` in this repository is the scanner. It classifies each finding as
`ok`, `note`, `warn` or `error`, and legitimate technical and legal references are kept in a
separate class from defects: a `cutefish_*` Wayland interface, a `cutefish-*` package name, an
`org.cutefish.*` D-Bus service, an upstream URL in an attribution line, or a licence notice is
a **note**, never an error. No rule was weakened and no finding was downgraded to make a
number look better.

Final run, executed against the default branches **as GitHub is serving them right now**
(`--fetch --github`), not against any working tree:

```
identity validation over 29 repositories
classified: ok 336
0 error(s) across 0 repository(ies)
markdown: INDEX.md + 29 repository reports
```

**336 ok, 0 warn, 0 error, 0 missing repositories.** Output:
`identity-scan-final-2.json` (machine-readable) and `identity-reports-final/` — one Markdown
report per repository plus `INDEX.md`.

The same tool run over the **complete default-branch trees** rather than the fetched READMEs
(`--root` a directory of 29 clones, each at the commit in `final-main-state-3.tsv`) gives
**228 ok, 5 note, 0 warn, 0 error** — `identity-scan-fulltree.json`,
`identity-reports-fulltree/`. That is the run which exercises the `note` class, because only a
full tree contains the files the class is about, and the five notes are exactly what the class
exists for:

| Repository | File | Kept identifier |
|---|---|---|
| mori-core | `session/cutefish-wayland.desktop:2` | `Name=Cutefish (Wayland)` |
| mori-core | `session/cutefish-wayland.desktop:3` | `Comment=Cutefish desktop session` |
| mori-installer | `data/cutefish-installer-autostart.desktop:3` | `Name=Install Cutefish` |
| mori-installer | `data/cutefish-installer.desktop:3` | `Name=Install Cutefish` |
| mori-installer | `data/cutefish-installer.desktop:4` | `Comment=Install Cutefish on this computer` |

These are session and autostart entries that existing files and running sessions refer to. They
are recorded as inherited content that is correct to keep, not as defects, and they are not
counted in the clean README result above. Renaming them changes what a desktop entry resolves
to, so it is Phase 4 work with the package rename, not a documentation fix.

Progression across the pass, for honesty about what changed: the first live scan reported
104 errors; every one was a false positive caused by resolving links against READMEs on disk
rather than against the fetched tree. The resolver was fixed to confirm each link through the
contents API before reporting it, which produced 326 ok / 6 warn / 0 error. Those six warnings
(a missing development-status statement on the compositor, `mori-computer-use` and
`mori-webkit`, and on `.github`) were then remediated and merged as pull requests
`mori-compositor#6`, `mori-computer-use#3`, `mori-webkit#3`, `.github#3` — see
`identity-warn-remediation.md` — giving the clean final result above.

## 10. Static validation

| Check | Tool | Result |
|---|---|---|
| Markdown lint | markdownlint 0.50.0, default rules, live READMEs | 336 findings: 295 MD013 (line length), 26 MD060 (table pipe style), 10 MD014 (`$` in code fences), 5 MD033 (`<img>`). **0 structural findings** — the MD031/MD040/MD022 defects that were present are fixed and merged (`mori-settings#6`, `mori-terminal#5`). The remaining four rule families are accepted style, not defects: MD014 is deliberate shell-prompt documentation, and the five MD033 hits are the captioned inherited captures. `markdownlint-live-2.txt` |
| Link validation | `readme-link-check.py`, live READMEs | 70 relative links, 235 distinct external links, **0 dead**. Four tool reports were resolved as false positives and documented in `link-check-resolution-2.md`: two domains refuse this sandbox's client (406/401) and were confirmed live by search index; two `.github` relative links point at directories, which `ls-tree -r` does not list — both directories exist on `main`. |
| YAML validation | PyYAML `safe_load_all`, every `.yml`/`.yaml` on every default branch | **39 files across 29 repositories, 0 parse failures** (`yaml-validation-2.json`) |
| Repository documentation | `scripts/check-docs.sh` on this repository's `main` | `ok: 21 documents, links and anchors resolve (5 structural note(s))`, exit 0 |
| Asset reference validation | `live-pages-2.json` `readme_img_srcs`, plus the compositor's `screenshots/README.md` | Every image referenced by a live README resolves; the compositor references none |
| Tests | existing CI suites, unmodified | see item 11 — no test was disabled, skipped or marked as passing because of a cache hit |

## 11. CI and test results

Counts were read from the Actions logs of the **latest completed run on each default branch**,
with the run's commit cross-checked against the current `main` (`main-test-counts-2.tsv`,
raw logs under `logs/main2/`).

**19 repositories run ctest: 2,425 tests, 2,424 passed, 1 failed.**

| Repository | Tests | Repository | Tests |
|---|---|---|---|
| mori-toolkit | 765 | mori-video-player | 58 |
| mori-disk-utility | 301 | mori-system-monitor | 49 |
| mori-framework | 198 | mori-installer | 43 |
| mori-settings | 178 | mori-calculator | 43 |
| mori-compositor | 183 | mori-files | 33 |
| mori-clock | 218 (1 failed) | mori-core | 7 |
| mori-calendar | 92 | mori-qt-plugins | 3 |
| mori-terminal | 108 | mori-display-manager | 2 |
| mori-preview | 66 | mori-xdg-desktop-portal | 1 |
| mori-text-editor | 77 | | |

Repositories with no ctest suite: `mori-os` (Documentation), `mori-icon-theme`,
`mori-wallpapers`, `mori-packaging`, `mori-boot-theme`. Repositories with no workflow of their
own: `mori-screenshot`, `mori-documentation`, `mori-computer-use`, `mori-webkit`, `.github` —
confirmed by listing `.github/workflows` on each default branch, not inferred.

Check runs attached to the current `main` commits: 41 check-run records across 24 repositories
(`merge-commit-checks-2.tsv`). Twenty are `build / trixie` successes, one is a
`build / trixie` failure (`mori-clock`, below). `mori-os` reports
`links, anchors, whose document this is` success for both of its recent default-branch commits.
`mori-boot-theme` reports `masters, bitmaps, theme` success and `builds as a Debian package`
skipped, that job being conditional. `mori-packaging` contributes the rest: `Build packages`
run 51924148249 on `16ea489` finished `completed / success` with all nine jobs green —
`Changes`, `Debian 13 amd64`, `Debian 13 arm64`, `WebKit amd64`, `WebKit arm64`, `Repository`,
`Install amd64`, `Install arm64`, `Publish`. Five repositories return no check run because they
have no workflow of their own (`mori-screenshot`, `mori-documentation`,
`mori-computer-use`, `mori-webkit`, `.github`).

### The one failure, analysed rather than excused

`mori-clock` run 51920705056 on `b158f8b` reports
`99% tests passed, 1 tests failed out of 218`; the failing case is
`#30 Languages/FitTest.EveryPageWithContent/pl` at
`src/mori-clock/tests/layout/fit_test.cpp:135`:

> add city: "Wczoraj, -15:30 GODZ." needs 123x14 in 120 of 290.0,25.0 120.0x15.0

This is **not** a regression introduced by this pass. The tree of `161bdf1` (run 51819285934,
all 218 passed) and the tree of `e2dd856` (run 51918231350, 1 failed) are byte-identical —
`db82e5e6440c20f20c39ef69873546e9cb2a0e07`. The same source, the same tests, a different
outcome: the failure is non-deterministic.

Cause: `src/world/zonetime.cpp` builds the city label from `relativeDayText()`
(Today / Tomorrow / Yesterday, translated) and `offsetText()` (`{n}HR/S` or `H:MM`). Which
Polish string is produced depends on the runner's wall-clock time and time zone at the moment
the test runs, and the longer variant overflows the 120-pixel cell by 3 pixels. Neither
`build-component.yml` nor the repository workflow sets `TZ` — a search for `TZ` finds nothing
in either — so the test inherits the runner's clock. The packaged font set is effectively
unchanged between the old upstream recipe and Mori's (Mori's adds `fonts-base`), so the font
change is not the trigger. Full analysis: `mori-clock-failure-analysis.md`.

The fix belongs to the clock's own test suite — the test must pin its clock — and that is
application code, outside this pass. It is reported here as a known, characterised,
pre-existing flake rather than described as passing.

## 12. Priority 8 — every public page verified live

All 29 repository pages were fetched anonymously with cache-busting parameters, three times in
this pass (before the final merges, after them, and once more after this report landed), and
read the way a visitor's browser reads
them: the rendered first heading, the About block, the embedded image count, the OpenGraph
title and description, the default branch shown, and every visible occurrence of "Cutefish"
with its surrounding text.

* `live-pages-2.json` and `live-pages-3.json` — 29 rows each, all `status: ok`, all `readme_h1`
  beginning `Mori`,
  **`says_cutefish_compositor: false` for all 29**, embedded images 1 for exactly the five
  captioned application captures and 0 elsewhere.
* `live-metadata-2.json` — 29 rows, `branch: main` for all 29, Mori-first `og:description`
  for all 29, no `fork_banner`, compositor About exactly as requested.
* Screenshots in `live/`: `01`/`01b` (the compositor, before and re-checked), `02`–`29`
  (all 29 repository pages), `30`–`34` (organisation pages before and after the metadata fix),
  `40`–`47` (the eight repositories whose default branch moved during the final merges),
  `48` (the compositor's rendered README body), `50`–`52` (the final organisation pages).

Nothing in this item is based on a local preview, an unmerged branch, or a cached response.

## 13. Access reality, remaining blockers, and what Phase 4 must decide

**Credentials.** Two personal-access tokens were provided. Both are still live and both
authenticate as the same account, `mockifylab` (id 223012302), despite the owner believing
them revoked — re-checked during this pass. `MoriFG` is **read-only**: a write probe against
the repository API returns HTTP 403, so it cannot push, merge or set metadata. `MoriCL` is
the writable credential and is the one that performed every push, every pull request and every
merge in this pass. No token was written into a file, workflow, commit, pull-request body or
log; pushes were made with output masked; nothing was pushed to any upstream `cutefishos`
repository.

**Branch protection, read directly.** `GET /repos/Morii-OS/<repo>/branches/main/protection`
returns **HTTP 404 "Branch not protected" for all 29 repositories** with the writable token
(`branch-protection.tsv`). So none of these default branches carries a protection rule, a
required status check or a required review. That is a fact about the repositories, not a
limitation of this pass, and it means nothing was bypassed because there was nothing to
bypass. Every merge still went through the standard merge API with the commit SHA pinned.
Where a repository has a workflow, the pull request's own run was waited for and had to be
green before merging — `build / trixie: completed / success` for the compositor, settings and
terminal, `links, anchors, whose document this is: completed / success` for mori-os. Where a
repository has no workflow at all (`mori-computer-use`, `mori-webkit`, `.github`, and the
docs-only change in `mori-packaging`), there was no check to wait for and this is recorded as
`checks=none` in `final-merges.tsv` rather than presented as a passing build.

**The exact remaining blocker.** The read-only token cannot write anything: a `PATCH` against
the repository API returns HTTP 403, and the branch-protection endpoint returns 403 rather
than 404 with it. Every push, pull request, metadata change and merge in this pass therefore
required the writable token. Both tokens belong to `mockifylab`, so this is a permission-scope
matter rather than an account matter, but it means: **if the writable token is revoked before
Phase 4 begins, no further integration is possible at all** and the 59 open pull requests can
only be reviewed, not landed. Nothing in this pass depended on an access level neither token
has; where work could not be integrated it was left on a preserved branch and named in item 8
rather than claimed as landed.

**Whether anything was published — checked, and it was not.** Two separate publish paths exist
and both were read in the Actions logs rather than inferred.

* `Build ISO` run 51866054522 logs `R2 is not configured; skipping.` for both architectures.
* `Build packages` run 51918752115 on `2cac739` and run 51924148249 on `16ea489` both finished
  `completed / success` with every job green — `Changes`, `Debian 13 amd64`, `Debian 13 arm64`,
  `WebKit amd64`, `WebKit arm64`, `Repository`, `Install amd64`, `Install arm64`, `Publish`. In
  both `Publish` job logs (`logs/packaging-publish-run8.log`, `logs/packaging-publish-run9.log`,
  line 169 and 174 of each) `R2_ACCOUNT_ID` is empty and the step prints
  `R2 or the signing key is not configured; skipping.` The job passes because the guard exits
  before any `aws s3 sync`. Both logs print the values the step would have used:
  `BUCKET: cutefish-deb` and `PUBLISHED: https://download.cutefish.org/debian`.
* The repository has no secrets configured and `GET /actions/variables` returns 404.

So the workflow currently builds packages and an ISO without uploading anything. What is **not**
verified is whether it would upload if the secrets were present — the guard's `else` branch runs
`s3 sync … s3://$BUCKET/debian/…` and `packaging/web/publish.sh`, and `$BUCKET` defaults to
upstream's bucket name. That is the risk handed to Phase 4 below: the first person to configure
Cloudflare credentials for Mori would publish Mori's packages into upstream's bucket unless the
default is changed first.

**Phase 4 handover — decisions this pass deliberately did not make.**

1. **The upstream-host dependency is still there and it is a real risk.** `mori-packaging`
   still points the built image at `https://download.cutefish.org/reef`, still installs
   `cutefish-reef.sources`, still writes `ID=cutefish` into `os-release`, and its ISO publish
   job is configured for bucket **`cutefish-deb`** with `PUBLISHED` defaulting to
   `https://download.cutefish.org/debian`. Mori must not publish into, or depend on, upstream's
   infrastructure. Changing this alters what a built image installs and where it is uploaded,
   so it is an owner decision with a migration plan, not a documentation fix.
2. The identity changes that alter runtime behaviour — `os-release`, D-Bus service names,
   session names, package names, boot artwork, image names — remain on their open branches
   (`mori/system-identity`, `mori/os-release-compat`, `mori/session-branding`,
   `mori/boot-splash`, `mori/build-name-resolution`, `mori/test-status`, and the packaging and
   installer set). They are preserved and unmerged.
3. The two erroneous pull requests flagged "Do not merge this" (`mori-installer#6`,
   `mori-xdg-desktop-portal#5`) should be closed by the owner once read; they were left open
   rather than closed here because closing is not this pass's authority to take.
4. `mori-clock`'s layout test needs its clock pinned before the suite can be called
   deterministic.
5. The revoke-or-keep decision on the two live tokens belongs to the owner and is outstanding.
6. **No default branch is protected.** All 29 return 404 from the protection endpoint, so
   anyone with write access can push to `main` directly and no pull request needs a review or
   a green build. Phase 4 should decide whether that is intentional for a small organisation
   or whether `main` should require a review and the component build before merging. This pass
   did not add protection, because enabling it changes how every contributor works and could
   strand the open pull requests.

---

## Results

| Repository | README corrected | Default branch updated | Live page verified |
|---|---|---|---|
| mori-compositor | yes — #5→fa9f798, #6→03c2660 | `main` @ 03c2660 | yes — h1 "Mori Compositor", About "Mori OS Wayland compositor and window-management foundation.", 0 embedded images |
| mori-toolkit | yes — #5→a161cc3 | `main` @ a161cc3 | yes — h1 "Mori Toolkit" |
| mori-framework | yes — #5→180721a | `main` @ 180721a | yes — h1 "Mori Framework" |
| mori-core | yes — #5→71b5b3d | `main` @ 71b5b3d | yes — h1 "Mori Core" |
| mori-display-manager | yes — #4→95f5eeb | `main` @ 95f5eeb | yes — h1 "Mori Display Manager" |
| mori-files | yes — #5→1f765a5 | `main` @ 1f765a5 | yes — h1 "Mori Files" |
| mori-settings | yes — #5→789aa15, #6→bcf23e8 | `main` @ bcf23e8 | yes — h1 "Mori Settings", 1 captioned inherited capture |
| mori-terminal | yes — #4→2539b78, #5→1fc8d39 | `main` @ 1fc8d39 | yes — h1 "Mori Terminal" |
| mori-text-editor | yes — #4→21f9fd0 | `main` @ 21f9fd0 | yes — h1 "Mori Text Editor", 1 captioned inherited capture |
| mori-preview | yes — #4→0c2fd16 | `main` @ 0c2fd16 | yes — h1 "Mori Preview" |
| mori-video-player | yes — #4→2a3c4e3 | `main` @ 2a3c4e3 | yes — h1 "Mori Video Player" |
| mori-calendar | yes — #4→43ccd28 | `main` @ 43ccd28 | yes — h1 "Mori Calendar", 1 captioned inherited capture |
| mori-calculator | yes — #4→0425e4a | `main` @ 0425e4a | yes — h1 "Mori Calculator", 1 captioned inherited capture |
| mori-clock | yes — #4→b158f8b | `main` @ b158f8b | yes — h1 "Mori Clock", 1 captioned inherited capture |
| mori-disk-utility | yes — #4→3569fdc | `main` @ 3569fdc | yes — h1 "Mori Disk Utility" |
| mori-system-monitor | yes — #4→03a2a10 | `main` @ 03a2a10 | yes — h1 "Mori System Monitor" |
| mori-screenshot | yes — #1→c674239, #2→23a2bce | `main` @ 23a2bce | yes — h1 "Mori Screenshot" |
| mori-installer | yes — #5→1ea187c, #7→4fc415d | `main` @ 4fc415d | yes — h1 "Mori Installer" |
| mori-os | yes — #9→373bf9a, #10→d450a66, #11→d7259d4 | `main` @ d7259d4 | yes — h1 "Mori OS" |
| mori-documentation | yes — #1→e7996cc, #2→ed0c61b | `main` @ ed0c61b | yes — h1 "Mori Documentation" |
| mori-xdg-desktop-portal | yes — #4→16afcae, #6→d8cbfd3 | `main` @ d8cbfd3 | yes — h1 "Mori XDG Desktop Portal" |
| mori-qt-plugins | yes — #3→42e088a | `main` @ 42e088a | yes — h1 "Mori Qt Plugins" |
| mori-computer-use | yes — #1→553a929, #3→f04538b | `main` @ f04538b | yes — h1 "Mori Computer Use" |
| mori-webkit | yes — #1→7148176, #3→e300da5 | `main` @ e300da5 | yes — h1 "Mori WebKit" |
| mori-icon-theme | yes — #4→05bd416 | `main` @ 05bd416 | yes — h1 "Mori Icon Theme" |
| mori-wallpapers | yes — #3→16971e3 | `main` @ 16971e3 | yes — h1 "Mori Wallpapers" |
| mori-packaging | yes — #9→2cac739, #10→16ea489 | `main` @ 16ea489 | yes — h1 "Mori packaging" |
| mori-boot-theme | yes — #1→1947f2a | `main` @ 1947f2a | yes — h1 "Mori Boot Theme" |
| .github | yes — #1→ad2a5d8, #2→6d2816b, #3→12aef1d | `main` @ 12aef1d | yes — h1 "Mori OS — organisation defaults", org profile rendered |

The commits shown are the default branches as they stood when each row was verified. Landing this
report advances `mori-os` once more by its own merge; the post-verification heads, with the live
heading and embedded-image count for every repository, are recorded in `final-main-state-3.tsv`,
and the Documentation run for the merged commit is the check that governs it.

---

## Appendix A — where the evidence lives

All paths are relative to the Phase 3.5 evidence directory in the working sandbox
(`mori-phase35-revision/`).

| File | Contents |
|---|---|
| `recovery/workspace-inventory.tsv` | 29 repositories, clone URL, default branch, commit read, branch and tag counts |
| `recovery/final-main-state-2.tsv` | current `main` commit, date, README title, embedded image count per repository |
| `recovery/main-ci-runs-2.tsv` | recent Actions runs per repository with head SHA |
| `recovery/main-test-counts-2.tsv`, `recovery/logs/main2/` | ctest totals per repository and the raw job logs they came from |
| `recovery/merge-commit-checks.tsv`, `recovery/merge-commit-checks-2.tsv` | check runs attached to each current `main` commit, before and after the packaging run finished |
| `recovery/pr-state-final-5.tsv`, `recovery/pr-tally-5.log` | all 136 pull requests, state, merge flag, branch, merge SHA (`pr-state-final-3.tsv` and `-4.tsv` are the same record at earlier points) |
| `recovery/compositor-acceptance-final.json` | the single-verdict acceptance check on the compositor's live page |
| `recovery/identity-scan-final-2.json`, `.log` | final live identity validation, machine-readable |
| `recovery/identity-scan-fulltree.json`, `.log`, `recovery/identity-reports-fulltree/` | the same validator over complete default-branch trees; the five `note` findings |
| `recovery/final-main-state-3.tsv` | post-verification default-branch heads, live heading and embedded-image count |
| `recovery/open-pr-head-refs.tsv` | all 59 open pull requests, each head ref confirmed present on the remote |
| `recovery/packaging-poll-2.log` | the packaging runs as they were still queueing at the time of writing |
| `recovery/logs/packaging-publish-run8.log`, `…run9.log` | the two `Publish` job logs: empty `R2_ACCOUNT_ID`, the skip, and the `BUCKET` / `PUBLISHED` values each would have used |
| `recovery/identity-reports-final/` | `INDEX.md` plus one Markdown report per repository |
| `recovery/live-pages-2.json`, `recovery/live-metadata-2.json` | what anonymous visitors actually receive, per repository |
| `recovery/compositor-claim-verification.md` | every compositor capability claim against its source file |
| `recovery/readme-path-claims.json` | 113 README path claims and their verdicts |
| `recovery/readme-claim-tokens.json` | token scan proving the packaging README's claims were aspirational |
| `recovery/link-check-resolution-2.md`, `recovery/readme-link-check-2.json` | link validation and the resolution of each report |
| `recovery/markdownlint-live-2.txt` | markdownlint output against live READMEs |
| `recovery/yaml-validation-2.json` | 39 YAML files, 0 parse failures |
| `recovery/mori-clock-failure-analysis.md` | the flaky test, its two runs and its identical trees |
| `recovery/identity-warn-remediation.md` | the six warnings and the four pull requests that cleared them |
| `recovery/branch-protection.tsv` | HTTP status and message of the protection endpoint for all 29 repositories |
| `live/*.png` | screenshots of the live pages listed in item 12 |

## Appendix B — how the live checks were performed

Repository pages were fetched with a browser User-Agent, `Cache-Control: no-store`, and a
unique query parameter per request, so a cached document cannot be mistaken for a fresh one.
The response's own `ETag` and fetch timestamp are recorded with each row. The README heading,
About block, embedded images and visible "Cutefish" occurrences were then parsed out of the
returned HTML — not out of a git object, and not out of the pull request that changed it.
