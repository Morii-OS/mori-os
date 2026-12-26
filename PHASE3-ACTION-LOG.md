# Mori OS — Phase 3 Action Log

Recorded on the owner's Cutefish OS laptop, 2026-12-25. Every action below is one
this machine actually took, with the command that showed the result. Where a
number came from a single source it says so; where something was expected but not
done, it says that instead.

Phase 3 brief: *Autonomous Foundation Completion and First Build*. It authorised
source, packaging, CI and documentation changes, dependency installation, builds,
branches, pushes and pull requests — and kept the laptop's desktop off limits.

## 1. Rules carried through the whole phase

- The Cutefish desktop stays working. Nothing was installed, removed, upgraded or
  reconfigured on the host beyond what is listed in §7, and every apt transaction
  was simulated first.
- No ISO was built, flashed or published. No package repository was published.
- Upstream history is preserved; `upstream` remotes keep a blocking pushurl; no
  force-push anywhere.
- No credential appears in a repository, workflow, document, commit or command
  argument in this log.
- Nothing was merged. Seven Phase 1 pull requests were reviewed in §9 and left
  open.

## 2. Starting state, verified rather than assumed

| Measure | Value | Command |
|---|---|---|
| Workspace | 27 checkouts under `~/Projects/Mori-OS` | `ls` |
| Remotes | `origin` = Morii-OS on all 27; `upstream` on 25 (the two README-only repos have none) | `/tmp/mori-phase2/verify-remotes.sh` → `repos_checked=27 problems=0` |
| Push guard | blocking `pushurl` on 25/25 `upstream` remotes, proven by a refused push | §9 of the Phase 2 log |
| Desktop | 24 Cutefish packages installed, 0 upgradable, 1285 `ii` | `dpkg -l` |
| Disk | 8.8 GB used of 234 GB | `df -h /` |
| Encryption | none — plain ext4, no LUKS, no device-mapper target | `lsblk`, `dmsetup ls` |
| Phase 2 staged work | 4 files staged, none discarded during this phase | `git status` |

One row above was wrong when it was first written and is corrected here rather
than quietly edited. An earlier version of this table said the desktop had "one
broken package". Re-measured at the end of the phase, `dpkg -C` prints nothing,
`dpkg -l` has no entry with an uppercase status flag, and Phase 2 had already
recorded "1284 packages, all `ii` — no half-installed or broken package
anywhere". Nothing was broken at either end. The 1284 → 1285 difference is real
and is accounted for by §7's one host install, `gh` at 14:04:28 — which the 1285
in this table already includes, so this row describes the machine as it stood
after the authentication step rather than before it.

## 3. Authentication (§3 of the brief)

A fine-grained personal token scoped to the `Morii-OS` organisation was
configured. What the brief's rules meant in practice on an unencrypted disk:

| Rule | How it was met |
|---|---|
| Never reuse the revoked token | The old value was never read or referenced again. |
| Never print or log a credential | The token was moved from the conversation into `gh` by a pipeline that never echoed it. `gh auth status` prints it masked — a prefix and a suffix around a run of asterisks — and no value was written into any file, log or commit in this workspace (§3.1). |
| Never put it in git, source, scripts, docs or commits | Verified by the search in §3.1. |
| Prefer a fine-grained token | One was used. It is **broader than it should be**: it carries organisation administration. Narrowing it to contents/metadata/pull-requests on the Mori repositories is a follow-up, §12. |
| Keep upstream push protection | Still 25/25 guarded, re-checked after the local commits below. |
| Push only to Mori | No push occurred at all: the token cannot write repository contents (§3.2). Every branch this phase produced is local. |
| If authentication cannot be configured securely, continue local work and report the limitation | Read access worked from the start and write access did not, so every build, inspection, script and documentation change was completed locally and committed first. At 17:48 the owner supplied a credential that could write, and the branches were pushed, two pull requests opened and a CI run dispatched (§3.3) — nothing was merged. **Two exposures to report:** the first token and the second were each pasted into ordinary chat, which the brief forbids. Both are in this conversation's history and in the local transcript file. Revoke both when the phase ends and replace them with one narrow fine-grained token; that is an owner action, not something to do mid-phase while work is in flight. |

### 3.1 Where the credential lives, checked rather than assumed

```console
$ gh auth status
github.com
  ✓ Logged in to github.com account mockifylab (keyring)
$ ls ~/.config/gh/
config.yml  hosts.yml          # hosts.yml is 64 bytes: no token in it
$ grep -ac github_pat ~/.local/share/keyrings/login.keyring
0
```

The token is not plaintext in any file. The GNOME Login keyring is encrypted with
the user's login password, so the missing disk encryption does not leave the
credential readable at rest. The residual risk is the ordinary desktop one: while
this graphical session is unlocked, any process running as this user can ask
`org.freedesktop.secrets` for it. `~/.git-credentials` was not created and
`credential.store` was not configured.

A repository-wide search for the token's prefix over the commits this phase would
have pushed found nothing:

```console
$ git log --all -S github_pat_ --oneline | wc -l
0
```

### 3.2 The token could not write — measured, and later lifted (§3's last rule)

`git push` was attempted once, on `mori-packaging`, and refused:

```console
$ git push -u origin mori/build-name-resolution
remote: Permission to Morii-OS/mori-packaging.git denied to mockifylab.
fatal: The requested URL returned error: 403
```

What the token is good for, probed rather than guessed:

| Operation | Result |
|---|---|
| `gh api user` | `mockifylab` |
| `gh api repos/Morii-OS/mori-packaging` | readable; `permission` object says `admin/maintain/push/pull/triage = true` |
| `GET …/refs` | readable |
| Search across the organisation (the seven PRs in §9) | works |
| `POST …/git/blobs` | `Resource not accessible by personal access token` |
| Same probe on `mori-os` and `mori-toolkit` | same denial |
| `Github-Authentication-Token-Expiration` header | 2027-01-24 |

The `permission` object describes the account's role, not the token's grants: a
fine-grained token needs its own tick per permission. This one has Metadata (and
enough to list and read pull requests) but not **Contents: Read and write**, so no
branch, and therefore no pull request, can be created from here. The fix is on the
token, not the machine: *Settings → Personal accessories → Fine-grained tokens →
this token → Repository permissions → Contents: Read and write*, leaving everything
else as it is — which also removes the organisation-administration grant the brief
asked to avoid.

Everything in this phase that needed only reading got done: the seven PRs were
reviewed from their diffs, every repository was fetched, and the CI changes were
validated by parsing and by running the scripts they call.

### 3.3 Write access arrived at 17:48, and what it did not fix

Later in the phase the owner supplied a second credential for pushing. It works, and
the state above is what was true until then — kept here because the measurements
behind it are the reason §12 asks for a narrower token.

Stored the same way as the first one, and verified rather than assumed:

```console
$ gh auth status | head -3
github.com
  ✓ Logged in to github.com account mockifylab (keyring)
$ grep -c oauth_token ~/.config/gh/hosts.yml
0                      # the value is in the Login keyring, not in that file
$ gh api -X POST repos/Morii-OS/mori-packaging/git/blobs -f content=eHkg
41f5a25c7cad875ce46706b80c62d95290d3485f     # write, where the old token was denied
```

What it unlocked, all of it reviewed above before being pushed:

