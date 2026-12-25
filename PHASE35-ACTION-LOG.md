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
   `mori-framework/scripts/fetch-pdfium.sh`.
9. WebKit arm64 cache provenance: run `51788614703`, `GET /repos/Morii-OS/mori-packaging/actions/caches`.
10. 26 repository READMEs, and the descriptions, topics, homepages and badges of 28 repositories.
11. Licence and asset audit, above all `mori-wallpapers` (20 930 KB, `NOASSERTION`) and
    `mori-icon-theme` (17 213 KB, GPL-3.0).
12. `mori-packaging/web/` still describes upstream download pages.
13. `PHASE3-ACTION-LOG.md` §6.1 overstates what was shown about WebKit on arm64, and its ISO
    paragraph needs correcting.
14. The Mori Bloom avatar: specified and rendered; uploading it changes the organisation's
    public appearance and is left for the owner.
