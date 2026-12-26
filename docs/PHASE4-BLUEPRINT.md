# Phase 4 blueprint

Phase 4 is the release. This document is written so that Phase 4 needs exactly two
things from the owner — **approval** and **a machine to boot** — and no decisions
about sequencing, versioning, naming or rollback. Every step below either has a
command, a named owner, or a reason it cannot be automated.

The state this was written against: 29 repositories, all with `main` as the default
branch, 35 open pull requests (21 CI, 5 branding, 5 mori-packaging, 4 mori-os — plus
the one carrying this file, which makes 36), no PR merged, no release, no package
repository published, no publishing path enabled. CI numbers are in §8 of
PHASE35-ACTION-LOG.md.

## 1. What is already finished

So that nobody redoes it:

- **Mori owns its CI.** 21 repositories build through reusable workflows in
  `Morii-OS/.github` against Mori sources; the recipes no longer come from
  `cutefishos/.github`. Twenty-one dispatched runs, all green: 2,449 tests passed, 0
  failed, 0 skipped — twenty of them from the shared-recipe rollout (2,406) and
  `mori-calculator` separately (run 51816994005, job 160194907649, 43 tests). Each README
  change was then dispatched through the same build: 21 runs, all green. There were 25
  README pull requests, and the four that produced no run do not share a reason:
  `mori-webkit` and `mori-computer-use` have code but deliberately no shared-recipe stub
  (§2.4); `mori-documentation` contains `README.md` and nothing else, so there is nothing
  to compile; and `mori-packaging` does own Mori workflows (`build.yml`, `iso.yml`,
  `pages.yml`) that simply never trigger on `pull_request` — only push to `main`, schedule
  and dispatch — so a README change there starts no run. Each of those pull requests says
  which of these it is, rather than implying a test it does not run. Evidence per
  repository is posted on each pull request.
- **The vendored fetches log what they did.** `mori-toolkit#3` and `mori-framework#3`
  give `fetch-skia.sh` and `fetch-pdfium.sh` a second source, a completeness check and
  visible provenance; runs 51829140574 (job 160233637598, 765 tests) and 51829154206 (job
  160233681821, 198 tests) each printed a cache miss, a fetch from the named host and a
  `got <sha>` line, so the trees arrived rather than being assumed. That is the component
  pipeline only. Packaging still builds `main` of each project — run 51842616029 resolved
  `cutefish-toolkit ffbc7e7` and `cutefish-framework 9c61873`, which are both the current
  `main` heads — so its `Fetch Skia` and `Fetch PDFium` steps printed **no output at all**,
  in 7.2 s and 10.5 s on amd64 and 4.9 s and 11.1 s on arm64: `main`'s script clones
  `--quiet` and trusts the result. Packaging gets the second host, the completeness check and
  the provenance line only once both pull requests merge.
- **Packaging licences are complete.** 26 `debian/copyright` files in DEP-5 format on
  `mori/packaging-identity`, including Skia (`third_party/skia/*`, BSD-3-Clause) and
  the OFL-1.1 test fonts.
- **The boot splash exists.** `Morii-OS/mori-boot-theme`: the `mori-bloom` Plymouth
  theme, the `mori` GRUB theme, the asset checker, and a green workflow
  (run 51822394354, job 160212141296). The package is `mori-plymouth-theme` with
  `Provides/Replaces/Breaks` against the upstream name.
- **Identity cannot silently fall back to upstream.** The ISO build refuses a missing
  `MORI_APT_LINE` and refuses an upstream key; `os-release` is `ID=mori`; the download
  script refuses to run without `MORI_DOWNLOAD_BASE`; the docs deploy workflow that
  pointed at upstream's site is deleted; the profile README and health files are in
  `Morii-OS/.github` at 100% profile health.

## 2. Merge order