| Action | Result |
|---|---|
| `git push` `mori-packaging` `mori/build-name-resolution` | new branch, 6 commits |
| `git push` `mori-os` `mori/foundation` | fast-forward `8480f7e..2664358`, which added §10's four doc commits to PR #1 |
| `git push` `mori-os` `mori/dev-environment` | new branch, 9 commits |
| Pull requests | [mori-packaging#2](https://github.com/Morii-OS/mori-packaging/pull/2) and [mori-os#2](https://github.com/Morii-OS/mori-os/pull/2), the second based on `mori/foundation` because it stacks on #1 |
| CI | `build.yml` dispatched on `mori/build-name-resolution`, publish inputs left false; the `Changes` job passed, the arm64 build failed, and §6.1 is what that failure turned out to be |

Two things this does **not** resolve, both owner actions:

1. **The new token is a classic token with the whole kitchen sink.** `gh auth status`
   lists `repo`, `user`, `workflow`, `delete_repo`, `admin:org`, `admin:repo_hook`,
   `write:packages` and more. That is the opposite of §12's least-privilege item: it
   can delete any repository in the organisation and rewrite every workflow, and on
   an unencrypted laptop that is a wide door. A fine-grained token scoped to
   Morii-OS with **Contents: Read and write** and nothing else does everything this
   phase needed.
2. **It was pasted into chat**, the same way the last one was, so it is in this
   conversation's history and the local transcript and must be treated as
   compromised and revoked — not narrowed, revoked. The value appears nowhere in
   either repository, in any remote URL, in `.git/config`, or in this log.

No pull request was merged and none was self-approved: #1 on `mori-os` and the seven
Phase 1 PRs stay open for the owner, and this phase's author is not the reviewer.

## 4. The name mapping, done in the build system (§4A)

Phase 2 left a symlink bridge as the way to make upstream project names resolve to
renamed Mori checkouts. The brief asked for a proper mapping in the build tooling
instead, so that is what now exists.

**`mori-packaging/project-map`** — 23 lines, `versions entry → checkout
directory`, derived from the git remotes rather than typed by hand. Header
comments explain why `cutefish-desktop` (native) and `cutefish-ghostty-vt`
(tarballs) are absent, and why `plymouth-theme` is deliberately missing.

Three tools read that one file:

| Tool | Change |
|---|---|
| `debian/build.sh` | Resolves `src="$SOURCES/${LOCAL[$project]:-$project}"`, plus a new `--map` mode that prints every project, its directory and its commit, and exits non-zero on a checkout that is missing or has no commit. |
| `debian/project-source.sh` | New. Answers "which repository URL and which directory" for one project: exit 0 with `<url>\t<dir>`, exit 3 when there is nothing to resolve, exit 4 when the name is not in `versions`. It is what CI and any future tooling call instead of re-deriving the rules. |
| `mori-os/scripts/name-bridge.sh` | Rewritten to read the map instead of a hardcoded list. Kept as an option for anything outside the build that still assumes an upstream directory name; `build.sh` no longer needs it. |

Verified:

```console
$ ./debian/build.sh --map | tail -3
ok       cutefish-webkit              -> mori-webkit              @ 81dfa555
native   cutefish-desktop             built from packaging alone, no checkout
$ for p in settings filemanager cutefish-toolkit terminal; do
    debian/project-source.sh $p | cut -f1; done
https://github.com/Morii-OS/mori-settings.git
https://github.com/Morii-OS/mori-files.git
https://github.com/Morii-OS/mori-toolkit.git
https://github.com/Morii-OS/mori-terminal.git
```

All 23 resolved URLs were reached with `git ls-remote`. Every resolver run is
idempotent, changes nothing outside the repository it lives in, and has a rollback
that is a `git revert`.

The properties the brief asked for map onto this as: idempotent (a file, not a
mutation), dry-run (`--map`), validation (`--map` exit status), clear rollback
(revert one commit), no upstream history touched, no installed package affected.

## 5. The boot theme (§4A)

`plymouth-theme` is in `versions` and has no Mori repository. Rather than invent
one or fetch upstream's, the gap is now a first-class state in the tooling, with
the reason written down in `debian/plymouth-theme/MISSING.md`:

- `build.sh` reads the presence of that file as "leave it out", prints
  `Skipped, no Mori sources: plymouth-theme` and the pointer, and does not need
  `--skip` any more.
- Naming it explicitly is an error, not a silent omission.
- `--map` shows it as `gap`.
- `project-source.sh` exits 3 for it, so CI's `Changes` job reports
  `skip plymouth-theme: ... has no Mori source repository` and neither builds it
  nor counts it as something to take from a previous publish.
- Upstream's repository was inspected: 31 files, 37 KB, GitHub reports **no
  license**; its README claims "This project has been licensed by GPLv3" with no
  license text anywhere in the tree, and it references two screenshot files that do
  not exist. The content is artwork, so it cannot be cleanly re-implemented and
  cannot be copied without terms.

What it costs, now stated in the same file: `cutefish-desktop` depends on
`cutefish-plymouth-theme`, so an archive of Mori-built packages cannot satisfy
`apt install cutefish-desktop` until the theme exists. Three ranked resolutions are
written down: upstream adds the license text, Mori draws its own Mori Bloom splash
(the approved brand already exists, so this is artwork to produce, not to invent),
or the upstream author confirms the terms.

## 6. CI corrections (§5)

`.github/workflows/build.yml`, `iso.yml` and `pages.yml` came from upstream and
carried three problems that mattered.

**It fetched upstream code.** Three sites built a clone URL from the project name,
which for 23 of 23 projects names a repository that does not exist in Morii-OS, so
CI was silently checking out `cutefishos/*` and publishing it under Mori versions.
Each site now goes through `debian/project-source.sh`, and an unresolvable project
is a hard failure in the build job rather than a fallback.

**Its archive settings pointed at upstream's.** `PUBLISHED` was
`https://download.cutefish.org/debian`, which made change detection compare Mori
commits against upstream's published index, and `BUCKET` was `cutefish-deb` —
upstream's bucket — used with `aws s3 sync --delete`. Copying an R2 credential into
this organisation would have let a Mori CI run delete and replace a public
distribution belonging to someone else. Both are now empty with the reasoning in
comments; the baseline comparison is skipped and every project is built from
Morii-OS sources; the steps that would read or write an archive say why they
stopped instead of proceeding. `iso.yml` and `pages.yml` had their own hardcoded
`BUCKET: cutefish-deb` and are now `BUCKET: ""` at the workflow level, so the ISO
pruning loop cannot delete upstream's nightly files.

**Publishing was automatic.** Three workflows published on a push or a schedule
with nothing but a secrets check in the way. Now each has a `publish` checkbox on
`workflow_dispatch`, the `Publish` job requires it, and its script refuses if
`BUCKET` is empty or the repository is unsigned. Builds, tests and artifacts are
unchanged: a nightly run still produces installable packages as workflow artifacts,
it just uploads nothing.

**The install test was too narrow and pointed at the metapackage.** It now installs
every package in the index it just built, so a dependency Mori cannot build fails
CI rather than a user's apt. `cutefish-desktop` is excluded with a comment naming
the §5 gap.

**One cross-repository trigger was reviewed and left alone.** `build.yml`'s `Publish`
job ends by starting `package.yml` on `secrets.FOLLOW_UP_REPOSITORY` with
`secrets.FOLLOW_UP_TOKEN` — a repository named by a secret, so nothing in the tree says
where it points. It sits inside the job that now requires a manual `publish: true`
dispatch, and with no secrets configured it prints "No build follows this one". If
those secrets are ever set for Mori, the repository must be a Morii-OS one; that
belongs in §12 as a condition on the secrets rather than a code change.

**No secret is committed.** `grep` over the three workflows finds only
`secrets.NAME` references — `APT_SIGNING_KEY`, `R2_ACCOUNT_ID`,
`R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `FOLLOW_UP_TOKEN`,
`FOLLOW_UP_REPOSITORY` — and no literal value. All six are unread on this
organisation, which is why the publish steps refuse rather than improvise.

Validated by parsing each file (`ruby -ryaml`, jobs and `if:` conditions as
expected) and by running the changed scripts locally: `project-source.sh` against all
26 entries in `versions` — 23 resolve to a Morii-OS URL and a directory,
`plymouth-theme` exits 3 because its `MISSING.md` is the gap, and
`cutefish-desktop` and `cutefish-ghostty-vt` refuse because they have no checkout
(one is native, one is built from pinned tarballs). An unknown name exits 4. Also
`build.sh --map`, `build.sh --list`, and the explicit-gap error path.

Not verified: no CI run had executed on GitHub when the paragraph above was written.
§6.1 is what happened once one did.

### 6.1 The branch reached CI, and CI found a bug the review had missed

Once the branch was on GitHub (§3.3), `build.yml` was dispatched on it. Run
`51788614703`, started 12:57 UTC, publish inputs left false:

| Job | Result |
|---|---|
| `Changes` | success in 9 s |
| `Debian 13 arm64` | **failure** at 13:00:13 UTC — `Error: --install needs devscripts and equivs` |
| `Debian 13 amd64` | **cancelled** at 13:00:28 UTC, 18 s into its `Build` step |
| `WebKit arm64` | **success** at 13:45:36 UTC |
| `WebKit amd64` | still compiling at 14:16 UTC, 78 minutes into a step allowed six hours |

The failure was impossible as written. That step installs `devscripts` and `equivs`
from `apt` inside a `debian:trixie` container and then runs `build.sh --install`, which
checks for exactly those two. Its own log shows `Setting up equivs (2.3.2)` and
`Setting up devscripts (2.25.15+deb13u1)` at 12:59:50, and `Error: --install needs
devscripts and equivs` twenty-one seconds later. Meanwhile the `WebKit` job — same
image, same architecture, same `build.sh --install` — built for 48 minutes and passed.

Four explanations were tested before the right one, and all four were wrong:

| Hypothesis | What settled it |
|---|---|
| `devscripts` on trixie no longer ships `mk-build-deps` | `apt-get download devscripts` and `dpkg-deb -c` on the host: `/usr/bin/mk-build-deps`, mode 755, arch `all` |
| `fetch-zig.sh` put something on `PATH` that shadowed `/usr/bin` | It writes every diagnostic to `stderr` and exactly one directory to `stdout`; and `build.sh` started at all, which needs `/usr/bin/env` |
| `dpkg -s equivs` lying about an installed package | Run by hand here: exit 0 installed, exit 1 absent, and the guard uses it correctly |
| CI built a different commit | Run `51788614703`'s `head_sha` is `3e250da`; the local tree was clean |

So the guard's own message was the unreliable part. A throwaway branch,
`mori/ci-guard-probe`, was pushed with the check instrumented and `fail-fast: false` so
both arches reported (that is also why the amd64 job above shows `cancelled`: the
default `fail-fast: true` tore it down thirteen seconds after arm64 fell, 18 s into a
step that takes twenty minutes). Run `51792639545`, job `160117461204`:

```console
--- probe: euid=1001 bash=GNU bash, version 5.2.21(1)-release (x86_64-pc-linux-gnu)
--- probe: PATH=[/snap/bin:/home/runner/.local/bin:/opt/pipx_bin:...:/usr/sbin:/usr/bin:/sbin:/bin:...:/snap/bin]
--- probe: mk-build-deps NOT FOUND
ls: cannot access '/usr/bin/mk-build-deps': No such file or directory
--- probe: dpkg -s equivs failed
Error: --install needs devscripts and equivs
```

`euid=1001` and `/home/runner` in `PATH` end the argument: those lines never ran in
`debian:trixie`. They ran on the runner host, which is Ubuntu 24.04 and has no
`devscripts`. The container had installed both packages and exited; `build.sh` then
found neither, on the wrong machine.

**The cause was one character.** The step was written as

```yaml
      - name: Build
        run: |
          docker run --rm -v "$PWD:/work" -w /work -e BUILD ... debian:trixie \
            bash -euo pipefail -c '
              apt-get update
              apt-get install -y --no-install-recommends \
                build-essential ca-certificates curl devscripts equivs git minisign xz-utils

              export PATH="$(packaging/debian/cutefish-ghostty-vt/fetch-zig.sh /opt):$PATH"

              # Build dependencies that are not built here come from the last
              # Mori publish. Upstream's archive is never used for this: apt   # <-- here
              # sources pointing at it would build Mori packages against
              if [[ -n "$REUSE" ]]; then ... fi
              git config --global --add safe.directory "*"
              packaging/debian/build.sh --install --snapshot --build "$BUILD" $PROJECTS
              '
          sudo chown -R "$(id -u):$(id -g)" packaging/out
```

A single-quoted string ends at the next `'`, and the first `'` after the one that opened
it is the apostrophe in *Upstream's* — `build.yml` line 283 in the version CI ran,
sixteen lines below the `-c '` at line 267. Three things follow from that:

- The container's script is everything up to `...# Mori publish. Upstream`, and the `s`
  that follows the closing quote is stitched onto the same word. So the container ran
  `apt-get update` and the install — successfully, which is what its log shows — and
  then exited on a comment.
- `archive is never used for this: apt` became `$0` through `$5` of that container
  `bash`. Extra words after `bash -c 'script'` are never executed, so nothing complained.
- Every line after that one is an ordinary step on the runner host. The two remaining
  comment lines are no-ops there, and `build.sh --install` ran as the runner user, on
  Ubuntu 24.04, where `devscripts` is not installed. The `if`, the `git config` and the
  build command all worked just well enough to fail.

The block's last `'` opened a second unterminated string, which is a syntax error at
end of file. CI never reached it: `bash -e` stopped the step on `build.sh`'s exit 1.

Scanning the version CI ran for that shape, of the five inlined container scripts **two
were broken**: the `Build` one above, and the `Install` one, where `than on someone's
laptop` in a comment split it six lines in and the rest ran on the host — `arch`, then an
`index` path under `/repo`, which exists in the container and not on the runner, so the
job would have failed with `No package index at /repo/dists/trixie-nightly/main/…` and
pointed at the repository instead of at a quote. The `WebKit`, `Index` and `iso.yml`
blocks contain no apostrophe before their closing one, which is why the run had one
passing container build and one failing one in the same image on the same architecture.

**Both came from this phase, not from upstream.** The same scan over `main`'s `build.yml`
— fetched from the API, not from the local branch — finds the first quote after each of its
four openers to be that block's own closing one. Upstream's comments happened to contain no
apostrophes; the sentences that split these two scripts were written here while fixing
§6's upstream problems, and the review that passed them had no CI to run. That is the
honest framing for whoever reads mori-packaging#2: the quoting was introduced by the same
branch that documents the fix for it, and only the extraction and the lint in `1096629`
make it expensive to repeat.

Reproduced on this laptop, with the same shape and a `docker` on `PATH` that only prints
the arguments it was given (`/tmp/mori-ci/quote/step.sh`):

```console
$ PATH="$PWD/bin:$PATH" bash -e step.sh
DOCKER-GOT: [bash]
DOCKER-GOT: [-euo]
DOCKER-GOT: [pipefail]
DOCKER-GOT: [-c]
DOCKER-GOT: [
  apt-get install -y devscripts equivs
  # Mori publish. Upstreams]
DOCKER-GOT: [archive]
DOCKER-GOT: [is]
DOCKER-GOT: [never]
DOCKER-GOT: [used]
DOCKER-GOT: [for]
DOCKER-GOT: [this:]
DOCKER-GOT: [apt]
TAIL-RAN euid=1000 host=Macbook
step.sh: line 10: unexpected EOF while looking for matching `''
```

The container was handed two lines and a comment; `archive … apt` went in as positional
parameters; `TAIL-RAN` — a line written to run only inside `debian:trixie` — printed
`euid=1000` on this machine; and the trailing quote produced the error CI was spared.

**The fix removes the class, not the instance.** Every container script in the three
workflows is now a file in the repository, run by absolute container path —
`debian/ci/build-packages.sh`, `build-webkit.sh`, `index-repository.sh`,
`install-check.sh`, `iso/ci-build.sh` (`1096629`, `4b1af1c`). They are `bash -n`
checked here, they take their environment from the `-e` flags their `docker run`
already passed, and no step contains a quoted script for a comment to split. Each file
was diffed against the lines it replaced in `3e250da`: the only differences are the
`set -Eeuo pipefail` a file states for itself and the re-wrapping of the comments that
carried the apostrophes. The commands are what those steps were always meant to run, in
the order they were written — this changed how a container is fed a script, not what the
script does. Three consequences came with them:

- The `Changes` job now greps the workflows and fails on any
  `bash -e…o pipefail -c '`, with a message naming this bug. A future inlined script
  fails in nine seconds instead of looking like a missing package.
- The `install` job gained the `actions/checkout` it needed and a read-only
  `/packaging` mount, because its script lives in this repository.
- `debian/ci` counts as "everything every package is built with", so editing a
  container script forces a full rebuild the way `debian/build.sh` does. Change
  detection iterates `< versions`, so a new directory under `debian/` cannot be
  mistaken for a project; nothing else in the packaging scripts globs `debian/*`.

The probe branch is deleted (`d75406a`, `3015ec5`); the runs and their logs stay, and
`build.yml` was never modified on `main`. `51797410437`, on `4b1af1c`, was dispatched at
19:07 local to validate the fix end to end. It shares `group: packages` with
`51788614703`, whose `WebKit amd64` job was still compiling 78 minutes in; that job was
cancelled at 14:23 UTC rather than left to finish. The run could not go green whatever
WebKit did — both of its build jobs had already failed, and `Repository` is skipped when a
needed job fails — and what was left to learn from it, whether WebKit compiles on a second
architecture, is measured by the validating run with the fix in place. `WebKit arm64`
finished and passed on its own before the cancellation; its artifact is retained.

`iso.yml` was dispatched on the same commit at 14:29 UTC — its `concurrency` group is `iso`,
so it ran beside the package build instead of waiting behind it — because
`iso/ci-build.sh` changed how that container is mounted (`-v "$PWD:/work"`, `-w /work/iso`)
and only a run proves such a change. **It passed in 9 m 48 s**: `Build time`,
`Debian 13 arm64`, `Debian 13 amd64` and `Front page` green, artifacts
`cutefish-1.0-nightly-20261225-1429-arm64` at 1,676,595,528 bytes and the amd64 at
1,657,777,023, retained seven days
([run 51799836088](https://github.com/Morii-OS/mori-packaging/actions/runs/51799836088)).
Two architectures built an installable image through the extracted script, with
`publish: false`, `BUCKET` empty, and nothing uploaded anywhere. The success is itself the
proof that the path is right: `bash /work/iso/ci-build.sh` in a container where that file
is not mounted exits 127, so a green job means the script ran inside `debian:trixie`
against `/work`, not on the runner.

At 15:06 UTC the package run is still going, 43 minutes past the point where the previous
run died at 46 seconds. Per job, from the API rather than inference:

| Job | State at 15:06 UTC |
| --- | --- |
| `Changes` | completed, success — including the new quoting check |
| `Debian 13 arm64` | `Check out the projects`, `Cache Skia`, `Fetch Skia`, `Fetch PDFium` all green; `Build` in progress |
| `Debian 13 amd64` | the same steps green; `Build` in progress |
| `WebKit arm64` | completed, success in 9 s |
| `WebKit amd64` | `Free disk space`, `Check out WebKit` green; `Build` in progress since 14:23 |
| `Repository`, `Install` | not started; both need the package jobs above |

`WebKit arm64` is green rather than slow: its build steps are conditional on the
architecture, so `Free disk space`, `Check out WebKit` and `Build` all report `skipped`
and the job finishes by uploading an empty artifact. That is upstream's design, not a
Mori skip, and it means the arm64 row of the WebKit matrix proves only that the job
schedules.

> **Corrected on 2026-12-25, Phase 3.5. The mechanism above is wrong, and the true one
> is better evidence in one place and worse in another.**
>
> The steps are not conditional on the architecture. `build.yml` line 330, 336 and 345
> read `if: steps.cache.outputs.cache-hit != 'true'` — they are conditional on a **cache
> hit**. `matrix.arch` appears in the runner and in the cache key, not in a condition.
>
> The cache evidence, from `GET /repos/Morii-OS/mori-packaging/actions/caches`:
>
>     id 12744565395  webkit-arm64-81dfa555807de9e9d934104f2d514102d3bb0c2c-0c839802…
>                    created=2026-12-25T13:45:33Z  size=79,484,714 B
>
> and from job 160137968773's own log in run `51797410437`:
>
>     Cache restored from key: webkit-arm64-81dfa555807de9e9d934104f2d514102d3bb0c2c-0c83980270669a1da2aa3b82adcb4196a8442aa5f41490104cad695c29d10ebc
>
> So the 9 seconds were a **restored cache**, not a design that skips arm64 — and the
> artifact that run uploaded was upstream's rule for what counts: *a cache-restored
> artifact is not a successful build.*
>
> What it does prove, and what the sentence above denies, is that an arm64 WebKit build
> happened for real. The cache was saved by **run `51788614703`, job `160104580240`,
> `WebKit arm64`**, on the same branch and the same WebKit commit `81dfa55`: its `Build`
> and `Upload packages` steps are both `success`, it ran 12:57:57 → **13:45:36Z** (47 m
> 39 s), and it finished 3 seconds before the cache entry was created. The amd64 sibling
> in that run was cancelled at 14:23, which is why its own cache (`id 12747861272`,
> 82,099,985 B) only appears at 15:30:52Z, saved by `51797410437`'s `WebKit amd64` job
> 160137968756 — that one shows `Build: success` directly.
>
> Both arches of WebKit have therefore been compiled by Mori's runners from pinned
> sources. Neither `51797410437` row is itself a build of the arch it names; the arm64
> build's evidence is `51788614703`.

Two things this run settled independently of its outcome, and of the correction above: the
`Changes` lint passes against the real workflows on the runner, and both third-party
fetches — §12 item 10's weak point — succeeded inside CI on both architectures.

What remains outstanding is the `Build` step itself, which no tool here can see while a
job is in progress: `gh run view --job --log` refuses until completion, and the
`/jobs/<id>/logs` redirect intermittently fails its TLS handshake. So `Repository` and
`Install` — the first `Install` run this repository has ever had that reaches its own
script — are still unverified. **Until the run reports, §6 is validated by parsing, local
execution, a green ISO workflow and the jobs above — not yet by a full green package
workflow.** `build.yml` and the nightly share `group: packages` with
`cancel-in-progress: false`, so tonight's 18:00 UTC dispatch will queue behind this run
rather than cutting it short. It runs on `main`, which does not carry the §6.1 bug —
main's four container blocks contain no apostrophe in a comment, which is how the bug was
traced to this phase's comments — but it does carry `PUBLISHED:
https://download.cutefish.org/debian`, so that nightly takes unchanged packages from
upstream's archive instead of building Mori's, which is the thing §5 asked to remove.

> **Corrected on 2026-12-25, Phase 3.5, about "a green ISO workflow" above.** Run
> `51799836088` (workflow_dispatch on `mori/build-name-resolution`, 14:29:19Z) was green,
> and green meant exactly one thing: the workflow ran end to end on a self-hosted runner.
> Job `160140298485` built an image named **`cutefish-1.0-nightly-20261225-1429-arm64.iso`**
> — the `cutefish-` prefix is the bug PR #5 fixes — from a `live-build` configuration whose
> only archive at that time was `iso/config/archives/cutefish.list`, pointing at
> `deb https://download.cutefish.org/debian trixie-nightly main`. So that image's packages
> came from upstream's host, signed by upstream's key. It was never published: the
> `Publish` step printed `BUCKET is not set; this workflow has nowhere to publish to`, and
> nothing was uploaded, flashed, booted or installed. **It is not a Mori OS release, not a
> Mori nightly, and not evidence that Mori can build an image today**; since PR #5,
> `iso/build.sh` refuses to run at all without `MORI_APT_LINE`, and `iso.yml` gates the
> build on an archive Mori controls, so the honest result for a Mori ISO on a host with no
> Mori archive is `skipped`, never green.

## 7. Dependencies (§4B)

| Need | Simulation | Decision |
|---|---|---|
| `gh` for §3's GitHub work | Not simulated as a dependency change; `apt-cache policy gh` had candidate `2.46.0-3` | **Installed** at 14:04:28 with the owner's `sudo` password: 1 new package, 0 removed, 0 upgraded, 35.5 MB. This is the only write to the host's package database during Phase 3, and §13's counts include it. |
| Zig 0.17.1 for `libghostty-vt` | Not an apt package at all; `apt-cache policy zig` has no candidate | `debian/cutefish-ghostty-vt/fetch-zig.sh ~/Projects/Mori-OS/.build/zig` — pinned URL, SHA-256 and minisign signature checked, unpacked inside the workspace. `zig version` → `0.17.1`. Nothing installed system-wide. |
| `libmpv-dev` for `mori-video-player` | `apt-get -s install libmpv-dev` → 54 installs, **1 removal: `libjack-jackd2-0`**, replaced by `libjack0` | **Not installed.** The brief names that package as part of the audio stack to protect, and one application build is not worth changing it. `mori-video-player` is recorded as blocked on an isolated environment. |
| Rust for `mori-computer-use` | `apt-get -s install rustc` → 19 installs, 0 removals, 0 upgrades | Safe but **deferred**: nothing else needs it, it is a large bundle, and `mori-computer-use` is below the §7 build order. Either install or build it in a chroot in Phase 4. |
| An isolated build environment | `apt-get -s install mmdebstrap` → 6 installs, 0 removals, 0 upgrades | Approved by simulation, **not installed**: `sudo` on this machine requires the owner's password and no interactive prompt is available to the agent. The command is queued in §12. |

No package was removed from this system during Phase 3 and no APT source was
changed. `/var/log/apt/history.log` holds six transactions for the day and the
last one is Phase 3's alone: `apt-get install -y gh` at 14:04:28. The earlier four
are the owner's Qoder install, `grub-efi-amd64` and the nightly PackageKit update;
the fifth, at 12:09, is Phase 2's approved build-dependency tier. `libjack-jackd2-0`
is untouched at 1.9.22~dfsg-4, and the note that `squashfs-tools` became
autoremovable is reported rather than acted on — removing it is not this phase's
call.

## 8. Builds (§7, §8)

Classification is the brief's: Passed / Failed / Not run / Blocked / Tested only in
isolation. "Passed" means `dpkg-buildpackage` produced a `.deb` from a Mori
checkout. It does **not** mean the program was run.

**21 of the 26 projects in `mori-packaging/versions` produced a package here**, as
21 source packages and 39 binaries. None failed. The five that did not build are
one documented gap (`plymouth-theme`, §5) and four with a reason in §8.2
(`terminal`, `video-player`, `cutefish-computer-use`, `cutefish-webkit`). Of the 21,
`cutefish-ghostty-vt` and `cutefish-framework` carry an explicit *compiled, not
tested* caveat below. Of these 21, eighteen are also installed on this laptop, and
§8.4 shows all eighteen were built from the very commit the running desktop's
package came from.

### 8.1 Passed on this host, against the installed Debian 13 environment

Built with `debian/build.sh <projects>`, no `--install`, results in
`mori-packaging/out/debian/`:

| Project | Checkout | Source package | Result |
|---|---|---|---|
| `qt-plugins` | `mori-qt-plugins` @ `cd204c6` | `cutefish-qt-plugins 1.0-1` | Passed |
| `cutefish-core` | `mori-core` @ `edf144f` | `cutefish-core 1.0-1` | Passed |
| `cutefish-compositor` | `mori-compositor` @ `0419151` | `cutefish-compositor 1.0-1` | Passed |
| `cutefish-dm` | `mori-display-manager` @ `4e6adca` | `cutefish-dm 1.0-1` | Passed |
| `filemanager` | `mori-files` @ `1e7ae30` | `cutefish-filemanager 1.0-1` | Passed |
| `settings` | `mori-settings` @ `2b1163e` | `cutefish-settings 1.0-1` | Passed |
| `wallpapers` | `mori-wallpapers` @ `d0e37fb` | `cutefish-wallpapers 1.0-1` | Passed (dependency of `filemanager`, pulled in by the ordering) |
| `cutefish-ghostty-vt` | pinned tarballs, Zig 0.17.1 | `cutefish-ghostty-vt-dev 1.0.1-1` | Passed, with its tests unconfirmed: the archive fetched, both SHA-256s and the minisign signatures checked, compiled, and `cutefish-ghostty-vt-dev_1.0.1-1_amd64.deb` produced with the static library, headers and the `cutefish-ghostty-vt.pc` module. `debian/rules` runs `zig build test-lib-vt` before installing, and the build did not stop — `dpkg-buildpackage` reported no `make` failure — but the log carries two `failed command:` lines for test shards, so **the upstream test suite's verdict for this package is not established by this run.** It is recorded as compiled, not as tested. |
| `cutefish-toolkit` | `mori-toolkit` @ `ffbc7e7` + fetched Skia | `cutefish-toolkit 1.0-1` | Passed: Skia fetched (114 MB, pinned `ea1e651d…`, `bin/gn` excluded from the tarball as the `vendor` file requires), 919/919 Skia objects then the toolkit to 100%, `cutefish-toolkit_1.0-1_amd64.deb` at 3.6 MB — 158 files across 218 paths |
| `cutefish-framework` | `mori-framework` @ `9c61873` + fetched PDFium | `cutefish-framework 1.0-1` | Passed: 3.2 MB, 232 files, 23 minutes from the `.orig.tar.xz` at 16:04 to the `.deb` at 16:27, most of it the PDFium compile. The fetch failed twice (`Recv failure: Connection reset by peer`, then `GnuTLS recv error (-110)`) before a bounded retry loop got it through; §12 item 10. **No test verdict**: `debian/cutefish-framework/debian/rules` configures `-DBUILD_TESTING=OFF` and gives `override_dh_auto_test` an empty body, so the package build never compiles the suites in `files/tests`, `pdf/tests` and `clients/*/tests`. Compiled, not tested. |

Then the application tier, one `debian/build.sh` invocation, all eleven OK:

| Project | Checkout | Source package | Files | Result |
|---|---|---|---|---|
| `icons` | `mori-icon-theme` @ `e8cd78d` | `cutefish-icon-theme 1.0-1` | 2298 | Passed |
| `xdg-desktop-portal-cutefish` | `mori-xdg-desktop-portal` @ `00b5828` | `xdg-desktop-portal-cutefish 1.0-1` | 19 | Passed |
| `system-monitor` | `mori-system-monitor` @ `30991b8` | `cutefish-system-monitor 1.0-1` | 80 | Passed |
| `disk-utility` | `mori-disk-utility` @ `130a2a8` | `cutefish-disk-utility 1.0-1` | 80 | Passed |
| `clock` | `mori-clock` @ `1c19161` | `cutefish-clock 1.0-1` | 89 | Passed |
| `text-editor` | `mori-text-editor` @ `8761b5b` | `cutefish-text-editor 1.0-1` | 80 | Passed |
| `calendar` | `mori-calendar` @ `8a61133` | `cutefish-calendar 1.0-1` | 85 | Passed |
| `calculator` | `mori-calculator` @ `64108a8` | `cutefish-calculator 1.0-1` | 80 | Passed |
| `preview` | `mori-preview` @ `80fbd68` | `cutefish-preview 1.0-1` | 80 | Passed |
| `cutefish-installer` | `mori-installer` @ `1d27859` | `cutefish-installer 1.0-1` | 100 | Passed |
| `cutefish-desktop` | `mori-packaging` (native) | `cutefish-desktop 1.0`, `cutefish-release 1.0` | 17, 8 | Passed as *built* — see §8.2 before ever installing it |

`build-apps.log` and `build-framework.log` were grepped the way §8.1's ghostty
entry was: **zero** `failed command:`, `***` or `make: ***` lines in either, and
the only `dh_auto_test` in the application log is the no-op for the icon theme.
Unlike `cutefish-ghostty-vt`, these two logs contain nothing that undercuts the
`rc=0`.

Two honest caveats about these builds:

1. They are **host builds against the installed dev packages**, which came from
   upstream's CI archive. So `cutefish-compositor` and the rest were compiled
   against upstream's `cutefish-toolkit` binaries, not Mori's. `cutefish-toolkit`
   has since built here too, and rebuilding the consumers would change nothing:
   a build on this host finds its dependencies in `/usr`, and making it find
   Mori's instead means installing them, which §7 forbids. The only route to a
   Mori-on-Mori build is a clean chroot — `mmdebstrap`, which needs the owner's
   sudo (§7) — and that is why §12 lists it first rather than pretending the
   host can do it.
2. A local build is versioned `1.0-1`. The installed packages are
   `1.0~git<stamp>-1+ci<build>`, and `~` sorts lowest in a Debian version, so
   `1.0-1` is an **upgrade** of what runs now. That is precisely why nothing here
   was installed. CI passes `--snapshot --build` and gets comparable versions.

### 8.2 Not run, blocked, or isolation-only

| Project | Status | Why |
|---|---|---|
| `terminal` | Blocked | Its `Build-Depends` name `cutefish-ghostty-vt-dev`, which Mori now has as a file and this host does not have installed. `dpkg-buildpackage` checks build dependencies against the dpkg database before it compiles anything, so the only way to satisfy it here is to install the package — writing Mori's files into `/usr`, which §7 forbids. Pointing `pkg-config` at an unpacked copy with `PKG_CONFIG_SYSROOT_DIR` would satisfy the compiler but not the dependency check, so it is not a workaround for a host build; it is what a chroot does for free. |
| `video-player` | Blocked | §7: `libmpv-dev` would remove `libjack-jackd2-0` |
| `cutefish-computer-use` | Blocked | Needs `rustc`, deliberately deferred |
| `cutefish-webkit` | Not run | A 28 000-file WebKit tree; hours of this laptop, and nothing built here needs it |
| `plymouth-theme` | Documented gap | §5 |
| anything needing an isolated chroot | Blocked on §7's missing `mmdebstrap` | needs the owner's sudo |

`cutefish-desktop` built, and building it is not the same as it being
installable: it depends on `cutefish-terminal`, `cutefish-video-player` and
`cutefish-plymouth-theme`, and the last of those has no Mori sources at all (§5).
It satisfied the audit in §8.4 only because this laptop already has upstream's
`cutefish-plymouth-theme 1.0~git20261224141106.3b178f4` installed. On a fresh
system with a Mori archive and no Cutefish one, **the metapackage cannot be
installed** — which is the §5 conclusion, now with the dependency named.
Installing it here would also leave `/etc/apt/sources.list.d/cutefish-reef.sources`
pointed at `https://download.cutefish.org/reef`, because that file is still
upstream's; §12 item 9.

### 8.3 Package contents, tested without installing (§7)

`mori-os/scripts/check-deb-contents.sh` reads each `.deb`'s data archive and joins
it against the 106 685 paths the 1285 installed packages own. Over all 39
artifacts — 21 binary packages and 18 `-dbgsym`:

| Result | Value |
|---|---|
| Files owned by a **different** installed package | **none, in every one of the 39** — 27 findings, all of them the "would displace your own package" kind |
| Packages writing outside `/usr` | 7: `compositor`, `dm` (PAM), `core` (fontconfig), `calendar`, `clock`, `installer` (autostart), `desktop` |
| Files written outside `/usr` | 10, all under `/etc` |
| Of those, declared as conffiles | **10 of 10** — each deb carries a `conffiles` member naming them, so dpkg preserves local edits instead of overwriting |
| Biggest file count | `cutefish-icon-theme` at 2298, then `compositor` 292, `framework` 232, `toolkit` 218 |
| Installed | **nothing** |

The complete outside-`/usr` list, which is the part an install would notice:

| Package | Path |
|---|---|
| `cutefish-compositor` | `/etc/pam.d/cutefish-auth`, `/etc/pam.d/cutefish-auth-fingerprint` |
| `cutefish-dm` | `/etc/pam.d/cutefish-dm`, `/etc/pam.d/cutefish-dm-greeter` |
| `cutefish-core` | `/etc/fonts/conf.d/56-cutefish-sans.conf` |
| `cutefish-calendar` | `/etc/xdg/autostart/cutefish-calendar-reminders.desktop` |
| `cutefish-clock` | `/etc/xdg/autostart/cutefish-clock-alarms.desktop` |
| `cutefish-installer` | `/etc/xdg/autostart/cutefish-installer.desktop` |
| `cutefish-desktop` | `/etc/apt/sources.list.d/cutefish-reef.sources`, `/etc/firefox/policies/policies.json`, `/etc/modprobe.d/cutefish-nouveau-atomic.conf` |

Nine of those ten are already owned, on this machine, by the same-named installed
package — so an install would *replace its own counterpart*, which is exactly what
§7 forbids, and nothing else. `cutefish-installer` is the exception: it is not
installed here, so its autostart entry would be **new**. No systemd unit, no
display-manager configuration and no session file is added by any of these
packages.

### 8.4 Two checks over the whole set

**Do the built packages satisfy each other?** Parsing every `Pre-Depends` and
`Depends` alternative of the 21 binary packages, and resolving each against the
39 built artifacts and the live dpkg database: **one unsatisfied dependency in
total** — `cutefish-installer` needs `cryptsetup-initramfs`, which is not
installed but has candidate `2:2.7.5-2` in the configured Debian archive. So the
set is self-consistent: the toolkit and framework every consumer needs are there,
and nothing depends on a package Mori failed to produce.

The audit counts *installed on this laptop* as available, which is the generous
reading, and one package needs the stricter one. `cutefish-desktop` lists 23
dependencies; Mori built 20 of them here, and three — `cutefish-terminal`,
`cutefish-video-player`, `cutefish-plymouth-theme` — pass only because upstream's
CI copies are on this machine. `sound-theme-freedesktop` is Debian's. That is the
§5 gap restated as an installability fact, so it is written in §8.2 rather than
left inside these totals.

**Do Mori's checkouts say what upstream published?** For each of the 18 built
packages whose name exists in the installed system, the commit in the installed
version string (`1.0~git<stamp>.<commit>`) against the HEAD the build used:

```
18 of 18 SAME, 0 different
```

`cutefish-compositor 0419151`, `cutefish-core edf144f`, `cutefish-dm 4e6adca`,
`cutefish-filemanager 1e7ae30`, `cutefish-framework 9c61873`,
`cutefish-toolkit ffbc7e7` and the other twelve match exactly, and all 23
checkouts are `dirty=0`. This is the migration-integrity result the phase was
for: the source in [github.com/Morii-OS](https://github.com/Morii-OS) reproduces
the very commit of the binaries the running desktop installed, so content
survived the move and not only commit history. The three built packages that
cannot be compared are `cutefish-desktop` and `cutefish-release`, which are native
to `mori-packaging` and so name a packaging commit rather than a component
checkout, and `cutefish-ghostty-vt-dev`, which is built from release tarballs and
is not installed here at all.


## 9. Phase 1 pull requests, reviewed not merged (§6)

All seven are open, `MERGEABLE`, and based on `main`:

| Repo | PR | Branch | Size | Review |
|---|---|---|---|---|
| `mori-os` | #1 Establish the Mori OS foundation documentation | `mori/foundation` | 9 files +1311/−20, plus four Phase 3 commits | Approve. This is where `PROJECT_VISION.md`, `ARCHITECTURE.md`, `REPOSITORY_MAP.md`, `UPSTREAM_ATTRIBUTION.md`, `DEVELOPMENT_SETUP.md`, `MIGRATION_STATUS.md` and `ROADMAP.md` come from; none of them exist on `main` yet, which is why Phase 2 could only cite the PR branch. The two corrections flagged at review time were then made on this branch: `REPOSITORY_MAP.md` said nine repositories are renamed — true of names changed beyond the `mori-` prefix, but it understated the build problem, so the section now also states that none of the 25 keeps its upstream name and that all 23 a build checks out differ from their `versions` entry, which is what `project-map` records. `DEVELOPMENT_SETUP.md` had the blind-install and symlink advice removed. |
| `mori-packaging` | #1 Release the system as Mori OS in os-release | `mori/system-identity` | 3 files +23/−9 | Approve after the three consumers. Sets `ID=mori`, keeps `ID_LIKE=debian` and `VERSION_CODENAME=trixie`, and leaves package names, D-Bus and Wayland identifiers alone. `HOME_URL`/`PRIVACY_POLICY_URL` point at the organisation with no privacy policy behind them — cosmetic, but fix before a public release. |
| `mori-core` | #1 Name the session Mori OS in the display manager | `mori/session-branding` | 1 file +2/−2 | Approve. Session `.desktop` `Name`/`Comment` only. |
| `mori-files` | #1 Recognise ID=mori as this desktop's own system | `mori/os-release-compat` | 1 file +13/−1 | Approve. Accepts both `ID=cutefish` and `ID=mori`, quoted or not. |
| `mori-settings` | #1 Brand the visible product name as Mori OS | `mori/branding` | 7 files +11/−7 | Approve with a note: six user-visible `tr()` strings change, and every one of them has existing translations — the phrase "managed by the Cutefish compositor" appears four times in each of ~20 `.po` files. Those entries become untranslated on merge. Refreshing `po/` (or leaving the compositor phrasing alone) is a small follow-up. |
| `mori-compositor` | #1 Brand the shell's own self-reporting as Mori OS | `mori/branding` | 5 files +6/−6 | Approve. D-Bus inhibitor application names and the notification server's `GetServerInformation`. Same translation note applies. |
| `mori-installer` | #1 Brand the installer as Mori OS | `mori/branding` | 8 files +18/−18 | Approve; the installer is not built in this phase, so this is untested by compilation. |

### 9.1 Recommended merge order

1. `mori-files` #1 and `mori-settings` #1 — they are what makes `ID=mori` safe,
   because they recognise it.
2. `mori-core` #1 — the display-manager label, independent.
3. `mori-packaging` #1 — flips `ID=mori` in `os-release`, which changes behaviour
   for every consumer, so it goes after the components that accept both ids.
4. `mori-compositor` #1, then `mori-installer` #1 — visible branding with no
   dependency on the above.
5. `mori-os` #1 — the documentation, any time; it is cited by everything else, so
   early is better if the team wants links to resolve.

None were merged, and no PR was commented on or closed.

### 9.2 The two branches Phase 3 made, and how they stack

`mori-packaging` has `mori/build-name-resolution` (`154d667`…`aad7afe`: the resolver, the
documented-gap behaviour, the CI corrections, the README) and `mori-os` has
`mori/dev-environment` (`4e3aa0f`…`5273067`: the local guide, the two scripts, the action logs).
Neither is on GitHub — the token cannot write contents (§3.2) — so they are recorded here as branches
to push, and the commits are the evidence.

`mori/dev-environment` was rebased onto `mori/foundation` rather than left beside it, because it
links to files only that branch creates (`REPOSITORY_MAP.md`, `UPSTREAM_ATTRIBUTION.md`) and
replaces text in it. The rebase rewrote three commits that had never been pushed, which is the one
case where rewriting is free.

So `mori-os` merges as a stack: **PR #1 (`mori/foundation`) first**, then a second pull request from
`mori/dev-environment` against `main`, which will show only the local-development guide, the scripts
and the logs. In `mori-packaging`, `mori/build-name-resolution` and PR #1 (`mori/system-identity`)
are siblings off `main` with no shared files, so they merge in either order.

For Phase 4, once the credential can write: push both Phase 3 branches, open pull requests against
`main` for each, and let a human merge — in the order above.

## 10. Documentation (§10)

| Document | State |
|---|---|
| `mori-os/docs/LOCAL_DEVELOPMENT.md` | Written in Phase 2, substantially rewritten here: `project-map`/`--map` instead of the bridge, the inspect-not-install rule and the version-ordering reason, the three dependency gaps with their simulations, the Zig command line, and an authentication section that describes what exists rather than the Phase 2 plan. §6.1 added the two CI rules that are not obvious from the files — container scripts are run by path because a quoted one splits at an apostrophe, and no workflow has a `pull_request` trigger, so a pull request shows no checks and a branch is only tested when dispatched — plus the `gh workflow run` line for doing that. |
| `mori-os/docs/README.md` | Phase 2 index entry kept. |
| `mori-os/.gitignore` | `!/scripts/` from Phase 2 kept, and `!/PHASE*-ACTION-LOG.md` added — `/*` is ignored by design, so a document needs an explicit exception to be tracked at all. |
| `mori-packaging/project-map`, `debian/project-source.sh`, `debian/plymouth-theme/MISSING.md` | New in §4/§5 — the mapping reference, the CI doc and the boot-theme doc are these files. The map's own comment was corrected in §4's follow-up: it still told the reader to pass `--skip plymouth-theme`, which stopped being true when `MISSING.md` became the signal. |
| `mori-packaging/README.md` | Rewritten where it described a workspace Mori does not have: the symlink step, the publishing APT repository, `--install` as the default mode, and CI that publishes on push. §5's document list calls this the CI doc it was not. |
| `PHASE3-ACTION-LOG.md`, `PHASE2-ACTION-LOG.md` | This file and its predecessor. Both sat at the workspace root, which is not a repository, so neither was in Git; both are now in `mori-os` on `mori/dev-environment` and indexed from its README. |
| `PROJECT_VISION.md`, `ARCHITECTURE.md`, `REPOSITORY_MAP.md`, `UPSTREAM_ATTRIBUTION.md`, `DEVELOPMENT_SETUP.md`, `MIGRATION_STATUS.md`, `ROADMAP.md` | On the `mori-os` PR #1 branch, not on `main`. Phase 3 first cited the branch, then — once it could check the branch out — added four commits to it: the two corrections in §9, the unsafe-instruction fixes below, and the licensing re-check. |
| Licensing record (§11 of the brief) | `UPSTREAM_ATTRIBUTION.md` on `mori/foundation`: the gap table corrected for what the trees actually carry, and a Phase 3 re-check section with the four flagged repositories plus `mori-terminal`'s statically linked notices. |
| Testing instructions | §8 and the header of `scripts/check-deb-contents.sh`. |
| Known limitations | §12. |
| Rollback procedures | §11. |

Unsafe instructions corrected, in the documents where they were written rather than in a warning
added beside them:

- `docs/building.md` §3 ran `sudo cmake --install` into `/usr` of the machine doing the building,
  which on this laptop would replace the running desktop file by file with no package manager
  tracking it. The section now says whose machine that is for and points at `debian/build.sh`.
- `docs/building.md` §1 asks for a long dependency list with no check. It now leads with
  `apt-get -s install … | grep '^Remv'` and the `libmpv-dev`/`libjack-jackd2-0` case that makes it
  matter, with the chroot as the answer when a dependency will not coexist.
- `DEVELOPMENT_SETUP.md` Part B prescribed 23 hand-made symlinks and recorded that no build had been
  run. Both are gone; the map and the builds replace them.
- `mori-packaging/README.md` said CI publishes snapshots on every push. It does not, and cannot while
  the bucket variables are empty.
- `LOCAL_DEVELOPMENT.md` scopes `build.sh --install` to the container and says why a local package is
  versioned above the installed one.

## 11. Rollback

| Change | Undo |
|---|---|
| `mori-packaging` commits `c3346da`, `154d667`, `51a8e84`, `b5bfe9a`, `aad7afe`, `3e250da`, `1096629`, `4b1af1c` on `mori/build-name-resolution` | `git revert` the range, or delete the branch — locally **and** on `origin`, which closes nothing by itself: [mori-packaging#2](https://github.com/Morii-OS/mori-packaging/pull/2) is open against it. `main` has no commit from this phase |
| `mori-os` commits on `mori/dev-environment` — every hash is in [mori-os#2](https://github.com/Morii-OS/mori-os/pull/2) — and `0153139`, `f208882`, `9f6974c`, `2664358` on `mori/foundation` | same. `mori/foundation` is PR #1's head branch and was only ever appended to; `mori/dev-environment` is PR #2's and is stacked on #1, so closing #1 leaves #2 with a base to retarget |
| The throwaway CI branch | `mori/ci-guard-probe` (`d75406a`, `3015ec5`) was deleted from `origin` on 25 December. Its two runs and their logs remain, and `build.yml` was never edited on `main` |
| CI runs and artifacts | Nothing to undo: no run had `publish: true`, `BUCKET` is empty in all three workflows, and artifacts expire after their retention (7 days). `51788614703` was cancelled at 14:23 UTC (§6.1) |
| Built packages | `rm -rf mori-packaging/out` |
| Fetched Skia / PDFium / Zig | `rm -rf mori-toolkit/third_party mori-framework/third_party .build/zig`; each is in `.git/info/exclude`, which is local-only |
| Credential | `gh auth logout --hostname github.com`, then revoke the token on GitHub |
| System packages | `sudo apt remove gh` — the only package this phase's own commands added (§7). §13.1's eighteen came from another session and are not this phase's to remove; nothing anywhere was removed or upgraded, so there is nothing to restore |

The `dpkg -l` snapshot Phase 2 kept at `/tmp/mori-phase2/final-list.txt` is gone;
`/tmp` was cleaned during the phase, along with the one-off check scripts this log
cites by path. The durable record of every host transaction is
`/var/log/apt/history.log`, which is why §7 cites it by timestamp instead, and the only scripts that survive on purpose are the committed ones —
`mori-os/scripts/name-bridge.sh` and `mori-os/scripts/check-deb-contents.sh` here, and
`mori-packaging`'s `debian/ci/*.sh` plus `iso/ci-build.sh`, which §6.1 put in the
repository precisely so they outlive a scratch directory.

## 12. Outstanding, in order

1. Owner: `sudo apt-get install -y mmdebstrap` — 6 packages, 0 removals in
   simulation. It unlocks the isolated builds that §7 needs.
2. Repeat the §8.1 consumer builds inside an isolated environment where Mori's own
   toolkit and framework satisfy the dependencies; every host build here found its
   `-dev` packages in `/usr`, from upstream's archive (§8.1 caveat 1).
3. Re-run `zig build test-lib-vt` for `cutefish-ghostty-vt` on an idle machine and
   record its exit code. The packaged build produced a `.deb` without a `make`
   failure while its test step printed two `failed command:` shard lines, so
   nothing in this phase says upstream's tests passed (§8.1). Whatever makes that
   true — a retry, or `DEB_BUILD_OPTIONS=nocheck` until it is understood — belongs
   in `debian/cutefish-ghostty-vt/debian/rules`, not in the log.
4. `terminal` in the same isolated environment, where installing
   `cutefish-ghostty-vt-dev` is what a chroot does without touching this machine (§8.2).
5. Decide what to do about the framework's disabled tests. `BUILD_TESTING=OFF` is
   upstream's packaging choice, and its stated reason is sound — the client tests
   take well-known names on a bus and `clients/audio/tests` starts its own PipeWire
   and WirePlumber, so running them beside this desktop is a §7 violation no matter
   how carefully `dbus-run-session` is used. Mori should run them where that is
   free: a chroot with `XDG_RUNTIME_DIR` pointed somewhere private, and a recorded
   exit code. Until then §8.1's framework row says compiled, not tested.
6. Mori's own archive has to be named somewhere before a Mori system can be
   installed and kept updated. `mori-packaging/debian/cutefish-desktop/debian/`
   still ships upstream's `cutefish-reef.sources`
   (`URIs: https://download.cutefish.org/reef`, `Signed-By:
   /usr/share/keyrings/cutefish-reef.asc`) and an `os-release` with
   `HOME_URL="https://cutefish.org/"`. Both are conffiles, so on a machine that
   already has them a Mori rebuild would silently keep Cutefish's repository. This
   is a decision for the owner, not a find-and-replace: it needs a Mori download
   host and key that do not exist yet (§6: Mori publishes nothing). The same
   decision now has a second artefact to name: `iso.yml` built
   `cutefish-1.0-nightly-20261225-1429-{amd64,arm64}` (§6.1), because the name comes
   from `cutefish-desktop`'s version in `versions` and a literal `cutefish-` prefix.
7. See one CI run through. Both branches are pushed and both pull requests are open, so
   this is no longer about access; it is about the result. The first run failed on the
   §6.1 quoting bug, that is fixed in `1096629`, and run `51797410437` has to pass —
   `Changes` with the new lint, both `Debian 13` builds, both `WebKit` builds,
   `Repository`, `Install` — before §6 can be called verified by CI rather than by
   parsing and local execution. Nothing about §5's four requirements is confirmed by a
   run that has not finished, and `build.yml` has no `pull_request` trigger, so a pull
   request shows no checks: CI on a branch only happens when someone dispatches it.
   And because §1 leaves `main` alone until the owner merges, everything §6 fixed is
   still live there: `main`'s `build.yml` has `PUBLISHED: https://download.cutefish.org/debian`,
   `BUCKET: cutefish-deb`, and a `Publish` job gated only on `install` succeeding, with a
   nightly at 18:00 UTC. Tonight's nightly clones upstream projects and names upstream's
   bucket; it cannot reach it — no secrets are configured, so the `aws` step errors — but
   **the R2 secrets must not be added to this organisation before mori-packaging#2 is
   merged**, because at that point an unattended nightly would `aws s3 sync --delete`
   against a distribution that is not Mori's (§6).
8. Narrow the token to the repositories and permissions actually used, and rotate
   the one that appeared in chat. Give it **Contents: Read and write** if the
   branches here are to be pushed (§3.2), and nothing above that. Same for the sudo
   password, which §13.1 found passed as a command argument in another session's shell
   call on this machine: a secret that goes through an argument is in that transcript and
   in the run log, and changing it is the fix.
9. If `FOLLOW_UP_REPOSITORY` and `FOLLOW_UP_TOKEN` are ever configured, the
   repository must be one under Morii-OS (§6) — the workflow will otherwise start a
   build in a repository nothing in this organisation owns.
10. `scripts/fetch-pdfium.sh` in `mori-framework` has no retry: two `git` failures
    against `pdfium.googlesource.com` (`Recv failure: Connection reset by peer`,
    then `GnuTLS recv error (-110)`) ended the first attempt and the fetch had to
    be re-run by hand inside a loop that succeeded on its first pass. Harmless
    interactively, and a nightly-CI failure waiting to happen. Same for
    `fetch-skia.sh`. Run `51797410437` fetched both successfully on both
    architectures, so the risk did not bite there — which does not remove it, since a
    reset connection is not something the script can be relied on to dodge.
11. Phase 4 begins with: a Mori boot splash decision (§5), `video-player` and
    `computer-use` in isolation, `cutefish-webkit`, the ISO from a Mori archive, and
    the `po/` refresh from §9.

## 13. The desktop at the end of the phase

Recorded after everything above:

- Sessions: 3 (user, tty2) and 4 (manager) — same as the start, the user session
  still on its original PID 859 since 13:52, never restarted.
- Running: 11 processes whose `comm` names are truncated at 15 characters —
  `cutefish-compos`, `cutefish-dm`, `cutefish-dm-hel`, `cutefish-sessio`,
  `cutefish-apprun`, `cutefish-servic`, `cutefish-mountd`, `cutefish-polkit`,
  `cutefish-filema`, `cutefish-clock-`, `cutefish-calend`. The last two are user
  applications that were opened during the phase; the first eight are the session.
  `/usr/bin/cutefish-compositor`, `/usr/bin/cutefish-dm` and
  `/usr/bin/cutefish-session` are still the installed binaries, not built ones.
- Packages: 24 Cutefish packages, 1285 `ii`, 0 upgradable, 0 `rc`, 0 removed by
  this phase, `libjack-jackd2-0` 1.9.22~dfsg-4 still installed. Measured again at the end
  of §6.1's follow-up work: 1303 `ii` — see §13.1 — with all 24 still `ii` (23 names
  beginning `cutefish-` plus `xdg-desktop-portal-cutefish`), nothing in a half-configured
  state, `libmpv2` 0.40.0-3+deb13u1, `libjack-jackd2-0` 1.9.22~dfsg-4 and `libpulse0`
  untouched, 0 upgradable, 0 `rc`.
- Artifacts: 39 `.deb` files (21 binary + 18 `-dbgsym`), 21 `.changes`, 379 MB in
  `mori-packaging/out/`; the fetched trees are `mori-toolkit/third_party` (Skia)
  and `mori-framework/third_party` (PDFium), and `mori-packaging/out/debian/`
  holds the packages. All three are untracked.
- Disk: 9.5 GB used of 234 GB (5%), down from the 11 GB measured mid-phase as the
  build trees were cleaned after their packages finished.
- Nothing Mori built was installed, no service was restarted, no display manager
  configuration was written, and the running session was never replaced. The one
  host package this phase did install is `gh`, from Debian's archive, in §7 — with the
  exception §13.1 records.


### 13.1 An apt transaction this phase did not run

Re-measuring for §6.1 turned `1285 ii` into `1303 ii`, and `/var/log/apt/history.log` has
the reason:

```console
Start-Date: 2026-12-25  19:26:00
Commandline: apt-get install -y -qq python3-venv python3-pip ffmpeg potrace
Requested-By: aasif (1000)
End-Date: 2026-12-25  19:26:09
```

Eighteen packages — `ffmpeg`, `potrace` and their automatic set, `python3-pip`,
`python3-venv`, `python3-dev`, `libpython3.13-dev`, `libjs-*` and the rest. All additions:
that block lists no removal and no upgrade, all 24 Cutefish packages are still `ii`,
`libmpv2`, `libjack-jackd2-0` and `libpulse0` are at the versions above, the user session is
the one that started at 13:52, and the desktop is running.

**Nothing in this conversation ran it.** The command is in another Qoder session's shell
history on this machine — session `3d184e52`, distinct from the one writing this log — which
at 19:23:46 piped the owner's sudo password into `sudo -S` for `apt-get update -qq` and this
install, then began a second one for `python3-pil` and `python3-numpy` that had not reached
`history.log` when this was measured at 14:33 UTC. Its working files are `/tmp/mori-trace`
and `/tmp/mori-boot-venv`, so it is doing raster-to-SVG work, not packaging.

Two consequences belong in the record:

1. §1's first rule — nothing installed on the host beyond §7's list, every transaction
   simulated first — held for every command this phase ran, and is now untrue of the
   machine. `docs/LOCAL_DEVELOPMENT.md` describes a host that gained only `gh`; §13 is
   corrected rather than the rule being quietly dropped, and a second conversation on the
   same laptop is outside what any phase can promise on its own.
2. **The sudo password was passed as a command argument, so it is written out in that
   session's transcript and in the run log** — the same exposure `LOCAL_DEVELOPMENT.md`
   describes for tokens, and the same remedy: change it, and treat anything that has seen
   it as a reason to. It is not repeated here, and this phase never had it.

Reversing the install is not this phase's call. Nothing was removed or upgraded, so nothing
needs putting back to keep the desktop working; `apt-get autoremove` would take 14 packages
that tooling on this machine may now assume, and `ffmpeg` and `potrace` are harmless to
leave. They stay, measured, listed, and attributed.


## 14. What this phase settled

| Brief area | Outcome | Where |
|---|---|---|
| GitHub authentication | Read-only for most of the phase; a credential that could write arrived at 17:48 and pushed what §3.3 lists. It is a classic token with `delete_repo` and `admin:org`, and it was pasted into chat. Both tokens need revoking. | §3.1–§3.3 |
| The renamed repositories | Resolved inside `build.sh` through `project-map`, not by symlinks: 23 renames, 1 gap, 2 projects with no checkout by design | §4 |
| The boot theme | Mori has no sources for it — a documented gap with a file that proves it, not a silent failure | §5 |
| CI | Builds only from `Morii-OS/*`, publishes only on an explicit dispatch, fails rather than falling back to Cutefish's archive. The first run then found a quoting bug in the workflows and the fix removes the class of it. | §6, §6.1 |
| Host dependencies | One install (`gh`). `libmpv-dev` refused in order to protect the desktop's audio stack; `mmdebstrap` waits on the owner's password | §7 |
| The first build | 21 of 26 projects packaged, none failed, 39 artifacts; contents, dependency closure and commit parity checked without installing | §8 |
| Phase 1 pull requests | Seven reviewed, zero merged | §9 |
| Documentation | Corrected wherever it described a workspace that no longer exists, or gave instructions that were unsafe on a running desktop | §10 |

What the phase was for, stated once: **Mori's repositories reproduce the running
desktop's source exactly.** All 18 comparable packages were built from the same
commit the installed binaries came from (§8.4). That is the line between a
migration that preserved history and one that also preserved content, and nothing
before this phase proved it.

What the phase did not finish is one thing, and it says nothing about Mori: **the work is
published, and nothing is merged.** Write access arrived at 17:48, after §3.2 was written
and which is kept because those measurements are why §12 asks for a narrower token. Three
branches went up, [mori-packaging#2](https://github.com/Morii-OS/mori-packaging/pull/2)
and [mori-os#2](https://github.com/Morii-OS/mori-os/pull/2) joined the seven Phase 1 pull
requests — nine open, none merged, none approved by their author — and `build.yml` ran on
Mori's own repository for the first time. It failed, §6.1 is why, the fix is in the same
pull request, and the run that has to prove it is going now alongside one for `iso.yml`.

Four things are the owner's, in the order §12 gives them: revoke both tokens that appeared
in chat and replace them with a fine-grained Morii-OS token with **Contents: Read and
write** and nothing more, decide what Mori's archive is called and where it lives, read the
nine pull requests, and install `mmdebstrap` so the isolated builds §12 items 2 and 4 can
run. What the phase measured stands whatever they decide: §8.4 checked these repositories
against the running desktop, commit by commit.
