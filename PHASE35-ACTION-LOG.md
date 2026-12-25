# Mori OS — Phase 3.5 Action Log

Recorded by the Cloud agent working the Phase 3.5 brief, 2026-12-25. Every entry is
something this session actually did, with the command or the identifier that shows the
result. Where something was expected but not achieved, it says so. Where a number came
from one source only, it says that too.

Phase 3.5 brief: *finish the identity of the project and take ownership of its build*,
under a final execution addendum that made three things explicit — the missing Plymouth
theme is a packaging blocker to be solved by implementing a theme, not by weakening a
dependency; as much of Phase 4 as possible is to be done now; and the final report must
list what was implemented, what CI actually ran, and what still blocks.

This log is updated as work proceeds, not assembled at the end.

## 1. Rules carried through the whole phase

- **Nothing is merged.** Every change is a pull request left open for the owner.
- **No release, no published package repository, no publishing path enabled.** No ISO was
  built or flashed; nothing labelled a Mori release was created from an upstream-based image.
- **No force-push, no rewritten upstream-derived commit, no push to `upstream`, no deleted
  history or repository.**
- **No distribution secret was added anywhere.** No token was written into a file, workflow,
  commit, pull request body, log or command argument inside a repository. Pushes authenticate
  through a credential helper or an inline URL that is never persisted or committed.
- **Discussions stay disabled** across the organisation; the brief did not authorise enabling them.
- **Nothing is installed onto a host as a Mori package**, and no bootloader, initramfs or
  device-mapper behaviour was changed.
- **A skipped job is not a passing job, and a cache-restored artifact is not a build.** Every
  CI claim below names the run and the jobs that completed.

### The credentials are exposed and must be revoked

Three GitHub tokens were pasted into the conversation to authorise this session. All three
belong to `mockifylab` (Aasif, user id 223012302). The two classic tokens carry full scopes
including `admin:org`, `delete_repo` and `workflow`. Once pasted in plaintext they must be
treated as public.

**Owner action required, before anything else in this phase is merged: revoke all three.**
Nothing in this session's output depends on them remaining valid; the repositories, branches
and pull requests are ordinary Git objects on GitHub.

Found while auditing this, and now cleaned up locally: fourteen clones under
`/root/work/srcs/` had the classic token embedded in their `origin` URL inside
`.git/config`, from a `git clone https://x-access-token:…@github.com/…` in an earlier
session. Those are sandbox files only — never committed, never pushed, and not present in
any repository or workflow — but they are still a token at rest in a filesystem, so every
one has been rewritten to the plain `https://github.com/Morii-OS/<repo>.git` form
(`grep -rl "x-access-token:ghp_" /root/work` now returns nothing). Pushes in this phase
have since used the token only inside a single command's argument, taken from
`/root/.mori-env`, and not stored in a remote. It changes nothing about the revocation
requirement: the token was exposed in chat first, and a token that has appeared in a
plaintext transcript is revoked rather than tidied.

## 2. Starting state, measured rather than recalled

| Measure | Value | How it was read |
|---|---|---|
| Sandbox | Ubuntu 22.04.5 LTS, root, 4 cores, 28 GB free | `lsb_release -a`, `nproc`, `df -h /` |
| Repositories in `Morii-OS` | 27, all public | `GET /orgs/Morii-OS/repos` → `total=27` |
| Open pull requests at start | 9 | `GET /search/issues?q=org:Morii-OS+is:pr+is:open` |
| Repository homepage | `https://github.com/orgs/Morii-OS/projects` on 26 of 27; `mori-compositor` alone on `https://morii-os.github.io` | same listing, `homepage` field |
| Descriptions at start | already Mori-first, every one ending "Based on Cutefish OS X" | same listing, `description` field |
| Work performed before this session | Phases 1–3 on the owner's laptop; the 9 pull requests above | `mori-os` branches `mori/foundation`, `mori/dev-environment` |

Tooling the sandbox did not have and Phase 3.5 installed: `debhelper`, `devscripts`,
`lintian`, `plymouth`, `plymouth-themes`, `rsvg-convert` (`librsvg2-bin`), ImageMagick,
`inkscape`, `file`. Docker and Podman were not installed and are not available; container
steps in CI run on GitHub's runners, not here.

## 3. What the available permissions do and do not allow

Every permission-gated operation was attempted before being reported as blocked. The exact
errors, so the owner can tell a scope problem from a policy problem:

| Operation | Token | Result |
|---|---|---|
| `GET /user/memberships/orgs/Morii-OS` | fine-grained | `403` — fine-grained tokens are not organisation members by design |
| `GET /repos/Morii-OS/<repo>/actions/permissions` | fine-grained | `403 Resource not accessible by personal access token` |
| `POST /orgs/Morii-OS/repos` (create a repository in the organisation) | fine-grained | `403 You need admin access to the organization before adding a repository to it.` |
| `gh pr create` (GraphQL `addPullRequestReview`) | fine-grained | `Resource not accessible by personal access token` |
| Repository creation, pull request creation, Actions permission reads | classic (`admin:org`, `repo`, `workflow`) | succeeds |

Consequences for how this phase was worked: the fine-grained token is used for reads and for
pushes to existing repositories; the classic token is used only where it is provably needed —
creating `Morii-OS/mori-boot-theme` and `Morii-OS/.github`, and opening pull requests.

**Owner action:** the organisation's Actions permissions (`GET /orgs/Morii-OS/actions/permissions`)
could not be read with the fine-grained token, so whatever setting was applied on 2026-12-24 is
not recorded here from a read. See §5.

## 4. The boot splash: the real blocker, and what was built about it

### 4.1 The failure this fixes

Run `51797410437` on `mori-packaging` failed at the install step with:

```
cutefish-desktop : Depends: cutefish-plymouth-theme but it is not installable
E: Unable to correct problems, you have held broken packages.
```

Cause: `debian/plymouth-theme/MISSING.md` declared the project a gap, so no package named
`cutefish-plymouth-theme` was ever produced, while the metapackage hard-depended on it.

The addendum ruled out the cheap fix. Downgrading that `Depends` to `Recommends` makes CI green
and ships a desktop that silently boots in Debian's default theme, on a machine that thinks it
runs Mori. The dependency was kept hard and the missing package was built.

### 4.2 Why the theme is new work rather than a copy

`cutefishos/plymouth-theme` carries no `LICENSE`, no `COPYING` and no SPDX header — only a
sentence in its README claiming GPLv3, for a tree whose content is artwork. Writing a licence
over somebody else's artwork would invent one. The artwork here was therefore drawn for Mori.

### 4.3 What now exists

Repository **`Morii-OS/mori-boot-theme`**, public, commit `b7bf157`, 26 tracked files:

```
artwork/generate-svg.py       bloom geometry; asserts no petal is clipped
artwork/render.py             SVG -> PNG at the sizes Plymouth and GRUB need
artwork/check-plymouth-script.py   validates the script against the pjsm API
artwork/svg/*.svg             4 vector sources
plymouth/mori-bloom/          mori-bloom.plymouth, mori-bloom.script, 7 PNGs
grub/themes/mori/             theme.txt, background, frame, selection, booticon
docs/IDENTITY.md              the palette, the geometry, why each size is what it is
README.md  LICENSE (GPL-3.0-or-later)  .gitignore
```

Bloom geometry: 512 canvas, four ellipse petals `rx 62 ry 128` centred 88 from the origin so
they reach 216, 40 of clearspace, a 26-radius cream core. Palette pinned in `docs/IDENTITY.md`,
anchored to hexes already used in `mori-os/docs/images/architecture/*.svg`.

The Plymouth script was written against a real API rather than remembered one. `script.so` was
extracted from the Debian `plymouth` package (trixie ships **24.004.60-5**) and read with
`strings` to establish the prelude. Three corrections came out of that: `status` must be
assigned before first use; `Math.Pi` exists and the literal `6.283185` should not;
`global.dialog.bullets = {}` and an unused `local.step` were removed. The checker's result:

```
ok: plymouth/mori-bloom/mori-bloom.script — 14 functions, structure and API match Plymouth 24.004.60
```

### 4.4 Packaging

Branch `mori/boot-splash` in `mori-packaging`, commit `507b11f`, stacked on
`mori/build-name-resolution` because it needs `project-source.sh`, the `Changes` gap handling
and the container-script extraction from that branch.

- `project-map`: `plymouth-theme  mori-boot-theme` — the gap is gone.
- `debian/plymouth-theme/MISSING.md`: deleted.
- `debian/plymouth-theme/debian/control`: source and binary `mori-plymouth-theme`, with
  `Provides/Replaces/Breaks: cutefish-plymouth-theme` so machines holding upstream's copy
  migrate rather than conflict. `Maintainer:` is `Mori OS <devel@morii-os.invalid>`, a
  documented placeholder on a reserved TLD — no mail domain exists for the organisation.
- `changelog`: one new `1.0-1` stanza; the upstream stanzas below it are untouched.
- `copyright`: rewritten — artwork is Mori-original, the packaging's origin is stated.
- `install`: the Plymouth theme, the GRUB theme, and the GRUB drop-in.
- `cutefish-plymouth-theme.cfg` → `50-mori-boot-theme.cfg` (`git mv`), setting
  `GRUB_THEME=/usr/share/grub/themes/mori/theme.txt`.
- `postinst/prerm/postrm`: theme `mori-bloom`, each call guarded by `command -v`.
- `debian/cutefish-desktop/debian/control`: `Depends: mori-plymouth-theme`.
- `debian/ci/install-check.sh`: stops grepping `cutefish-desktop` out of the check, and adds
  `dpkg --audit` and `apt-get check` with correct exit-status handling.

The repository key is `plymouth-theme`, the package is `mori-plymouth-theme`, the Plymouth
theme is `mori-bloom`. Three names, because three different things read them: the build map,
dpkg, and `plymouth-set-default-theme`.

### 4.5 Validated locally

| Check | Command | Result |
|---|---|---|
| Package builds | `debian/build.sh plymouth-theme` | `mori-plymouth-theme_1.0-1_all.deb`, 92 716 bytes, `Installed-Size: 137`, 10 theme files + 5 GRUB files + the GRUB drop-in |
| Metapackage still builds | `debian/build.sh cutefish-desktop` | builds; `Depends:` now names `mori-plymouth-theme` |
| Source map resolves | `debian/build.sh --map` | `ok plymouth-theme -> mori-boot-theme @ b7bf157` |
| Build order | `debian/build.sh --list` | `plymouth-theme` position 6, `cutefish-desktop` position 26 |
| Script API | `artwork/check-plymouth-script.py` | `ok` (quoted above) |
| Artwork not clipped | `artwork/generate-svg.py` assertion | passes; rendered PNGs inspected on dark and cream grounds |

### 4.6 What could not be shown, and why

**The splash cannot be rendered in this environment.** Plymouth loads a script theme only
against a pixel display, and a pixel display needs a kernel-owned virtual terminal. Attempts:

1. `unshare -m --propagation private` with `/dev/dri` bind-hidden →
   `could not find suitable rendering plugin`
2. the sandbox's real `bochs-drm` `/dev/dri/card0` with a pty console →
   `plugin.c:1002 open_device: could not open terminal: No such file or directory`, then
   `on_show_splash: no displays available to show splash on, waiting...`

Neither Ubuntu 22.04's nor Debian trixie's Plymouth ships an X11 renderer — only `drm.so` and
`frame-buffer.so` — so there is no path that does not need a VT. Transcript:
`/root/work/evidence/plymouthd-no-vt.log`, 90 lines.

This is a Phase 4 check on a VM or real hardware, not a defect in the theme. What *is*
established here: the package builds, installs, has the right contents, and the script parses
against the Plymouth version the target suite ships.

### 4.7 CI evidence

Pull request **https://github.com/Morii-OS/mori-packaging/pull/3**.
Dispatched run **`51814728666`** (`Build packages`, ref `mori/boot-splash`,
`everything=true`, started 2026-12-25T16:29:36Z). Job-by-job results are recorded in §8 once
the run finishes.

## 5. The zero-run question