Nothing here merges itself; each line is an owner approval followed by the command.
Squash-merging is fine in the application repositories, where a PR is one logical
change. **Do not squash** in mori-os and mori-packaging: those branches carry the
commit messages that explain why a change was made, and several of them are the only
record of a claim that turned out to be wrong.

### 2.1 Independent of each other — 21 CI pull requests

Merge in any order, in parallel. Each is `mori/ci-owns-build` → `main`:

| Number | Repositories |
|---|---|
| `#1` | mori-calculator, mori-calendar, mori-clock, mori-disk-utility, mori-display-manager, mori-framework, mori-icon-theme, mori-preview, mori-qt-plugins, mori-system-monitor, mori-terminal, mori-text-editor, mori-toolkit, mori-video-player, mori-wallpapers, mori-xdg-desktop-portal |
| `#2` | mori-compositor, mori-core, mori-files, mori-installer, mori-settings — the five that already carry a branding `#1` |

Before merging any of them, its job must be green on the **current** head, not on an
older commit. mori-installer is the case that proves the point: its branding PR failed
its own build until `3b743e9` moved two stale assertions — `KeepAwake` compared the
inhibitor against the name the branding commit had just changed, and
`tests/capture.cpp` measured the width of a button label the application no longer
shows. Watch run 51824520477 and merge only on green.

### 2.1b The five branding pull requests, after the CI ones

`mori/branding` (mori-compositor, mori-installer, mori-settings),
`mori/session-branding` (mori-core) and `mori/os-release-compat` (mori-files) all
target `main` and each `#1` predates the CI rewrite. So merge §2.1 first, then bring
`main` into each branding branch — `git merge origin/main`, never a rebase, because a
rebase of a branch with an open PR rewrites published commits — and push. Only then is
its CI a test of Mori's recipe rather than `cutefishos/.github`'s. mori-installer is
already done this way: `mori/branding` carries the CI stub as cherry-picked commit
`7139781`, which is why its failure above was a real test failure and not an
infrastructure one.

### 2.2 mori-os — a chain, merged bottom-up with retargeting

```
main ← #1 mori/foundation (2664358)
        ← #2 mori/dev-environment (468ec0d)
           ← #3 mori/action-log (6335087)
           ← #4 mori/docs-identity (f672ec7)
              ← #5 mori/phase4-blueprint
```

Because each PR targets the branch below it, GitHub will not repoint them on its
own. Merge one, retarget the next, repeat:

```bash
gh pr merge 1 --repo Morii-OS/mori-os --merge
gh pr edit   2 --repo Morii-OS/mori-os --base main
gh pr merge 2 --repo Morii-OS/mori-os --merge
gh pr edit   3 --repo Morii-OS/mori-os --base main
gh pr merge 3 --repo Morii-OS/mori-os --merge
gh pr edit   4 --repo Morii-OS/mori-os --base main
gh pr merge 4 --repo Morii-OS/mori-os --merge
gh pr edit   5 --repo Morii-OS/mori-os --base main
```

`#3` reports `UNKNOWN` mergeability right now only because GitHub has not recomputed
it; `gh pr view 3 --json mergeable` re-checks it. If `docs-check` fails after any
merge, the cause is a relative link or an anchor in a document that moved — run
`scripts/check-docs.sh` locally, it reports the same list.

Order note: merge `#3` (the action logs) before `#4` if you want the log to be part
of the history `#4` documents, otherwise the logs land after the checker they were
written with. Either is fine; doing both in one day is the tidier option.

### 2.3 mori-packaging — the release-critical chain

```
main ← #2 mori/build-name-resolution (4b1af1c)
        ← #3 mori/boot-splash (507b11f)
           ← #4 mori/packaging-identity (2f1fff7)
              ← #5 mori/iso-identity (78c4618)
main ← #1 mori/system-identity (e799133)      ← independent, but merge it BEFORE #3
```

`#1` and `#3` both edit `debian/cutefish-desktop/debian/control`, so `#1` goes first
and `#3` takes a one-hunk conflict in the metapackage dependency list; resolve it by
keeping both sides (Mori's `os-release` identity lines *and*
`mori-plymouth-theme`). The command shape is the same as §2.2:

