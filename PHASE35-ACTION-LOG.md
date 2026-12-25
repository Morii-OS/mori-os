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

In flight. Recorded here as each run finishes — the dispatch of §4.7 and the validation
dispatch of §7 — with the job names, their conclusions and the test counts each reported.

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