`mori-compositor`, `mori-toolkit` and `mori-settings` produced **no** workflow runs at all from
the 2026-12-24 18:20 UTC push that produced identical runs in 18 other repositories. Ruled out
so far: the workflows are `state=active`; Actions is `enabled=true` with
`allowed_actions=all` both organisation-wide and on those repositories; the repositories were
created around 18:19 UTC (`CreateEvent`). Not settled. A Mori-owned `workflow_dispatch` on a
Mori workflow is the test that distinguishes a delivery problem from a runner problem, and it is
in flight in §8.

## 6. The organisation's own repository

`Morii-OS/.github` did not exist at the start of this phase, so the organisation had no profile,
no community health files and nowhere for a build recipe shared by 21 repositories to live.

Created (public) and pushed, commit `8891641`, 19 files:

| Path | Purpose |
|---|---|
| `profile/README.md` | the organisation page: what Mori is, where the thinking lives, all 29 repositories by role |
| `CONTRIBUTING.md` | design stance, the keep/change/never identity rules, what makes a change reviewable |
| `SECURITY.md` | private reporting route, the surfaces worth reporting against, and the honest statement that no security address exists |
| `SUPPORT.md` | where to ask, and a table of what is not supported yet |
| `CODE_OF_CONDUCT.md` | conduct, and enforcement as a one-person project can actually deliver |
| `PULL_REQUEST_TEMPLATE.md` | forces the author to say what ran, and to call a skipped test skipped |
| `ISSUE_TEMPLATE/` | bug report, enhancement, build-or-packaging problem, plus `config.yml` |
| `.github/workflows/build-component.yml` | the reusable component build |
| `ci/{install-packages,build,build-released,report-tests}.sh`, `ci/99-mori.conf` | what that workflow runs |
| `LICENSE`, `NOTICE.md` | GPL-3.0-or-later, and the record of what came from Cutefish CI |

`GET /repos/Morii-OS/.github/community/profile` → `health_percentage: 100`.

Three deliberate decisions:

- **The build reaches only Morii-OS sources.** Dependencies are cloned from `Morii-OS`, the
  scripts come from `Morii-OS/.github`, released packages from `Morii-OS/mori-packaging`. There
  is no fallback to an upstream organisation or to a download host that is not published; a
  missing Mori source fails with a named error instead of proceeding against something else.
- **A container step runs a script by path.** Nothing is inlined as a quoted shell command
  inside a step: `ci/build.sh` is runnable from any checkout and readable in a log, and the
  `Changes` job's lint in `mori-packaging` continues to enforce it.
- **`ci/99-mori.conf` keeps the upstream font rules unchanged.** The reference images committed
  to the component repositories were rendered under them, so "rebranding" that file would
  silently change what the text tests assert. Only the filename, the header and the attribution
  are Mori's.

`ci/report-tests.sh` is the piece the addendum asked for in different words: the job summary
states how many tests ran, how many failed and how many were skipped, and when a component
built without a single test case running it prints **compiled, not tested** and emits a warning
annotation instead of leaving a green tick to be read as coverage.

## 7. Component CI ownership

The 21 component repositories held a four-line stub that delegated to
`cutefishos/.github/.github/workflows/build.yml@main`, and passed **upstream** repository names
as dependencies — `cutefish-toolkit`, `cutefish-framework`, `icons`. So a pull request against
Mori code was tested by a recipe Mori does not own, against sources from the project it is
migrating away from.

Mapping applied: `icons → mori-icon-theme`, `cutefish-toolkit → mori-toolkit`,
`cutefish-framework → mori-framework`. `released: cutefish-ghostty-vt` is left alone because it
names a *package* in `mori-packaging`, not a repository — renaming it is packaging work with its
own compatibility consequences, recorded in §9.

`mori-calculator` is the first conversion, commit `571df1a` on `mori/ci-owns-build`, so that the
reusable workflow is proven by one dispatched run before 21 repositories are pointed at it.

## 8. CI results

Measured, not expected. Every run below is a `build / trixie` job of the Mori-owned reusable
workflow `Morii-OS/.github/.github/workflows/build-component.yml@main`, in a `debian:trixie`
container, triggered by the `mori/ci-owns-build` pull request in each repository.