```bash
gh pr merge 1 --repo Morii-OS/mori-packaging --merge
gh pr merge 2 --repo Morii-OS/mori-packaging --merge
gh pr edit  3 --repo Morii-OS/mori-packaging --base main
gh pr merge 3 --repo Morii-OS/mori-packaging --merge
gh pr edit  4 --repo Morii-OS/mori-packaging --base main
gh pr merge 4 --repo Morii-OS/mori-packaging --merge
gh pr edit  5 --repo Morii-OS/mori-packaging --base main
```

`#5` must be last. It is the one that removes the last upstream fallback, and until
it is merged the ISO build can still be talked into using an upstream archive.

### 2.4 What is deliberately not in this list

`mori-webkit`, `mori-computer-use`, `mori-documentation`, `mori-screenshot` and
`mori-packaging`'s own repository do not carry a `mori/ci-owns-build` PR. The shared
recipe in `.github` builds CMake/Ninja projects; computer-use is Cargo/Rust, WebKit is
a multi-hour native build already covered by `debian/ci/build-webkit.sh` in
mori-packaging, and `mori-documentation` and `mori-screenshot` contain a `README.md` and
no code at all. mori-packaging is the odd one out: it has its own Mori workflows, they
just do not run on pull requests. Phase 4 gives computer-use its own
workflow and leaves the README-only repositories alone.

## 3. Version and changelog policy — the decision that blocks releases

`debian/build.sh:309` fails when a package's `debian/changelog` version does not
match the `versions` file. Phase 3.5 deliberately left every changelog untouched,
because changing them is the moment "nightly" becomes "release", and that is not an
agent's call.

The decision to make, with the default the tooling already assumes:

1. **Nightly**: `versions` stays at the upstream `1.0` and the build appends
   `~nightly$(date +%Y%m%d)` at build time. No changelog edits, CI keeps building.
2. **Release**: bump `versions` and the matching changelog entries in the same commit
   as the tag, in mori-packaging only, never in the component repositories — that is
   where `build.sh` reads from and it keeps one commit per release.
3. **Mori's own number**: Mori OS 1.0 is a *distribution* version; component versions
   stay upstream-shaped so that re-syncing from `upstream` never conflicts.

Once (1) or (2) is chosen, §5 turns it into a workflow job; nothing else in this
blueprint depends on the answer.

## 4. Rollback

Rules first: **no force-push, no history rewrite, no branch deletion of anything that
was merged, no `aws s3 sync --delete`, no package removal from a published
repository.** Every rollback below therefore adds a commit or moves a pointer; it
never erases.

| Thing to undo | How | Verification |
|---|---|---|
| A merged component PR | `git revert -m 1 <merge-sha>` on `main`, push a branch, PR it, merge | CI green again; `git log` shows both the change and the revert |
| A merged packaging PR | same, then rebuild affected packages | new package version (higher) with the old content — never re-publish a version number that already existed |
| A published package version that is bad | publish a higher version; `Breaks: <pkg> (< bad)` against it; never delete from the archive | `apt-get install pkg` resolves to the new version on a clean chroot |
| The signing key is compromised | publish a `Release` signed by the new key from a path the old key cannot rewrite, revoke the old on the key page, set `MORI_FINGERPRINT` to the new one | the website and the last-known-good `sources.list` both change |
| A bad ISO | delete/replace the `LATEST-<arch>` pointer first so the download page stops advertising it, then remove the file | the index page lists only verified images |
| A boot-theme package rename that broke someone's system | revert the `Provides/Replaces/Breaks` PR, re-release the old name | a machine that had the upstream theme still upgrades |
| A green CI that lied | the workflow file is in `main`: revert the commit that changed it | a known-red run is recorded, not hidden |

Nothing in Phase 3.5 needs rolling back. Two things need *finishing* instead, and the
difference matters: the Plymouth theme was renamed rather than dropped, and the
`--bootappend-live username=mori hostname=mori` line was kept and disclosed — reverting
it is a one-line change if §6.3 fails on hardware.

## 5. Release validation criteria

A release is valid when every line is true and has a link next to it. Anything
skipped, cached, or "should be fine" is **not** a pass — a cache-restored artifact is
not a build and a skipped job is not a success.

**Builds**

- [ ] Every component package built for amd64 **and** arm64 by Mori CI from
      `Morii-OS/*` sources, in one run, with run and job IDs recorded. Run 51816851269
      did exactly that — 71 binary packages per architecture, jobs 160220102027 (amd64,
      17:52:41→18:40:11Z) and 160220102040 (arm64, 17:52:43→18:33:01Z), with no
      `Cache restored from key` line in either log. It still cannot be ticked: the
      condition is a release build from `main`, and that chain is unmerged.
- [ ] `Build the released packages` green — not skipped — in every job that has it. It
      was green in exactly one of 20 runs (mori-terminal), which is the proof this
      line cannot be ticked by assumption.
- [ ] The Skia and PDFium fetches succeeded from Mori's own mirror or with recorded
      retries; no build depended on a single fetch that happened to work. Half of this is
      done and half is not: each script now walks two hosts with a retry budget and a
      completeness check (`MORI_SKIA_URLS` = `skia.googlesource.com` then
      `github.com/google/skia`; `MORI_PDFIUM_URLS` = `pdfium.googlesource.com` then
      `github.com/chromium/pdfium`), and both were seen logging a real fetch. Those are
      still Google's and Chromium's own servers: **Mori has no mirror**, so the
      `MORI_*_URLS` override has never pointed anywhere a person operates. The
      `skia-trixie-*` cache keys also show that a framework run fetches with whatever
      `mori-toolkit`'s default branch says, so the hardened script reaches `mori-framework`
      only once `mori-toolkit#3` merges.
- [ ] WebKit built on both architectures. Twice now: run 51814728666, jobs 160187761703
      (arm64, 16:29:53→17:45:35Z) and 160187761726 (amd64, 16:29:51→17:49:37Z), and run
      51816851269, jobs 160220102036 (arm64, 17:52:43→19:06:40Z) and 160220101998 (amd64,
      17:52:41→20:02:35Z) — each after `Cache not found for input keys: webkit-…`, and
      each uploading `webkit-<arch>` (79,490,974 and 82,112,015 bytes).

**Archive**

- [ ] `apt-get install cutefish-desktop` — the metapackage keeps its upstream
      package name, which is a compatibility requirement, not an unfinished rename —
      resolves in a clean trixie chroot from the Mori archive alone, with no upstream
      host in any `.list` or `.sources` file. This has been done against a **CI** archive:
      run 51816851269's `Install amd64` (job 160270205302) and `Install arm64` (job
      160270205318) each started a clean `debian:trixie` container, installed the 27
      packages the index offered — 783 and 776 packages including dependencies — and
      required `dpkg --audit` to print nothing and `apt-get check` to pass. What is left
      is the same thing from the published archive rather than a workflow artifact.
- [ ] `Release` signed; the published fingerprint equals `MORI_FINGERPRINT`;
      `debsig-verify` accepts a package. Nothing today is signed: the CI index has no
      `InRelease` (apt logged `Ign:1 file:/repo trixie-nightly InRelease`), so that run
      took `signed=trusted=yes` rather than `signed-by=/repo/mori.asc` — the branch is at
      `build.yml:531-535` on `mori/test-status`, and the measured run 51816851269 built
      head `2f1fff7`, where the same branch still named the keyring `cutefish.asc`.
      Signature verification is not switched off by anyone: it turns itself on the moment
      Mori has a key, which is §7.2 item 4.
- [ ] Source packages present for every binary published.

**Image**