| repository | PR | run | job | tests | outcome |
|---|---|---|---|---|---|
| `mori-calendar` | [#1](https://github.com/Morii-OS/mori-calendar/pull/1) | [51819281951](https://github.com/Morii-OS/mori-calendar/actions/runs/51819281951) | 160202188386 | 92 passed, 0 failed (2.77 s) | success |
| `mori-clock` | [#1](https://github.com/Morii-OS/mori-clock/pull/1) | [51819285934](https://github.com/Morii-OS/mori-clock/actions/runs/51819285934) | 160202201054 | 218 passed, 0 failed (39.48 s) | success |
| `mori-compositor` | [#2](https://github.com/Morii-OS/mori-compositor/pull/2) | [51819294557](https://github.com/Morii-OS/mori-compositor/actions/runs/51819294557) | 160202227752 | 183 passed, 0 failed (114.44 s) | success |
| `mori-core` | [#2](https://github.com/Morii-OS/mori-core/pull/2) | [51819595628](https://github.com/Morii-OS/mori-core/actions/runs/51819595628) | 160203203048 | 31 passed, 0 failed across 11 ctest projects | success |
| `mori-disk-utility` | [#1](https://github.com/Morii-OS/mori-disk-utility/pull/1) | [51819298298](https://github.com/Morii-OS/mori-disk-utility/actions/runs/51819298298) | 160202240456 | 301 passed, 0 failed (5.07 s) | success |
| `mori-display-manager` | [#1](https://github.com/Morii-OS/mori-display-manager/pull/1) | [51819302262](https://github.com/Morii-OS/mori-display-manager/actions/runs/51819302262) | 160202254217 | 2 passed, 0 failed (31.94 s) | success |
| `mori-files` | [#2](https://github.com/Morii-OS/mori-files/pull/2) | [51819306129](https://github.com/Morii-OS/mori-files/actions/runs/51819306129) | 160202267002 | 33 passed, 0 failed (12.02 s) | success |
| `mori-framework` | [#1](https://github.com/Morii-OS/mori-framework/pull/1) | [51819311099](https://github.com/Morii-OS/mori-framework/actions/runs/51819311099) | 160202282181 | 198 passed, 0 failed (13.89 s) | success |
| `mori-icon-theme` | [#1](https://github.com/Morii-OS/mori-icon-theme/pull/1) | [51819318623](https://github.com/Morii-OS/mori-icon-theme/actions/runs/51819318623) | 160202304186 | **none registered** — ctest printed `No tests were found!!!` | success |
| `mori-installer` | [#2](https://github.com/Morii-OS/mori-installer/pull/2) | [51819321904](https://github.com/Morii-OS/mori-installer/actions/runs/51819321904) | 160202312274 | 43 passed, 0 failed (0.19 s) | success |
| `mori-preview` | [#1](https://github.com/Morii-OS/mori-preview/pull/1) | [51819327207](https://github.com/Morii-OS/mori-preview/actions/runs/51819327207) | 160202328304 | 66 passed, 0 failed (3.24 s) | success |
| `mori-qt-plugins` | [#1](https://github.com/Morii-OS/mori-qt-plugins/pull/1) | [51819599425](https://github.com/Morii-OS/mori-qt-plugins/actions/runs/51819599425) | 160203214591 | 3 passed, 0 failed (0.10 s) | success |
| `mori-settings` | [#2](https://github.com/Morii-OS/mori-settings/pull/2) | [51819342319](https://github.com/Morii-OS/mori-settings/actions/runs/51819342319) | 160202374777 | 178 passed, 0 failed (12.02 s) | success |
| `mori-system-monitor` | [#1](https://github.com/Morii-OS/mori-system-monitor/pull/1) | [51819343065](https://github.com/Morii-OS/mori-system-monitor/actions/runs/51819343065) | 160202377593 | 49 passed, 0 failed (4.92 s) | success |
| `mori-terminal` | [#1](https://github.com/Morii-OS/mori-terminal/pull/1) | [51819347149](https://github.com/Morii-OS/mori-terminal/actions/runs/51819347149) | 160202390550 | 108 passed, 0 failed (4.30 s) | success |
| `mori-text-editor` | [#1](https://github.com/Morii-OS/mori-text-editor/pull/1) | [51819350762](https://github.com/Morii-OS/mori-text-editor/actions/runs/51819350762) | 160202401428 | 77 passed, 0 failed (1.94 s) | success |
| `mori-toolkit` | [#1](https://github.com/Morii-OS/mori-toolkit/pull/1) | [51819362959](https://github.com/Morii-OS/mori-toolkit/actions/runs/51819362959) | 160202441061 | 765 passed, 0 failed (21.51 s) | success |
| `mori-video-player` | [#1](https://github.com/Morii-OS/mori-video-player/pull/1) | [51819359325](https://github.com/Morii-OS/mori-video-player/actions/runs/51819359325) | 160202430472 | 58 passed, 0 failed (14.26 s) | success |
| `mori-wallpapers` | [#1](https://github.com/Morii-OS/mori-wallpapers/pull/1) | [51819363931](https://github.com/Morii-OS/mori-wallpapers/actions/runs/51819363931) | 160202444652 | **none registered** | success |
| `mori-xdg-desktop-portal` | [#1](https://github.com/Morii-OS/mori-xdg-desktop-portal/pull/1) | [51819368701](https://github.com/Morii-OS/mori-xdg-desktop-portal/actions/runs/51819368701) | 160202460386 | 1 passed, 0 failed (1.44 s) | success |

All twenty runs in the table finished and every job succeeded. Eighteen of them ran tests; the
other two — `mori-icon-theme` and `mori-wallpapers` — compiled and installed with none registered,
and say so. The counts came from the
job logs: the runner-side summary endpoint (`GET /actions/runs/<id>/summary`) returns 404 for these
jobs, because `ci/report-tests.sh` writes only to `$GITHUB_STEP_SUMMARY`, which the API does not
expose for a self-hosted job. **2,406 tests passed, 0 failed, 0 skipped.**

`mori-calculator` proved the reusable workflow before any of this, and is not in the table because its
branch is `mori/ci-owns-build` against PR #1: run
[51816994005](https://github.com/Morii-OS/mori-calculator/actions/runs/51816994005), job
160194907649, 16:47:58Z → 16:55:46Z, **success**, `100% tests passed, 0 tests failed out of 43`
(0.91 s), both caches missed with Skia objects compiled in the log. Its registered labels are
`logic` (24 tests, 0.08 s), `layout` (10, 0.77 s) and `scenario` (8, 0.10 s) — 42 of 43; the
repository defines no `timing` label, verified by grep, so nothing was excluded from that count.

### 8.1 Why these are real builds and not cache replays

`Restore the compiler cache` searched `ccache-trixie-<run id>` and printed **`Cache not found for
input keys:`** in every one of the twenty jobs — a miss by run id is by design, so each job had
nothing to replay (`mori-compositor` took 114 s of ctest alone, which a replay would not). `Restore Skia` searched
`skia-trixie-246589f5013ce969f4d2168bf39e0604e15959f1617a8a73106317cfb66d35ee` and missed on every
repository that lists Skia, with `third_party/skia` objects compiled in the log; it was **skipped**
for `mori-icon-theme`, `mori-qt-plugins` and `mori-wallpapers`, which is what their dependency rows
say, and a skipped cache step is not counted as a build of anything.

Step `5 Build the released packages` was skipped in nineteen jobs and **succeeded in one**:
`mori-terminal` declares `released: cutefish-ghostty-vt`, so `ci/build-released.sh` cloned
`Morii-OS/mori-packaging` at `main`, ran `debian/build.sh --install cutefish-ghostty-vt`, printed
`==> [cutefish-ghostty-vt] OK`, installed `cutefish-ghostty-vt-dev_1.0.1-1_amd64.deb`, and the
terminal then built against it. That is a Mori CI build of a Mori packaging tree feeding a Mori
component — the first end-to-end proof of the chain, and it is worth noting that the package name
there is still upstream's, which §9.1 keeps as packaging work.

### 8.2 The generator defect that failed two of the first runs

`bin/ci-projects.tsv` was a tab-separated table read by bash. Bash treats tab as `$IFS` whitespace,
so runs of tabs collapse and an **empty interior column shifts every later column left**. Two
repositories got the wrong inputs from it: `mori-core`'s `test-projects` value landed in `packages:`,
and `mori-qt-plugins`' apt packages landed in `dependencies:`. Run
[51819293601](https://github.com/Morii-OS/mori-core/actions/runs/51819293601) failed at step 4 with

    E: Unable to locate package common/appruntime/session/cutefish-services/tests

which is `mori-core`'s test-project column being fed to `apt-get install` — the honest failure of an
input that should never have existed. The table was converted to `|`-separated
(`bin/ci-projects.psv`) and the two heads corrected: `86a497e` in `mori-core`, `510d8b5` in
`mori-qt-plugins`, each also explained on its PR thread
([mori-core#2](https://github.com/Morii-OS/mori-core/pull/2#issuecomment-8071915061),
[mori-qt-plugins#1](https://github.com/Morii-OS/mori-qt-plugins/pull/1#issuecomment-8071915443)).
Both then succeeded, and all twenty `with:` blocks were re-audited against the new table afterwards
— the remaining eighteen had no empty interior column, which is why only two were wrong.

### 8.3 `mori-boot-theme`: three red runs, three different causes, now green

Run [51820119026](https://github.com/Morii-OS/mori-boot-theme/actions/runs/51820119026) failed at
the masters check with `warning: Not a git repository` and exit 129. `debian:trixie` has no git, so
`actions/checkout` said *"To create a local Git repository instead, add Git 2.18 or higher to the
PATH"* and delivered a **tarball with no `.git`** — the check was asking git what the committed state
was in a checkout that had no index to ask. `commit d027bb8` compares files with `cmp` instead, and
`generate-svg.py` now reports the masters it wrote rather than sorting the directory it writes into.

Run [51821567426](https://github.com/Morii-OS/mori-boot-theme/actions/runs/51821567426) got past
that and failed with `artwork/check-plymouth-script.py: Permission denied`, exit 126: the two
checker scripts were committed `100644` while the workflow invokes them by path — the same bug
already fixed once in `Morii-OS/.github`. `commit 756f862` sets the bits and closes the class with
`artwork/ci-modes.sh`, which reads the workflow's own `run:` lines: *"ok: the 8 scripts this
workflow runs by path are executable and name an interpreter"*.

Run [51821855872](https://github.com/Morii-OS/mori-boot-theme/actions/runs/51821855872) passed all
six artwork steps and was still red, on the runner's own `Stop containers` step:

    ##[error]An error occurred trying to start process '/usr/bin/docker' with working directory
    '/home/runner/work/mori-boot-theme/mori-boot-theme'. Permission denied

`ci-bitmaps.sh` was restoring the tree with `cp -a "$keep"/. .`, and `cp -a` of a directory stamps
the *source* directory's ownership and mode onto the destination — so the checkout, owned by the
runner's user, had been given the mode of a `mktemp` directory created for root (700). Demonstrated
locally, then fixed in `a545967` by copying file by file with plain `cp -f`. Run
[51822394354](https://github.com/Morii-OS/mori-boot-theme/actions/runs/51822394354), job
160212141296, **completed success** with every step green including `Stop containers` — which also
settles the cause. The run's own output is the artwork record:

    ok: the 8 scripts this workflow runs by path are executable and name an interpreter
    ok: 4 vector masters regenerate byte-identically, and the generator is the only thing that wrote them
    rendered to different bytes on this librsvg (the size is checked next): grub/themes/mori/background.png
    ok: 12 bitmaps at their specified sizes, theme and GRUB references resolve, palette matches the specification
    ok: plymouth/mori-bloom/mori-bloom.script — 14 functions, structure and API match Plymouth 24.004.60
    ok: banner renders deterministically, 16 rows x 32 columns

`background.png` is the proof behind the decision not to require byte equality for PNGs: trixie's
librsvg rendered it 22,541 bytes against the committed 22,371, at the same 1920×1080. A check that
fails on a library release is a check someone deletes.

### 8.4 `mori-packaging`, whose packaging identity is still running

Run [51814728666](https://github.com/Morii-OS/mori-packaging/actions/runs/51814728666) — head
`507b11f`, the tip of PR #3 — finished `Changes` (success, the lint that blocks an accidental
`bash -c` inline) and both **`Debian 13 arm64`** (job 160187761806) and **`Debian 13 amd64`**
(job 160187761872) with all nine steps green through `Upload packages`, producing artifacts
`packages-arm64` (77,713,381 B) and `packages-amd64` (80,579,029 B). The arm64 log contains
`mori-plymouth-theme_1.0-1_arm64.deb`: the renamed Plymouth package built inside the full desktop
build, which is what PR #5's `Depends` line needs to be satisfiable. **`WebKit arm64` and
`WebKit amd64` were still running** when this was written (both started 16:29Z); run
[51816851269](https://github.com/Morii-OS/mori-packaging/actions/runs/51816851269), the PR #4
validation dispatch, was still `pending` behind them.

### 8.5 What has not been shown by any of this

No job booted anything. The boot splash is still unverifiable in a container — Plymouth needs a
kernel-owned virtual terminal, evidence in `/root/work/evidence/plymouthd-no-vt.log` — so the green
artwork run proves the files are consistent with the specification, not that a screen shows them.
`mori-webkit` and `mori-computer-use` deliberately have no CI stub: the shared `ci/build.sh` is
CMake/Ninja only, `mori-computer-use` is cargo/Rust, and a WebKit build is hours long, so pointing
them at this workflow would manufacture red or misleading results. `mori-documentation`, `mori-os`,
`mori-packaging` and `mori-screenshot` are unmoved: the first three own their own workflows, and
`mori-screenshot` is not in `versions`, so it is not part of the product build.
*(Corrected in §10.15: as of this session's re-measurement, `mori-documentation` owns no workflow
file at all — it contains only `README.md` — so "the first three own their own workflows" was true
of `mori-os` and `mori-packaging` and not of `mori-documentation`.)*

## 9. Not done, in the order it blocks

Listed so nothing is mistaken for finished work. Full detail and the Phase 4 checklist belong in
the final report.

1. Packaging identity: 25 `Homepage: https://github.com/cutefishos/...` and 26
   `Description: CutefishOS ...` lines across `mori-packaging/debian/*/debian/control`.
2. The ISO's silent upstream dependency: `iso/config/archives/cutefish.list` points at
   `deb https://download.cutefish.org/debian trixie-nightly main`. A Mori image that installs
   from a host Mori does not run is not a Mori image, and this is the item that decides whether
   an ISO can honestly be built.
3. ISO naming: `iso.yml` lines 73–74, `NAME` in `iso/build.sh`, `username=cutefish`,
   `hostname=cutefish`.
4. Artifact and index names in `mori-packaging/.github/workflows/build.yml`: `cutefish-debian-13`
   at lines 483, 512, 551; `signed-by=/repo/cutefish.asc` at 519; `cutefish.asc` at 579 — and
   every consumer of those names.
5. Nightly presentation on `main`: `BUCKET: cutefish-deb` and
   `PUBLISHED: https://download.cutefish.org/debian` at lines 29–30, as its own pull request.
6. `mori-os/.github/workflows/docs-deploy.yml` line 18 gates on
   `github.repository == 'cutefishos/cutefish'` and uses upstream website secrets: it can never
   publish from Mori and must be replaced or removed.
7. `mori-installer` #1 is `UNSTABLE` and the installer has not been compiled anywhere yet.
8. Bounded retries and a second source for `mori-toolkit/scripts/fetch-skia.sh` and
   `mori-framework/scripts/fetch-pdfium.sh`. → **done in §10.7**, which found two silent failure modes
   on the way.
9. WebKit arm64 cache provenance: run `51788614703`, `GET /repos/Morii-OS/mori-packaging/actions/caches`.
10. 26 repository READMEs, and the descriptions, topics, homepages and badges of 28 repositories.
    → **done in §10.3 and §10.6**; the counts were wrong in both directions, it is 29 repositories and
    25 READMEs, and there are no badges anywhere to change.
11. Licence and asset audit, above all `mori-wallpapers` (20 930 KB, `NOASSERTION`) and
    `mori-icon-theme` (17 213 KB, GPL-3.0). → **measured and written up in §10.4 and `docs/LICENCES.md`**;
    the three decisions it raises belong to the owner and are listed there.
12. `mori-packaging/web/` still describes upstream download pages.
13. `PHASE3-ACTION-LOG.md` §6.1 overstates what was shown about WebKit on arm64, and its ISO
    paragraph needs correcting.
14. The Mori Bloom avatar: specified and rendered; uploading it changes the organisation's
    public appearance and is left for the owner.

## 10. After §9: READMEs, licences, three documents, and the two fetch scripts

Written as the work went on, so the last item is deliberately unfinished. Sixty-three pull requests
are open across sixteen branches and **none of them has been merged** — checked through the API rather
than remembered: no closed pull request anywhere in the organisation has a `merged_at`, **no repository
has a release** (29 checked), and **no repository has discussions enabled** (29 checked). No package
repository has been published, no publishing path enabled, and no ISO built from any branch in this
section; the one ISO built during this migration so far, run
[51799836088](https://github.com/Morii-OS/mori-packaging/actions/runs/51799836088), produced
`cutefish-1.0-nightly-20261225-1429-arm64.iso`, which is an upstream-based artifact and not a Mori
release. The `main` branches are unchanged except
`Morii-OS/.github` and `mori-boot-theme`, which §6 and §8.3 explain.

### 10.1 The installer still said the old name in two of its own tests

§7 recorded that `mori-installer` was `UNSTABLE`; it was unstable for a reason that was not the CI's
fault. Two assertions still expected the strings the product no longer uses:

| file | line | expected | source says |
|---|---|---|---|
| `tests/keepawake_test.cpp` | 107 | `"Cutefish Installer"` | `daemon/keepawake.cpp:42` inhibits with `Mori OS Installer` |
| `tests/capture.cpp` | 283 | `tr("Try Cutefish")` | `src/installerwindow.cpp:313` sets `tr("Try Mori OS")` |

The argument order was confirmed rather than assumed: the fake at `tests/keepawake_test.cpp:37`
records `{what, who, why, mode}`, so the third element is the one being compared.

`commit 3b743e9` on `mori/branding` (fast-forward from `7139781`, no history rewritten) changes the
two assertions and nothing else. Run
[51824520477](https://github.com/Morii-OS/mori-installer/actions/runs/51824520477), job
160218905465, **completed success**:

    100% tests passed, 0 tests failed out of 43
    13/43 Test #12: KeepAwake ......................... Passed    0.02 sec

The previous run on the same branch,
[51823306276](https://github.com/Morii-OS/mori-installer/actions/runs/51823306276) job 160215059709,
said `98% tests passed, 1 failed out of 43` — the failure was real and is now the reason the string
comparison is asserted rather than dropped.

### 10.2 `mori-packaging`: WebKit was built on both architectures, not restored

Run [51814728666](https://github.com/Morii-OS/mori-packaging/actions/runs/51814728666), head
`507b11f` — the tip of PR #3 — **completed success** with five jobs:

| job | id | window (UTC) | what the log shows |
|---|---|---|---|
| `Changes` | 160187690373 | 16:29Z | the lint that rejects an inlined `bash -c` |
| `WebKit arm64` | 160187761703 | 16:29:53 → 17:45:35 | `Free disk space`, `Check out WebKit`, `Build`, `Upload packages` all success |
| `WebKit amd64` | 160187761726 | 16:29:51 → 17:49:37 | the same four steps, success |
| `Debian 13 arm64` | 160187761806 | 16:29Z → 17:1x | nine steps green through `Upload packages` |
| `Debian 13 amd64` | 160187761872 | 16:29Z → 17:0x | the same |

Both WebKit jobs ran seventy-five to eighty minutes each — 16:29:53 → 17:45:35 and 16:29:51 →
17:49:37 — which is what a real build looks like and not what a cache restore looks like. The arm64
build is now *evidenced*; §9 item 13, correcting what the Phase 3 document claims about it, is still
open and is document work, not build work.

Worth stating exactly, because it is the sort of green tick that means nothing: the `webkit` job's own
`if:` is `needs.changes.outputs.webkit == 'true'`
([build.yml:296](https://github.com/Morii-OS/mori-packaging/blob/mori/boot-splash/.github/workflows/build.yml#L296)),
and the steps that compile are gated on `steps.cache.outputs.cache-hit != 'true'` at lines 330, 336 and
345. So a cache hit legitimately skips the build steps and the job still ends `success`. Which of the
two happened is only answerable from the log, not from the check mark — this run's log is the one that
shows `Build`, and §8.1's `Cache not found for input keys:` line is the check for the component jobs.

Run [51816851269](https://github.com/Morii-OS/mori-packaging/actions/runs/51816851269), the PR #4
validation dispatch on head `2f1fff7`, was still running when this was written: `Changes`
(job 160219991772) success, `WebKit amd64` 160220101998, `Debian 13 amd64` 160220102027, `WebKit
arm64` 160220102036 and `Debian 13 arm64` 160220102040 in progress.

### 10.3 Twenty-five READMEs, one script, and what it refuses to touch

Every repository now leads with what it is in Mori terms, above a paragraph that says where it came
from. `bin/readme-identity.py` (host-side, not committed) does four things and no more: replaces the
H1, replaces the first paragraph, appends a `## Part of Mori OS` block naming the upstream project,
the renaming, the provenance and how it builds, and drops the block's own `## License` heading when
the file already has one. **Nothing below the first paragraph is edited** — no identifiers, no
`org.cutefish.*` D-Bus names, no `cutefish_*` Wayland names, no CMake targets, no binary names, no
technical history, because those are what compatibility and attribution require and a global
find-and-replace would have destroyed them.

| repository | PR | commit | run on that commit | outcome |
|---|---|---|---|---|
| `calculator` | [#2](https://github.com/Morii-OS/mori-calculator/pull/2) | `a10e225` | [51826349492](https://github.com/Morii-OS/mori-calculator/actions/runs/51826349492) | success |
| `calendar` | [#2](https://github.com/Morii-OS/mori-calendar/pull/2) | `ceb484d` | [51826058543](https://github.com/Morii-OS/mori-calendar/actions/runs/51826058543) | success |
| `clock` | [#2](https://github.com/Morii-OS/mori-clock/pull/2) | `d44e695` | [51826064187](https://github.com/Morii-OS/mori-clock/actions/runs/51826064187) | success |
| `compositor` | [#3](https://github.com/Morii-OS/mori-compositor/pull/3) | `5fd6738` | [51826068391](https://github.com/Morii-OS/mori-compositor/actions/runs/51826068391) | success |
| `computer-use` | [#1](https://github.com/Morii-OS/mori-computer-use/pull/1) | `a9a0dda` | — | - |
| `core` | [#3](https://github.com/Morii-OS/mori-core/pull/3) | `657efec` | [51826073589](https://github.com/Morii-OS/mori-core/actions/runs/51826073589) | success |
| `disk-utility` | [#2](https://github.com/Morii-OS/mori-disk-utility/pull/2) | `00cb6b7` | [51826077601](https://github.com/Morii-OS/mori-disk-utility/actions/runs/51826077601) | success |
| `display-manager` | [#2](https://github.com/Morii-OS/mori-display-manager/pull/2) | `4812224` | [51826081288](https://github.com/Morii-OS/mori-display-manager/actions/runs/51826081288) | success |
| `documentation` | [#1](https://github.com/Morii-OS/mori-documentation/pull/1) | `8bb3716` | — | - |
| `files` | [#3](https://github.com/Morii-OS/mori-files/pull/3) | `7970832` | [51826085907](https://github.com/Morii-OS/mori-files/actions/runs/51826085907) | success |
| `framework` | [#2](https://github.com/Morii-OS/mori-framework/pull/2) | `935ada8` | [51826091559](https://github.com/Morii-OS/mori-framework/actions/runs/51826091559) | success |
| `icon-theme` | [#2](https://github.com/Morii-OS/mori-icon-theme/pull/2) | `ac86e6f` | [51826093807](https://github.com/Morii-OS/mori-icon-theme/actions/runs/51826093807) | success |
| `installer` | [#3](https://github.com/Morii-OS/mori-installer/pull/3) | `65abfb3` | [51826098785](https://github.com/Morii-OS/mori-installer/actions/runs/51826098785) | success |
| `packaging` | [#6](https://github.com/Morii-OS/mori-packaging/pull/6) | `b0d236a` | — | - |
| `preview` | [#2](https://github.com/Morii-OS/mori-preview/pull/2) | `134f2c1` | [51826104768](https://github.com/Morii-OS/mori-preview/actions/runs/51826104768) | success |
| `qt-plugins` | [#2](https://github.com/Morii-OS/mori-qt-plugins/pull/2) | `352fb61` | [51826107853](https://github.com/Morii-OS/mori-qt-plugins/actions/runs/51826107853) | success |
| `settings` | [#3](https://github.com/Morii-OS/mori-settings/pull/3) | `3e51ad2` | [51826112404](https://github.com/Morii-OS/mori-settings/actions/runs/51826112404) | success |
| `system-monitor` | [#2](https://github.com/Morii-OS/mori-system-monitor/pull/2) | `c6d2643` | [51826118717](https://github.com/Morii-OS/mori-system-monitor/actions/runs/51826118717) | success |
| `terminal` | [#2](https://github.com/Morii-OS/mori-terminal/pull/2) | `fd1cc7d` | [51826121449](https://github.com/Morii-OS/mori-terminal/actions/runs/51826121449) | success |
| `text-editor` | [#2](https://github.com/Morii-OS/mori-text-editor/pull/2) | `6e214f1` | [51826127951](https://github.com/Morii-OS/mori-text-editor/actions/runs/51826127951) | success |
| `toolkit` | [#2](https://github.com/Morii-OS/mori-toolkit/pull/2) | `ced5b05` | [51826131404](https://github.com/Morii-OS/mori-toolkit/actions/runs/51826131404) | success |
| `video-player` | [#2](https://github.com/Morii-OS/mori-video-player/pull/2) | `3d98a51` | [51826135349](https://github.com/Morii-OS/mori-video-player/actions/runs/51826135349) | success |
| `wallpapers` | [#2](https://github.com/Morii-OS/mori-wallpapers/pull/2) | `075b773` | [51826138585](https://github.com/Morii-OS/mori-wallpapers/actions/runs/51826138585) | success |
| `webkit` | [#1](https://github.com/Morii-OS/mori-webkit/pull/1) | `aa76702` | — | - |
| `xdg-desktop-portal` | [#2](https://github.com/Morii-OS/mori-xdg-desktop-portal/pull/2) | `621e006` | [51826144401](https://github.com/Morii-OS/mori-xdg-desktop-portal/actions/runs/51826144401) | success |

Twenty-one of them have CI, and all twenty-one finished **success**: the README change is a change
to a file the build does not read, and the runs prove it did not break one. Four do not have CI by
design — `webkit`, `computer-use`, `documentation` and `packaging` (§8.5) — and their pull requests
say so rather than implying a test they do not have.

Three wording corrections after reading the results: the `wallpapers` and `icon-theme` build
paragraphs now say *no test suite, data only* instead of describing a build step those repositories
do not run; the `webkit` and `computer-use` paragraphs say plainly that no Mori workflow builds
them; `mori-webkit` gained the one sentence its licence state deserves —

> **One gap:** the repository has no top-level `LICENSE` file…

— because it has none, which §10.4 documents.

### 10.4 The licence inventory, measured rather than assumed

`docs/LICENCES.md` (PR #5, §10.5) is the inventory. What was measured:

- 29 repositories by `License` in the API: **BSD-3-Clause 20, MIT 1** (`mori-terminal`, `LICENSE`
  1,067 B), **GPL-3.0 3** (`mori-icon-theme`, `mori-boot-theme`, `.github`), **NOASSERTION 1**
  (`mori-wallpapers`), **none 4** (`mori-webkit`, `mori-packaging`, `mori-documentation`,
  `mori-screenshot`).
- `mori-webkit` has no `LICENSE` file — `/blob/main/LICENSE` is 404 — and its README's `## License`
  section states per-file BSD-2-Clause and LGPL-2.1 and names four paths, **all four of which exist**:
  `Source/WebCore/LICENSE-APPLE`, `Source/WebCore/LICENSE-LGPL-2.1`, `Source/JavaScriptCore/COPYING.LIB`,
  `Source/ThirdParty/pdfjs/LICENSE`. The terms are documented; the root file is missing. That is an
  owner decision, not something to invent.
- `mori-compositor` carries three extra licence files for code it takes: `LICENSE.chromium` 1,536 B,
  `LICENSE.apsl` 20,285 B (`src/input/xkb_tracker.cpp`), `LICENSE.sommelier` 1,538 B
  (`src/wayland/protocols/zwp_text_input_v1.cpp`).
- **`mori-wallpapers`: the actual problem.** 12 `sources/*.jpg` totalling 7,920,955 bytes carry **no
  EXIF segment at all** and there is no credits file for them; the 10 `avatars/*.jpg` (670,213 B) *are*
  credited in `avatars/README.md`. The root `LICENSE` is 406 bytes of Unsplash-summary prose. So the
  wallpapers cannot be shown to be licensed for redistribution from anything inside the repository.
  Options and consequences are written in `docs/LICENCES.md`; choosing is the owner's.
- `mori-icon-theme`: 2,242 SVGs, 1,424 of them symlinks, `LICENSE` 35,129 B GPLv3. Both upstreams are
  GPL-3.0, so the copyleft is compatible with the surrounding BSD-3 tree — as long as the whole
  distribution is honest about it, which is what the licence document says.
- Bundled fonts: `NotoSans-Medium` 507,976 B, `NotoSans-SemiBold` 515,204 B, `OFL.txt` 4,182 B.
- SPDX headers: toolkit 402/516 files, framework 157/229, settings 248/346, compositor 6/1324.
- 26 `debian/copyright` DEP-5 files on `mori-packaging` `2f1fff7`.

### 10.5 Three documents that were missing, and the gate that checks them

`mori-os` PR [#5](https://github.com/Morii-OS/mori-os/pull/5) (branch `mori/phase4-blueprint`,
`64c9eef` then the correction `45b7146`) adds:

- `docs/LICENCES.md` — the inventory above, per repository, with the open decisions listed at the end;
- `docs/WEBSITE.md` — what the site has to say, where it is hosted, and the §9 item 6 blocker
  (`docs-deploy.yml` gates on `github.repository == 'cutefishos/cutefish'`);
- `docs/PHASE4-BLUEPRINT.md` — the Phase 4 checklist reduced to the work that needs the owner's
  approval or hardware, and nothing else;

plus index entries in `docs/README.md`. Run
[51825393117](https://github.com/Morii-OS/mori-os/actions/runs/51825393117) and run
[51826580453](https://github.com/Morii-OS/mori-os/actions/runs/51826580453) (job 160225454500,
`links, anchors, whose document this is`) both **completed success**. Locally,
`scripts/check-docs.sh` reports `ok: 19 documents, links and anchors resolve (4 structural note(s))` —
19 of the 24 tracked `*.md` files, the five excluded being exactly the pattern in the script:
`PHASE*-ACTION-LOG*` and `CLOUD-(PROMPT|HANDOFF)*`, whose text quotes upstream deliberately.

So this section is *not* linted by that gate, and the exclusion is the right rule for a log. It was
written against the same three checks by hand: one level-one heading per added section, no relative
link (every reference here is an absolute URL, so there is nothing for the link check to resolve), and
no sentence that names the old project as the product.

The gate lands *with* PR #5 rather than before it: `docs-check.yml` exists on `mori/phase4-blueprint`
and on no other branch, so none of the other pull requests can be gated by it until the chain merges.
Merging `mori/action-log` into `mori/phase4-blueprint` in a scratch worktree was tried and is clean —
no path is touched by both — and `check-docs.sh` still reports the same `ok: 19 documents` afterwards.

**One claim in the first draft was wrong and says so.** It asserted `mori-webkit` documented nothing;
its README does document the terms (§10.4). `45b7146` fixes the document and the correction is
recorded publicly on the pull request
([comment](https://github.com/Morii-OS/mori-os/pull/5#issuecomment-8073026488)), along with the count
correction from 24 to 25 README pull requests
([comment](https://github.com/Morii-OS/mori-os/pull/5#issuecomment-8073036042)).

### 10.6 Descriptions, homepages, topics — and an API that says it worked

`bin/repo-metadata.sh --write` set all 29 repositories: Mori-first descriptions of at most 220
characters, homepage `https://github.com/Morii-OS/mori-os` (`https://github.com/Morii-OS` for
`mori-os` and `.github`), and 2–8 technology topics each.

**`PATCH /repos/{owner}/{repo}` silently ignores `topics`.** The response echoes the *previous* list
and says nothing, so the write appeared to succeed and did not. Topics need
`PUT /repos/{owner}/{repo}/topics` with `{"names": […]}`. Read back after every write rather than
trusting the response; that is how this was found, and it is the same reason the README pass was
verified by reading the files after the push.

While checking identities: `https://morii-os.github.io` returns **404** today, and
`mori-compositor`'s homepage field pointed at it. Recorded in `docs/WEBSITE.md` as expected rather
than as a broken link, since no publishing path has been enabled — deliberately.

### 10.7 The two fetch scripts: a second source, and a check that what arrived is whole

§9 item 8 was the last unimplemented Phase 3 line, and implementing it found two defects that had
nothing to do with retries.

`mori-toolkit` PR [#3](https://github.com/Morii-OS/mori-toolkit/pull/3) (`4687bf9`) and `mori-framework`
PR [#3](https://github.com/Morii-OS/mori-framework/pull/3) (`7030748`), both on `mori/fetch-hardening`
based on `mori/ci-owns-build`. Both scripts now take a **list** of hosts (`MORI_SKIA_URLS`,
`MORI_PDFIUM_URLS`), retry each one `MORI_FETCH_ATTEMPTS` times (default 3) with a growing pause,
require the fetched revision to **be the pinned tree**, and check two known files exist on disk before
the tree is believed. Every second source was verified first: `github.com/google/skia` serves
`ea1e651d…` as tree `7ffd1a57…`, identical to `skia.googlesource.com`; `github.com/chromium/pdfium`
serves `99da130a…` as `20a3f1f2…`, identical to `pdfium.googlesource.com`; and the two folders
`fetch-pdfium.sh` takes from Chromium's mirrors are byte-identical between `chromium.googlesource.com`
and the projects' own repositories (`diff -r`, both projects). `chromium.googlesource.com/pdfium`
answers *repository not found*, so it is not claimed as a mirror, and Chromium's `build` headers have
no second host pinning that revision at all — they are retried and the script says why.

**The defect this found** was pre-existing and silent. `git sparse-checkout set --cone <dirs>` does
not understand the flag on every git this runs under — measured on 2.34.1, where `--cone` becomes the
first *pattern*:

| | old form | new form |
|---|---|---|
| Skia | 3,909 files, **no `BUILD.gn`, no `LICENSE`**, plus `bazel/ example/ platform_tools/ site/ tools/` | 3,829 files, `BUILD.gn` 117,856 B |
| PDFium | 1,536 files, **no `LICENSE`, no `DEPS`, no `BUILD.gn`, no `pdfium.gni`** | 1,562 files |

Both exited 0. `cmake/Skia.cmake:6` then fails with *"Skia is missing; run scripts/fetch-skia.sh"* —
pointing at the script that had just reported success. A vendored tree that silently loses its
`LICENSE` file is also precisely what a licence inventory ought not to have to discover after the fact.

**The second defect**: a blobless `git fetch` that *fails* still records its URL in the config as
where to ask for blobs (`remote.<url>.promisor=true`), so the next checkout goes back to the dead host
for them and can leave files out **while still exiting 0**. Each attempt now gets its own repository,
discarded on failure, and only the host that served the objects survives in the config.

Verified on git 2.34.1, all five cases: default order succeeds; an unreachable first host falls back
and produces the identical tree (3,829 files for Skia, `fpdfview.h` 65,988 B and `fpdf_view.cpp`
51,014 B for PDFium — the same bytes from both hosts); a corrupted tree pin rejects both hosts, exits
1 and leaves nothing in `third_party/`; a broken gitiles archive serves dragonbox and fast_float from
their own repositories with content identical to the archive; an unreachable Chromium host exits 1
saying `no source served build_config.h at 0c62137b…` without writing the revision stamp.

The CI consequence is stated in both pull requests rather than left to be discovered: `Cache Skia`
keys on `hashFiles('mori-toolkit/scripts/fetch-skia.sh')`
([build.yml:256](https://github.com/Morii-OS/mori-packaging/blob/mori/boot-splash/.github/workflows/build.yml#L256)),
so the first build after it merges refetches Skia; PDFium has no cache step at all (lines 262–264), so
that script runs on every framework build regardless.

Runs for these two heads were dispatched and **still in progress** when this was written:
[51829140574](https://github.com/Morii-OS/mori-toolkit/actions/runs/51829140574) and
[51829154206](https://github.com/Morii-OS/mori-framework/actions/runs/51829154206). Both are
reported complete, at job and step level, in §10.9.

### 10.8 What this closes from §9, and what it does not

- **Item 8** — bounded retries and a second source for the two fetch scripts: **done**, §10.7.
- **Item 10** — READMEs, descriptions, topics, homepages: **done**, §10.3 and §10.6. The badge part of
  that item turned out to be nothing: all 29 repositories' READMEs were scanned for `![` markup and
  none contains a badge, so there was no upstream status badge to remove.
- **Item 11** — the licence and asset audit: **measured and documented**, §10.4 and `docs/LICENCES.md`.
  Not *resolved*: `mori-wallpapers` cannot be shown to be redistributable from what is in the
  repository, `mori-webkit` has no root `LICENSE` file, and the unlicensed scripts inside
  `mori-packaging` are unlicensed on purpose until someone chooses a terms for Mori's own work.
  Those three are owner decisions, listed as such.
- **Item 14** — the Mori Bloom avatar: still the owner's to approve; uploading it changes the
  organisation's public appearance.
- Items 1–7, 9, 12 and 13 are unchanged by this section. `mori-packaging` PRs #1–#6 carry items 1–5
  and 12, `mori-os` #5 carries item 6's replacement plan, item 9's cache evidence is §8.4 and §10.2,
  and item 13 is a correction to a *finished* document that §10.2 supersedes.

### 10.9 The two fetch PRs, with their runs read at step level

Both runs finished after §10.7 was written. Neither green check rests on a cache restore.

| repository | run | head | job | steps | window | tests |
|---|---|---|---|---|---|---|
| `mori-toolkit` | [51829140574](https://github.com/Morii-OS/mori-toolkit/actions/runs/51829140574) | `4687bf9` | 160233637598 `build / trixie` | **success**, 15/16 (step 5 `Build the released packages` skipped) | 18:27:18Z → 18:43:09Z | `100% tests passed, 0 tests failed out of 765` |
| `mori-framework` | [51829154206](https://github.com/Morii-OS/mori-framework/actions/runs/51829154206) | `7030748` | 160233681821 `build / trixie` | **success**, 16/17 (the same skipped step) | 18:27:24Z → 18:38:19Z | `100% tests passed, 0 tests failed out of 198` |

The only skipped step in either is `Build the released packages`, which belongs to the released-package path of the recipe and not to these two repositories;
nothing that was supposed to compile was skipped. The totals are the same as the pre-change runs on `mori/readme-identity` —
51826131404 job 160224018860 (765) and 51826091559 job 160223894242 (198), both `100% tests
passed, 0 tests failed` — so the hardening changed the fetch, not the code under test.

The fetches ran for real, and the logs say so:

- toolkit, 18:28:25Z: `Cache not found for input keys: skia-trixie-1c87bdcf10af78e8655d487d3eee6cd7500b9f65132158f0b68bd8e02e655feb`;
  18:28:26Z `fetching chrome/m156 (ea1e651d7a105f5ca327dfd65d28957957279e2e) from https://skia.googlesource.com/skia`;
  18:28:28Z `got ea1e651d… from https://skia.googlesource.com/skia`; at the end
  `Cache saved with key: skia-trixie-1c87bdcf…`, 60,467,626 bytes. A cache miss is what makes that a
  fetch: the key hashes the script itself, so the hardened script cannot restore the old entry.
- The old script's entry (key `246589f5…`, saved 18:19:58Z in run 51826131404) held 60,543,369 bytes.
  **The 75,743-byte difference is not evidence about the source tree** — each entry also contains the
  *built* `build/mori-toolkit/skia` output, so two compiles differing by 0.1% says nothing. What the
  sparse-checkout fix rests on is the file counts measured in the sandbox (§10.7: 3,909 files with no
  `BUILD.gn` under the old form, 3,829 with it under the new), not these sizes. I said otherwise in a
  comment on `mori-toolkit#3` and corrected it publicly there rather than editing it.
- Both runners report `git version 2.47.3`; the sandbox where the `--cone` mis-parse was measured
  reports 2.34.1. That is the reason the defect survived: on 2.47.3 the old form evidently produced a
  usable tree — those pre-change runs compiled Skia and passed their suites — while on 2.34.1 it
  silently produced a different file set. Both exited 0 on both versions, and `init --cone` followed
  by `set <dirs>` is the form both agree on.
- framework, 18:34:19Z: `fetching chromium/8158 (99da130a26ad610843d041a509efd8ea68cc05b7) from
  https://pdfium.googlesource.com/pdfium`, `got …` one second later. No `serves … as tree …; not
  using it` line means the pinned tree matched; no `did not work, trying` line means the primary
  host served it; `public/fpdfview.h` and `fpdfsdk/fpdf_view.cpp` were then used to build 591
  objects, which is the sentinel check passing on a runner rather than in `/tmp`.

**What the framework run does not prove about Skia** — worth recording, because it decides a merge
order. `Morii-OS/.github`'s dependency step is

```
git clone --quiet --depth 1 "https://github.com/Morii-OS/$dependency.git" "src/$dependency"
```

which clones the **default branch**. So mori-framework's run built Skia through `mori-toolkit@main`'s
fetch script, not the hardened one, and the cache key is the measurement: that run looked for and
saved `skia-trixie-246589f5013ce969f4d2168bf39e0604e15959f1617a8a73106317cfb66d35ee`, while the
toolkit run produced `1c87bdcf…`. The key hashes `src/mori-toolkit/scripts/fetch-skia.sh` and
`cmake/Skia.cmake` (`build-component.yml:113`), so different scripts, different keys. Two
consequences: merging `mori-toolkit#3` is what actually puts the hardened fetch underneath
framework builds, and the first framework build after that refetches Skia. And the script on `main`
contains **no `echo` or `printf` at all** — that is why the framework log has no Skia lines, and
why "a 60 MB vendored tree arrived, from wherever, silently" was the condition being fixed.

### 10.10 Packaging: the run, the label, the guards, and what has never been published

Run [51816851269](https://github.com/Morii-OS/mori-packaging/actions/runs/51816851269)
(`mori/packaging-identity`, head `2f1fff7`, `workflow_dispatch`), read at job level at 18:56:27Z, with the two WebKit jobs still on their container build:

| job | id | result | steps | window |
|---|---|---|---|---|
| Changes | 160219991772 | success | 6/6 | 17:52:24Z → 17:52:38Z |
| Debian 13 arm64 | 160220102040 | **success** | 12/12 | 17:52:43Z → 18:33:01Z |
| Debian 13 amd64 | 160220102027 | **success** | 12/12 | 17:52:41Z → 18:40:11Z |
| WebKit amd64 | 160220101998 | in progress | 6/10 | 17:52:41Z → |
| WebKit arm64 | 160220102036 | in progress | 6/10 | 17:52:43Z → |

Artifacts from the two completed build jobs: `packages-arm64` 77,748,960 bytes and
`packages-amd64` 80,612,292 bytes. `Repository`, `Install` and `Publish` were not in the job list
yet — they need the WebKit jobs to finish, so the absence is "not created", not "skipped". That
reading held for an hour and nine minutes: §10.12 is the same run after it finished, and it is the
one to believe about the last three jobs.

**PR #7, `mori/test-status` `26d67b7`** — `debian/ci/test-status.sh` plus a
`Say what this build tested` step in the `build` job and an unconditioned one in the `webkit` job,
after `Build` and before `Upload packages`. It reads the rules files rather than a hardcoded list, so
it cannot drift, and it never fails a build. Measured over the 26 rules files: **16** pass
`-DBUILD_TESTING=OFF`, **1** empties the recipe (`cutefish-webkit`, "The API tests are not built."),
**6** have no override, and **3** run their own commands (`qt-plugins` `dbus-run-session --
dh_auto_test`, `cutefish-computer-use` `cargo test --release --offline`, `cutefish-ghostty-vt`
`zig build test-lib-vt`, under `nocheck`). **17 of 26 packaged projects are therefore compiled in
the repository build without their tests being run** — previously nothing in the job said so, and
"packages built green" was being read as though it covered the tests.

**`mori/iso-identity` guards, run rather than asserted.** In a detached worktree of the branch, with
`live-build` installed, three invocations of `iso/build.sh`:

| input | result |
|---|---|
| `MORI_APT_LINE` unset | exit 1 — `MORI_APT_LINE is not set. Name the APT archive Mori operates; there is no Mori archive published yet, so a build without one is not possible.` |
| `MORI_APT_LINE="deb [signed-by=/usr/share/keyrings/cutefish.asc] https://download.cutefish.org/debian trixie-nightly main"` | exit 1 — `MORI_APT_LINE names an archive Mori does not operate:` |
| valid Mori-shaped line + `MORI_APT_KEY="https://download.cutefish.org/mori.asc"` | exit 1 — `MORI_APT_KEY comes from a host Mori does not operate:` |

Each exits before `lb config`, and `git status --porcelain` was empty afterwards: no rendered
archive file, no `lb clean`, no build tree, **no ISO**. YAML parses for `iso.yml`, `pages.yml` and
`build.yml`; `bash -n` passes for `iso/build.sh`, `iso/ci-build.sh`, `web/publish.sh`,
`web/index.sh`, `debian/publish.sh`, `debian/ci/build-packages.sh`; the Changes job's quoting lint
finds no `[b]ash -e[a-z]*o pipefail -c '` hits on `mori/packaging-identity`, `mori/iso-identity`,
`mori/readme-identity` or `mori/test-status`.

**Mori has published nothing, and here is the measurement of that** rather than the assertion:

- `mori-packaging` has **0 repository secrets, 0 variables, 0 environments**, and `has_pages` is
  false. So the `Front page` steps that read green in runs 51642924778 (job 159643128451, 5/5) and
  51799836088 exited at `R2 is not configured; skipping`. A green Publish step is not a publish.
- 14 artifacts exist. Unauthenticated `GET …/actions/artifacts` returns HTTP 200 (metadata), while
  `GET …/artifacts/{id}/zip` returns **HTTP 401** — nothing is publicly downloadable.
- Four of those artifacts are live images: `cutefish-1.0-nightly-20261224-1830-amd64`
  1,657,705,977 B, `-arm64` 1,676,529,038 B (both on `main`, run 51642924778), and
  `cutefish-1.0-nightly-20261225-1429-arm64` 1,676,595,528 B, `-amd64` 1,657,777,023 B (run
  51799836088) — **6,668,607,566 bytes of upstream-fed images**, all built while
  `iso/config/archives/cutefish.list` was the archive. They are not Mori releases and are not
  described as such anywhere; deleting them is the owner's call.
- `https://morii-os.github.io` is still 404 (§10.5).

Findings were posted as comments: [mori-packaging#5](https://github.com/Morii-OS/mori-packaging/pull/5#issuecomment-8073812891),
[mori-packaging#6](https://github.com/Morii-OS/mori-packaging/pull/6#issuecomment-8073813135),
[mori-os#6](https://github.com/Morii-OS/mori-os/pull/6#issuecomment-8073939517),
[mori-toolkit#3](https://github.com/Morii-OS/mori-toolkit/pull/3#issuecomment-8073997198) with its
[correction](https://github.com/Morii-OS/mori-toolkit/pull/3#issuecomment-8074005794), and
[mori-framework#3](https://github.com/Morii-OS/mori-framework/pull/3#issuecomment-8074012370).

### 10.11 The documentation prose pass, and the totals after it

`docs/architecture.md` was the last Mori-tree document that spoke as upstream: it opened "How the
Cutefish desktop is put together" with no framing, and its *Building and shipping* section said
packages "are published to the APT repository at download.cutefish.org, with signed build
provenance for every file" — a sentence §10.10's measurements contradict for Mori. `docs/building.md`
already carried the `<!-- identity: upstream -->` marker and the "a build done this way is not a
Mori OS build" paragraph, so it needed nothing; the root `ARCHITECTURE.md` was written as Mori's
from the start.

`mori-os` PR [#6](https://github.com/Morii-OS/mori-os/pull/6) (`mori/docs-prose`, `001d3c4`, based on
`mori/phase4-blueprint`) adds the marker and a framing paragraph naming the interface families that
keep their names, says both organisations in the repository paragraph (linking `REPOSITORY_MAP.md`),
separates upstream's archive from Mori's absence of one in *Building and shipping*, points at
`PHASE4-BLUEPRINT.md`, and lists `ARCHITECTURE.md` in `docs/README.md` — the index offered seven
documents and omitted the one architecture document Mori wrote. Run
[51832302122](https://github.com/Morii-OS/mori-os/actions/runs/51832302122), job 160243700807
`links, anchors, whose document this is`, **success**, 5/5 steps, 18:53:32Z → 18:53:37Z, printing
`ok: 19 documents, links and anchors resolve (4 structural note(s))` — the same four notes as the
base branch, so the new links resolve on a checkout.

Org totals, re-measured across all 29 repositories with the API rather than recalled: **65 open
pull requests, 0 merged** (`merged_at` null on every closed PR), **0 releases**, **0 repositories
with discussions enabled**. Licences as in §10.4: 20 BSD-3-Clause, 3 GPL-3.0, 1 MIT, 1 NOASSERTION,
4 with no recognised licence file — those four are owner decisions and are listed in
`docs/LICENCES.md`.

### 10.12 The packaging run to its end, and the one thing its green did not cover

Run [51816851269](https://github.com/Morii-OS/mori-packaging/actions/runs/51816851269)
(`build.yml`, `mori/packaging-identity` at `2f1fff7`, `workflow_dispatch` with `publish` unticked)
completed **success** at 20:05:04Z after 2 h 12 m 40 s. Every job, at step level:

| job | id | result | steps | window |
|---|---|---|---|---|
| Changes | 160219991772 | success | 6/6 | 17:52:24Z → 17:52:38Z |
| Debian 13 amd64 | 160220102027 | success | 12/12 | 17:52:41Z → 18:40:11Z |
| Debian 13 arm64 | 160220102040 | success | 12/12 | 17:52:43Z → 18:33:01Z |
| WebKit arm64 | 160220102036 | success | 11/11 | 17:52:43Z → 19:06:40Z |
| WebKit amd64 | 160220101998 | success | 11/11 | 17:52:41Z → 20:02:35Z |
| Repository | 160269943381 | success | 11 green, 1 skipped | 20:02:38Z → 20:03:15Z |
| Install amd64 | 160270205302 | success | 4/4 | 20:03:18Z → 20:04:59Z |
| Install arm64 | 160270205318 | success | 4/4 | 20:03:21Z → 20:05:04Z |
| Publish | 160270897695 | **skipped** | 0 steps | 20:05:04Z |

The builds were builds. Neither `Debian 13` log contains a single `Cache restored from key` line,
and each contains 71 `dpkg-deb: building package` lines. Both WebKit jobs opened with a cache miss
(amd64: `Cache not found for input keys: webkit-amd64-81dfa555807de9e9d934104f2d514102d3bb0c2c-…`)
and compiled: amd64's `Build` step ran 17:55:18Z → 20:02:24Z across 8,433 ninja targets, arm64's
17:53:34Z → 19:06:33Z. Resulting artifacts: `packages-amd64` 80,612,292 B, `packages-arm64`
77,748,960 B, `webkit-amd64` 82,112,015 B, `webkit-arm64` 79,490,974 B, `cutefish-debian-13`
215,401,849 B.

`Repository` skips exactly one step and it should: step 6, `Take the rest from the last publish`,
has no last publish to take from, since Mori has never published an archive (§10.10). So the index
built there names only this run's packages. `Index`, `Checksums`, `Attest` and `Upload repository`
ran.

The two `Install` jobs are the first evidence that the desktop is installable as a set rather than
as twenty-six separate successes: a clean `debian:trixie` container, the 27 packages the index
offers (25 `cutefish-*`, `xdg-desktop-portal-cutefish`, `mori-plymouth-theme`), 783 packages
installed on amd64 and 776 on arm64 including dependencies, then `dpkg --audit` required to print
nothing and `apt-get check` to pass. `mori-plymouth-theme 1.0~git20261225173151.a545967-1+ci…` and
`cutefish-desktop 1.0+git20261225164538.2f1fff7+ci…` both reached `Setting up`, which is the
dependency chain that broke run 51797410437.

**What that green does not mean.** `build.yml:489` describes the install as happening "checking its
signature too", and it did not: apt logged `Ign:1 file:/repo trixie-nightly InRelease` and
`Ign:3 file:/repo trixie-nightly Release.gpg`, the index is unsigned, and the branch at
`build.yml:517-519` therefore used `signed=trusted=yes` instead of
`signed-by=/repo/cutefish.asc`. Signature checking is not disabled by a switch anyone flipped — it
turns itself on the first time Mori signs the index, which needs the owner's key decision (§9, and
`PHASE4-BLUEPRINT.md`). Until then this job proves resolvability and post-install consistency, not
authenticity, and the log now says so where the workflow comment does not.

The `Publish` job was created and skipped, because the dispatch did not tick `publish`. Its first
step's two guards were nevertheless executed against the branch in a scratch directory rather than
only read: `BUCKET=""` exits 1 with `BUCKET is not set; this workflow has nowhere to publish to.`,
and a named bucket with an unsigned index exits 1 with `The repository is not signed; refusing to
publish it unsigned.`. Neither reaches an `aws` command, and the repository has no R2 secret to
reach one with anyway.

Commented at job level on
[mori-packaging#4](https://github.com/Morii-OS/mori-packaging/pull/4#issuecomment-8075392965), on
the PR whose head that run built, and the overstated sentence reported there as well.

### 10.13 The Cutefish references that remain, counted rather than estimated

"Identifiers are kept" was an argument in §10.3 and never a count, so every retained reference was
measured at the top of each repository's chain — the `mori/readme-identity` heads listed in the
pull-request table, plus `mori-os` at `45b7146`, `.github` at `01b631ff` and `mori-boot-theme` at
`a545967` — with `git grep -I -c -i cutefish` per checkout, and the same for `org.cutefish.`,
`cutefish_` and `github.com/cutefishos`:

| repository | head | `cutefish` | `org.cutefish.*` | `cutefish_*` | upstream links |
|---|---|---|---|---|---|
| `mori-compositor` | `5fd6738` | 5405 | 195 | 554 | 26 |
| `mori-toolkit` | `ced5b05` | 1469 | 17 | 285 | 31 |
| `mori-framework` | `935ada8` | 896 | 20 | 31 | 28 |
| `mori-core` | `657efec` | 2831 | 116 | 1 | 29 |
| `mori-display-manager` | `4812224` | 182 | 12 | 3 | 27 |
| `mori-files` | `7970832` | 531 | 81 | 2 | 28 |
| `mori-settings` | `3e51ad2` | 1501 | 83 | 2 | 76 |
| `mori-terminal` | `fd1cc7d` | 394 | 0 | 1 | 27 |
| `mori-text-editor` | `6e214f1` | 456 | 5 | 2 | 26 |
| `mori-preview` | `134f2c1` | 419 | 3 | 2 | 26 |
| `mori-video-player` | `3d98a51` | 426 | 3 | 2 | 26 |
| `mori-calendar` | `ceb484d` | 519 | 6 | 2 | 26 |
| `mori-calculator` | `a10e225` | 173 | 1 | 2 | 26 |
| `mori-clock` | `d44e695` | 669 | 14 | 4 | 26 |
| `mori-disk-utility` | `00cb6b7` | 596 | 9 | 3 | 26 |
| `mori-system-monitor` | `c6d2643` | 321 | 2 | 2 | 26 |
| `mori-installer` | `65abfb3` | 970 | 24 | 3 | 27 |
| `mori-xdg-desktop-portal` | `621e006` | 162 | 16 | 0 | 3 |
| `mori-qt-plugins` | `352fb61` | 96 | 4 | 3 | 2 |
| `mori-icon-theme` | `ac86e6f` | 37 | 0 | 26 | 2 |
| `mori-wallpapers` | `075b773` | 6 | 0 | 0 | 2 |
| `mori-packaging` | `b0d236a` | 377 | 0 | 0 | 36 |
| `mori-documentation` | `8bb37168` | 3 | 0 | 0 | 0 |
| `mori-computer-use` | `a9a0dda` | 40 | 5 | 9 | 2 |
| `mori-webkit` | `aa76702e` | 761 | 1 | 0 | 3 |
| `mori-os` | `45b7146` | 656 | 23 | 18 | 54 |
| `.github` | `01b631ff` | 30 | - | - | - |
| `mori-boot-theme` | `a545967` | 4 | 0 | 0 | 0 |
| **total, 28 heads** | | **19,930** | **640** | **957** | **611** |

Twenty-eight of the organisation's 29 repositories are counted; `mori-screenshot` is absent because
it has one commit and no pull request, and that commit documents why the repository is empty. Three
rows came from shallow clones fetched **by branch name** rather than by SHA — GitHub answered
`couldn't find remote ref` to `git fetch --depth 1 origin <sha>` for `mori-documentation`,
`mori-computer-use` and `mori-webkit` — and the fetched SHA was compared against the pull request
head before it was counted, which is how those three matched.

Why each family stays, and what removing it would cost:

- **640 `org.cutefish.*`** — D-Bus service and interface names. They are the wire names every
  client asks for, so renaming them is a coordinated change across the session, the portals and any
  third-party application that talks to Mori's settings, bought for no user-visible gain. That is
  why `docs/architecture.md` names these interface families out loud (§10.11) instead of leaving a
  reader to assume a rename is pending.
- **957 `cutefish_*`** — two unrelated things, measured apart rather than lumped. In
  `mori-compositor` the bulk are Wayland protocol interface names (`cutefish_shell_v1`,
  `cutefish_window_hints_v1`, `cutefish_status_item_v1`, `cutefish_surface_blur_v1`,
  `cutefish_shell_surface_v1` — renaming one is a protocol change every client must follow) and
  CMake helper functions (`cutefish_add_test` alone occurs 152 times in that repository).
  `mori-icon-theme`'s 26 are **all CMake functions** in `cmake/install-theme.cmake.in`
  (`cutefish_install`, `cutefish_copy`, `cutefish_source`), not icon file names — checked before
  writing this sentence, because the first draft assumed they were file names and that would have
  been a wrong claim in a table about accuracy.
- **611 `github.com/cutefishos`** — provenance, kept deliberately: the `## Part of Mori OS` blocks
  §10.3 added name the project the code came from, `UPSTREAM_ATTRIBUTION.md` and `docs/LICENCES.md`
  cite it, and `mori-packaging`'s 36 keep upstream's homepage and tarball fields so a `.deb` can be
  traced back to the source it was built from.
- **the remaining 17,722** — binary package names (`mori-packaging` declares 25 `Package:
  cutefish-*` stanzas, counted with `git grep -I -oE '^Package: cutefish[a-z0-9-]*'`), installed
  file paths and `.desktop` names, CMake targets and `project()` names, `Copyright:` lines naming
  Cutefish authors, and the inherited git history in `mori-os`'s own documents, where 656 of them
  are the record of what was migrated and why.

The visible branding is not in that list because it was changed: the boot splash (§4), the session
branding in `mori-core`/`mori-compositor`/`mori-display-manager`, `mori-settings`, the installer's
own two tests (§10.1), and the descriptions, topics and homepages (§10.6). What is left is names
and attribution, and no find-and-replace was run anywhere in this phase — §10.3's script refuses to
edit below the first paragraph, and the table above is the size of what that refusal preserves.

### 10.14 Two documents caught contradicting the measurements, and the run that checks the renamed chain

Writing the final report meant re-reading the documents that make claims, and two of them had
fallen behind this session's own evidence. Both were corrected rather than noted.

**`docs/PHASE4-BLUEPRINT.md`, mori-os PR [#7](https://github.com/Morii-OS/mori-os/pull/7)**
(`mori/blueprint-evidence`, `243f0dd`, based on `mori/docs-prose`). §1 said "twenty finished jobs,
2,406 tests"; it now says 2,449 (2,406 across the twenty rollout runs plus `mori-calculator`'s 43,
run 51816994005, job 160194907649) and names the four README pull requests that produced no build
run, so 25 pull requests and 21 runs can both be true on the page. That list was wrong as first
committed here and is corrected at the end of §10.15. §5's fetch line
separates what landed — two hosts walked with `ATTEMPTS` retries and a completeness check,
`MORI_SKIA_URLS` = `skia.googlesource.com` then `github.com/google/skia`, `MORI_PDFIUM_URLS` =
`pdfium.googlesource.com` then `github.com/chromium/pdfium` — from what has not: **Mori operates
neither of those hosts**, so the mirror half of the criterion is unmet, and
`build-component.yml` clones `mori-toolkit`'s default branch for the script, so framework keeps
using the old one until `mori-toolkit#3` merges. §8's line "the fetch scripts have no retry budget,
no checksum and no second source" was true when the document was written and is false now.

The two that mattered:

- The blueprint's `Release signed` criterion, and `build.yml:489`'s comment saying the install
  happens "checking its signature too", describe something run 51816851269 did **not** do. apt
  logged `Ign:1 file:/repo trixie-nightly InRelease` and `Ign:3 file:/repo trixie-nightly
  Release.gpg` on both architectures, so `build.yml` took `signed=trusted=yes`. The document now
  states that the green `Install` jobs prove resolvability and post-install consistency
  (`dpkg --audit` silent, `apt-get check` passing, 783 and 776 packages) and prove nothing about
  authenticity until a key exists.
- The `cutefish-desktop` criterion can now cite a run: jobs 160270205302 and 160270205318 installed
  the 27-package index in clean `debian:trixie` containers. It stays unticked because the criterion
  is the published archive, not a workflow artifact.

Gate: run [51842871487](https://github.com/Morii-OS/mori-os/actions/runs/51842871487), job
160277458589 `links, anchors, whose document this is`, **success**, 5/5 steps, 20:22:22Z →
20:22:27Z, `ok: 19 documents, links and anchors resolve (4 structural note(s))` — the same four
notes as the base. Reported on the pull request:
[#7 comment](https://github.com/Morii-OS/mori-os/pull/7#issuecomment-8075653655).

**`PHASE3-ACTION-LOG.md`, mori-os PR [#8](https://github.com/Morii-OS/mori-os/pull/8)**
(`mori/phase3log-webkit-claim`, `302e89d`, based on `mori/blueprint-evidence`) closes the one Phase
3 item in the brief's F list that was still open. The log had explained `WebKit arm64` finishing in
nine seconds by saying its build steps are "conditional on the architecture" and that the job
"finishes by uploading an empty artifact", concluding the row "proves only that the job schedules".
Job 160137968773's log says something else:

```
2026-12-25T14:23:34Z  Cache Size: ~76 MB (79484714 B)
2026-12-25T14:23:34Z  Cache restored successfully
2026-12-25T14:23:34Z  Cache restored from key: webkit-arm64-81dfa555807de9e9d934104f2d514102d3bb0c2c-0c839802…
```

The steps are gated on `steps.cache.outputs.cache-hit != 'true'`, and the only place the
architecture enters that job is the cache key `webkit-${{ matrix.arch }}-…`. The artifact was
79,500,888 bytes, not empty. So the row was a **cache-restored artifact**, which is exactly what
must not be counted as a build; the paragraph now says so and points at run 51816851269's job
160220102036 (`Cache not found for input keys: webkit-arm64-81dfa555…`, `Build` 17:53:34Z →
19:06:33Z) as where the arm64 build is actually proven. Gate: run
[51843496119](https://github.com/Morii-OS/mori-os/actions/runs/51843496119), job 160279482328,
**success**, 5/5, 20:27:42Z → 20:27:46Z.

**Run 51842616029**, dispatched 20:20:11Z on `mori/test-status` (`26d67b7`), is the first run of
the whole packaging chain. Everything above `mori/packaging-identity` had zero CI runs (§10.10), so
PRs #5, #6 and #7 — the ISO identity guards, the README pass, and the test-status reporting — were
so far proved only by `bash -n`, YAML parsing and the executed `iso/build.sh` guards. What this run
carries and the earlier one could not: the repository artifact renamed to `mori-debian-13`
(`build.yml:498/527/566`), the keyring renamed to `/repo/mori.asc` (`:534`, published as
`debian/mori.asc` at `:594`), and the `Say what this build tested` steps (`:288` in the build job,
`:370` in the WebKit job). Its `Changes` job (160276679846) passed 20:20:18Z → 20:20:31Z including
`Check the workflow quoting`; the rest of its jobs could not be written in advance and are reported
in §10.16, which was added when the run finished at 21:44:33Z. This paragraph is left as it was
written at 20:20Z.

**Publishing state, re-measured across the whole organisation rather than one repository: 0
secrets, 0 variables and 0 environments summed over all 29 repositories** — read per repository with
`GET /repos/Morii-OS/<repo>/actions/{secrets,variables}` and `/environments` and added up. With
`Publish` skipped in run 51816851269 and both of its guards verified to exit 1 (§10.12), there is no path from any of
these branches to a published artifact that does not first require a person.

Totals as this section is committed: **67 open pull requests, 0 closed, 0 merged** (counted per
repository from the API, and cross-checked with `search/issues?q=org:Morii-OS+is:pr+is:merged` →
`total_count: 0`), 29 repositories, 0 releases, 0 repositories with discussions enabled.

### 10.15 Every run the organisation has ever made, and what each failure was

Rather than reporting the runs that went well, the whole Actions history was pulled per repository
(`GET /repos/Morii-OS/<repo>/actions/runs?per_page=50`) at 20:36Z and counted: **89 workflow runs
across 24 of the 29 repositories — 76 success, 10 failure, 1 cancelled, 1 skipped, 1 in progress**
(the chain-tip packaging run 51842616029, which reached `completed success` at 21:44:33Z and is
reported job by job in §10.16). By trigger:
57 `pull_request`, 24 `push`, 8 `workflow_dispatch`.

Five repositories have never produced a run, and the reason differs for each — which matters,
because these five are not the same set as the four README pull requests that were never dispatched:

- `.github` — its only workflow is `build-component.yml`, a `workflow_call` reusable. It executes
  transitively inside every component run and cannot be dispatched on its own.
- `mori-webkit` — has code (`CMakeLists.txt`, `Source`, `Tools`) and deliberately no CI stub: the
  shared `ci/build.sh` is CMake/Ninja for the product tree, and this is a multi-hour native build
  already covered by `debian/ci/build-webkit.sh` in `mori-packaging` (§8.5).
- `mori-computer-use` — has code (`Cargo.toml`, `src`, `.cargo`, `protocols`) and equally
  deliberately no stub, because it is cargo/Rust and the shared recipe would only produce red.
- `mori-documentation` — contains `README.md` and nothing else: no workflow file, because there is
  no code to build. Not a decision so much as an empty repository.
- `mori-screenshot` — `README.md` only, not in `versions`, so not part of the product build either.

The thirteen runs that are not a `success` in that count — 10 failures, 1 cancelled, 1 skipped, 1
still in progress — each with what it was and what superseded it:

| repository | run | what happened | resolution |
|---|---|---|---|
| `mori-core` | 51819293601 | the rollout generator used tabs as IFS fields, so columns shifted and apt was told to install `common/appruntime/session/cutefish-services/tests` | `ci-projects.psv` with `|` delimiters, head `86a497e`; green 51819595628 (§8.2) |
| `mori-qt-plugins` | 51819333318 | the same generator defect, second repository | head `510d8b5`; green 51819599425 (§8.2) |
| `mori-calculator` | 51816163307 | `Build and test` and `Report what ran` both exited **126** — the shared scripts arrived from `Morii-OS/.github` without the executable bit | `01b631ff` in `.github` (`ci: set the executable bit the workflow's steps depend on`, 16:47:31Z); green 51816994005 with 43 tests |
| `mori-installer` | 51647150061 | 2026-12-24: `98% tests passed, 1 tests failed out of 43` — `KeepAwake.holdsSleepIdleAndTheLidUntilReleased` expected `"Cutefish Installer"` against a source string that says `Mori OS Installer`. This is the `UNSTABLE` the Phase 3 log recorded | `3b743e9` corrected both assertions; green 51824520477 (§10.1) |
| `mori-installer` | 51823306276 | the same assertion, failing again on `mori/branding` before that commit landed — which is what proved the fix was needed rather than cosmetic | superseded by 51824520477 (§10.1) |
| `mori-boot-theme` | 51820119026 | three red pushes, three different causes: `artwork/check-plymouth-script.py: Permission denied` (exit 126), then the missing `.git`, then the skipped Plymouth check | §8.3; green 51822394354 |
| `mori-boot-theme` | 51821567426 | as above, the second cause (`stop needing a .git that the container does not have`, `d027bb83`) | §8.3 |
| `mori-boot-theme` | 51821855872 | as above, the third cause (`run the Plymouth check too, and fail early if a step cannot run`, `756f8625`) | §8.3 |
| `mori-os` | 51642494362 | `Update website` on a push to `main`, **skipped** — the inherited upstream workflow whose only step was `if: github.repository == 'cutefishos/cutefish'` with `WEBSITE_REPO` and `WEBSITE_DISPATCH_TOKEN` | replaced for new work by `docs-check.yml` in the documentation PRs; the org still has 0 secrets, so it could never have deployed anything (§10.5) |
| `mori-packaging` | 51788614703 | **cancelled** 18 s into the amd64 `Build` because the default `fail-fast` tore it down after arm64 fell | `fail-fast: false` and `mori/ci-guard-probe` (§6 of the Phase 3 log) |
| `mori-packaging` | 51792639545 | the deliberate probe: instrumented guard, and it showed the guard's own error message was the unreliable part (`Error: --install needs devscripts and equivs` printed after `Setting up equivs (2.3.2)`) | root-caused in the same section; later runs green |
| `mori-packaging` | 51797410437 | the validating run: build jobs still failing on that guard, `Repository` correctly skipped | fixed; runs 51814728666 and 51816851269 are green end to end |
| `mori-packaging` | 51842616029 | the first run of the whole chain tip — the renamed `mori-debian-13` artifact, `signed-by=/repo/mori.asc`, the `Say what this build tested` steps | `Changes` 160276679846 success 6/6; all nine jobs in §10.16 |

Twenty-five repositories received a README pull request; twenty-one were dispatched through the
shared build. The four that were not — `mori-webkit`, `mori-computer-use`, `mori-documentation`,
`mori-packaging` — are not the never-run five above: `mori-screenshot` and `.github` got no README
pull request at all, and `mori-packaging` has had 8 runs of its own (4 green, 2 failed, 1 cancelled,
1 in progress). Nor are they interchangeable:
`mori-webkit` and `mori-computer-use` have code and no stub by
choice, `mori-documentation` has no code, and **`mori-packaging` does have Mori workflows**
(`build.yml`, `iso.yml`, `pages.yml`) — none of them triggered by `pull_request`, only push to
`main`, schedule and dispatch, so a README change there legitimately runs nothing. §8.5's phrase
"the first three own their own workflows" and this section's first draft "the four repositories that
deliberately have no Mori workflow" were both wrong about `mori-documentation` and `mori-packaging`;
the blueprint text in `mori/blueprint-evidence` now says which repository lacks what: commit
`fad1005`, gate run [51845039830](https://github.com/Morii-OS/mori-os/actions/runs/51845039830) job
160284426732 `links, anchors, whose document this is` **success** 5/5 steps, 20:40:52Z → 20:41:00Z,
`ok: 19 documents, links and anchors resolve (4 structural note(s))` — the same four notes as before,
and PR #7's description corrected to match rather than left contradicting the code.

Three things this inventory is evidence for, and one it is not. It is evidence that **no Mori
workflow has ever published anything**: the only `Publish` jobs in the organisation are the packaging
ones, they either skipped (unticked `publish`) or were never reached, and 0 secrets, 0 variables and
0 environments exist across all 29 repositories. It is evidence that every red run here was
root-caused rather than rerun until it went green. It is evidence that the failures were few: 10
red out of 89, and 8 of those 10 are three defects (the tab-delimited rollout list, the missing
executable bit, the installer assertion) plus the boot-theme triple. It is *not* evidence about the
five repositories that have never run — for those the honest statement is still "no Mori workflow
builds this", written into their pull requests and their READMEs.

### 10.16 The chain tip built end to end: run 51842616029, job by job

Finished 21:44:33Z, **completed success**, after 1 h 24 m 22 s (dispatched 20:20:11Z on
`mori/test-status` = `26d67b7`, with `publish` unticked). Every job below is what the API reported at
step level, not what the run summary said.

| job | id | result | window | steps |
|---|---|---|---|---|
| `Changes` | 160276679846 | success | 20:20:18 → 20:20:31 | 6/6, all success, incl. `Check the workflow quoting` and `Compare with the published build` |
| `Debian 13 amd64` | 160276782850 | success | 20:20:34 → 21:07:34 | 13/13, 0 skipped |
| `Debian 13 arm64` | 160276782764 | success | 20:20:35 → 21:21:20 | 13/13, 0 skipped |
| `WebKit arm64` | 160276782842 | success | 20:20:35 → 21:06:39 (46 m) | 12/12, 0 skipped |
| `WebKit amd64` | 160276782822 | success | 20:20:34 → 21:41:49 (1 h 21 m 15 s) | 12/12, 0 skipped |
| `Repository` | 160307312099 | success | 21:41:52 → 21:42:31 | 12 steps; **`Take the rest from the last publish` skipped** |
| `Install amd64` | 160307570655 | success | 21:42:34 → 21:43:51 | 6/6 |
| `Install arm64` | 160307570612 | success | 21:42:36 → 21:44:08 | 6/6 |
| `Publish` | 160308150944 | **skipped** | 21:44:08 | 0 steps executed |

These are real builds, not cache returns, and each job log was read to check that rather than assumed:
`0` `Cache restored from key` lines in all four build jobs, `Cache not found for input keys:
webkit-arm64-…` printed once in each WebKit job, `71` `dpkg-deb: building package` lines in each
Debian job, and `[8433/8433]` reached in `WebKit amd64`. Artifacts: `packages-amd64` 80,610,969 B,
`packages-arm64` 77,741,940 B, `webkit-arm64` 79,507,644 B, `webkit-amd64` 82,100,364 B, and the
repository as **`mori-debian-13` 215,402,483 B** — the rename from `cutefish-debian-13`
(`build.yml:498/527/566`) is now demonstrated by a published-artifact listing rather than by reading
the file. `Repository` also wrote `==> trixie-nightly (amd64 arm64): 49 packages in /work/repo`,
attested 127 subjects to the Public Good Sigstore instance, and ran with `SIGNING_KEY:` empty.

The new `Say what this build tested` steps worked, and what they say is a refusal to overclaim. Both
Debian jobs printed `### What this build tested` with `**Compiled, not tested** — configured with
`-DBUILD_TESTING=OFF`` for 16 projects (`cutefish-toolkit`, `cutefish-framework`,
`cutefish-compositor`, `filemanager`, `terminal`, `xdg-desktop-portal-cutefish`, `settings`,
`system-monitor`, `disk-utility`, `clock`, `text-editor`, `video-player`, `calendar`, `calculator`,
`preview`, `cutefish-installer`), `**No test override in this packaging**` for 6 (`icons`,
`wallpapers`, `plymouth-theme`, `cutefish-core`, `cutefish-dm`, `cutefish-desktop`) and
`**Tested during the package build** — `override_dh_auto_test:` has a recipe` for 3 (`qt-plugins`,
`cutefish-ghostty-vt`, `cutefish-computer-use`), closing with "So an artifact from this job is
compiled and installed, **not tested**". The WebKit jobs print the same for `cutefish-webkit`:
"`override_dh_auto_test:` has no recipe, so whatever the build configured, the package check ran
nothing".

Install repeated §10.12's finding on the renamed repository, which is the point of this run: 27 Mori
`.deb` files fetched from `file:/repo` on each architecture, `0 upgraded, 783 newly installed` on
amd64 and `776` on arm64, `Setting up mori-plymouth-theme (1.0~git20261225173151.a545967-1+ci20261225202028)`
and `Setting up cutefish-desktop (1.0+git20261225183706.26d67b7+ci20261225202028)`, with
`dpkg --audit` and `apt-get check` silent — and still **no signature verification**:
`Ign:1 file:/repo trixie-nightly InRelease` and `Ign:6`/`Ign:3 … Release.gpg` on amd64/arm64, so
`build.yml:533-534` did not take the `signed-by=/repo/mori.asc` branch at all; that branch needs an
`InRelease`, which needs the key that only a person can create. The rename is therefore complete and
the trust anchor is still missing, which is what the blueprint now says.

**What this run also exposed.** Its `COMMITS` input resolved `cutefish-toolkit ffbc7e7` and
`cutefish-framework 9c61873`, and both of those are today's `main` heads — so packaging runs the
*old* fetch scripts, whose `Fetch Skia` (7.2 s amd64, 4.9 s arm64) and `Fetch PDFium` (10.5 s, 11.1 s)
steps printed no provenance line at all, no second host and no completeness check. §1 of the blueprint
claimed the fetches "log what they did" on the strength of the component runs; corrected in
`6c53d30` on `mori/blueprint-evidence`, gate run 51850452403 job 160301796896 success 5/5,
21:27:09Z → 21:27:14Z. Packaging inherits the hardening when `mori-toolkit#3` and `mori-framework#3`
merge, and not before.

### 10.17 Re-count for the report, one measurement error of my own, and 47 tags nobody wrote about

Before writing the final report every org-level number was measured again rather than quoted from
earlier sections.

**Runs.** 91 workflow runs across 24 of the 29 repositories, all now terminal: **79 success, 10
failure, 1 cancelled, 1 skipped**, triggers 59 `pull_request`, 24 `push`, 8 `workflow_dispatch`. The
two new mori-os gate runs (51845039830, 51850452403) and the finished packaging chain-tip run are what
§10.15 counted as 89 with one in progress; nothing regressed.

**An error in my own measurement, disclosed because it touches a claim I have made repeatedly.** The
first pass summed environments with `gh api repos/Morii-OS/<repo>/environments --jq 'length'` and got
**58**. That is wrong: the endpoint answers with an object, and `length` of an object counts its
*keys*, not its environments. Re-measured with
`if type=="array" then length else (.environments|length) end`, the real total is **0 environments**,
and 0 secrets and 0 variables at both repository and organisation level
(`/orgs/Morii-OS/actions/{secrets,variables}` → `total_count: 0`). The claim in §10.14 and §10.15 was
therefore right by luck and is right by measurement now. Nothing in the organisation has a secret, a
variable, or an environment, which is the structural reason no workflow can publish even if a tick were
wrong.

**47 tags that this log never mentioned.** They sit on nine repositories and they are upstream's, not
Mori's, all plain version numbers pointing into the inherited history:
`mori-framework` (5) `0.7 0.5 0.4 0.2 0.1`; `mori-core` (7) `0.8 0.7 0.5 0.4 0.3 0.2 0.1`;
`mori-files` (7) same; `mori-settings` (7) same; `mori-icon-theme` (7) same; `mori-qt-plugins` (4)
`0.5 0.3 0.2 0.1`; `mori-terminal` (3) `0.7 0.5 0.4`; `mori-calculator` (3) `0.4 0.3 0.1`;
`mori-wallpapers` (4) `1.0 0.4 0.2 0.1`. All 47 are annotated nowhere near a Mori release: **0 GitHub
Releases exist org-wide**, so no tag has an attached release, and `mori-packaging` — the repository
that would carry a product tag — has **0 tags**. They were left alone because deleting or moving tags
is removing history, which is outside what this phase was allowed to do; they belong in the owner's
Phase 4 list as "decide whether Mori's first version tags replace the inherited ones or start from a
higher number", alongside the version policy in §3 of the blueprint.