- [ ] `iso/build.sh` succeeds with `MORI_APT_LINE` set and fails with it unset —
      tested, both directions, on the release commit.
- [ ] Artifact names are `mori-debian-13-*`. A `cutefish-*` name means the wrong
      thing was built, and that has already happened here: dispatched run 51799836088
      produced `cutefish-1.0-nightly-20261225-1429-arm64.iso` from
      `iso/config/archives/cutefish.list`, while its own publish step printed "BUCKET is
      not set; this workflow has nowhere to publish to". That file is an upstream-based
      ISO and is not a Mori release.
- [ ] `ID=mori`, `PRETTY_NAME="Mori OS <version> (<suite>)"` in the installed
      `/etc/os-release`.
- [ ] SHA-256 and detached signature published beside the image.

**Tests**

- [ ] The 2,449 passing tests still pass (2,406 across the twenty rollout runs plus
      `mori-calculator`'s 43), and the two repositories that reported
      `No tests were found!!!` (mori-icon-theme, mori-wallpapers) either have a real
      validation step or are recorded as data-only packages rather than silently
      counting as tested.
- [ ] Framework's tests run in a private `XDG_RUNTIME_DIR`; until then the CI output
      says "compiled, not tested" instead of implying otherwise.

**Legal** — the checklist in [LICENCES.md](LICENCES.md), specifically: wallpaper
credits closed, licences for mori-packaging and mori-webkit chosen by a person, and
libmpv's effective licence recorded from the Debian build rather than assumed.

## 6. Hardware: the part no agent can do

A container cannot boot. Everything in this section needs a person at a machine.

### 6.1 Plymouth, the one claim still unproven

Boot splash rendering is impossible in the cloud: Plymouth needs a kernel-owned
virtual terminal, and the attempt here failed with the recorded log
`/root/work/evidence/plymouthd-no-vt.log`. The theme is unit-tested, rendered,
asset-checked and packaged, and its *appearance on a screen* has never been observed.

- [ ] `plymouth-theme=mori-bloom` selected by `plymouth-set-default-theme --list`
- [ ] splash visible during boot **and** during shutdown, on both amd64 and arm64
- [ ] no silent fallback to text mode; check `plymouth --info` and the kernel command
      line for `quiet splash`
- [ ] the LUKS2 unlock prompt renders the theme (the installer gained LUKS2 support in
      this cycle, and the unlock path is a different Plymouth code path from boot)
- [ ] VT switch away and back leaves the picture intact
- [ ] `mori-plymouth-theme` upgrades a machine that had the upstream theme installed,
      with `Provides/Replaces/Breaks` doing what they claim

### 6.2 GRUB and firmware

- [ ] the `mori` GRUB theme renders on a real firmware menu, on UEFI and on legacy BIOS
- [ ] HiDPI and low-resolution panels both usable; `background.png` is 1920×1080 and
      will scale, not letterbox
- [ ] Secure Boot state recorded, because it changes which shim and kernel the release
      must ship

### 6.3 The session, on a laptop

- [ ] autologin as `mori`, home `/home/mori`, hostname `mori` — the
      `--bootappend-live username=mori hostname=mori` line kept from upstream; verify
      with `hostnamectl` and by logging out and back in through `cutefish-dm`
- [ ] the compositor starts under a Wayland session with the Mori icon theme and
      wallpapers selected
- [ ] suspend and resume with the installer's inhibitor held (the `KeepAwake` test
      covers the D-Bus call, hardware covers the actual sleep)
- [ ] lid switch, external monitor plug/unplug, keyboard layout change during password
      entry — the paths the branding and layout tests fake

## 7. Owner approval items

Nothing in this list is an agent's to do, and none of it is a technical decision —
they are all authority or money.

### 7.1 Immediately, before any of the above

1. **Revoke the three access tokens that were pasted into chat.** They are exposed in
   plaintext in the conversation. None of them was written into any file, workflow,
   commit, pull-request body, log or command argument inside the repositories, and
   the origin URLs that had one embedded were rewritten on all 14 clones — but the
   tokens are still valid until revoked, and one of them can write to this
   organisation.
2. Decide whether **Discussions** stay off. They are off on every repository; enabling
   them anywhere needs an explicit instruction.
3. Decide the **Mori Bloom avatar**: the generated image is specified in
   `docs/IDENTITY.md` in mori-boot-theme and has not been uploaded to the
   organisation, because an org avatar is the organisation's face and is not a change
   to make unasked.

### 7.2 Before the first published artifact

4. Create and hand over the **signing key** (subkey, expiry, revocation certificate
   stored offline). Agents must not generate or hold release keys.
5. Add the **distribution secrets** — R2 account id and keys, signing passphrase — to
   the repository environments. None exist today; that is what makes the publish steps
   inert, and it is a feature until a person removes it deliberately.
6. Approve **enabling the publish path**: set `BUCKET`, set `MORI_DOWNLOAD_BASE`, and
   tick the `publish` input. Until then a release is a set of workflow artifacts that
   expire after seven days, and saying "the ISO exists" means "a file existed in a
   temporary store".
7. Approve **branch protection** on `main` in mori-packaging and mori-os: required
   reviews, required checks, no force-push, no deletion. Agents cannot grant themselves
   these rules and should not be able to.
8. Choose the **licence for mori-packaging and mori-webkit** — the `No licence file`
   part of [LICENCES.md](LICENCES.md) — and write it down in those two repositories.
9. Close the **wallpaper credits** or authorise replacing the set.
10. Approve the **domain** and the public site, in the order given in
    [WEBSITE.md](WEBSITE.md).

### 7.3 Release mechanics

11. Approve the **version/changelog policy** in §3.
12. Tag the release, and sign the tag.
13. Decide **what happens to `upstream` remotes** after release: keep syncing (the
    default, and the honest one) or freeze.

## 8. Known defects worth fixing while there is nothing to ship

- `mori-icon-theme` and `mori-wallpapers` run a CMake test target that contains no
  tests; give them an asset validator, or their CI green means "it configured".
- The fetch scripts have a retry budget, two hosts and a completeness check now
  (`mori-toolkit#3`, `mori-framework#3`), which is what §5's fetch line was asking for.
  Two things remain. `fetch-pdfium.sh`'s `fetch_folder` path — the gitiles API used for
  dependency directories — logs nothing and does not append the serving host to
  `pdfium-deps/hosts`, so provenance there is still weaker than for the tree itself. And
  `build-component.yml` clones `mori-toolkit`'s **default branch** for the fetch scripts,
  so until `mori-toolkit#3` merges, framework runs keep fetching with the old script.
- `mori-calculator`'s test labels are missing a `timing` label the shared recipe
  expects, so its timing report prints nothing.
- The generator for the per-project test list used tabs as IFS fields, which shifted
  columns and produced `E: Unable to locate package
  common/appruntime/session/cutefish-services/tests` in run 51819293601. Fixed with a
  `|`-separated `ci-projects.psv` on heads `86a497e` (mori-core) and `510d8b5`
  (mori-qt-plugins); the lesson is worth keeping — **quote your read delimiters**.
- `.github`'s CI scripts needed `git update-index --chmod=+x` to run by path; any new
  script must be committed with the executable bit, and `artwork/ci-modes.sh` in
  mori-boot-theme is the model for asserting that instead of discovering it.

## 9. Definition of done for Phase 4

Mori OS 1.0 exists when a person who has never seen this organisation can: read what
it is and what it is built on; download one image; verify its SHA-256 and signature
against a published fingerprint; boot it on real hardware and see the Mori Bloom
splash and the Mori GRUB theme; install it to a disk; log in to a session that calls
itself Mori; `apt-get upgrade` from Mori's archive with no upstream host configured;
and find a licence and a photographer for everything the desktop shows them.

Everything before that sentence is a checkbox in §5 or an approval in §7.
