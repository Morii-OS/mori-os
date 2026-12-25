# Local Development on the Mori OS Laptop

The development machine is a laptop running an installed Cutefish OS
(`ID=cutefish`, Debian 13 trixie, nightly packages from
`download.cutefish.org`). Everything below is inside the source workspace, and no
Mori package is installed on it; the only host package the setup added is `gh`,
from Debian's own archive.

## Workspace layout

```
~/Projects/Mori-OS/
  mori-os/          this repository: documentation
  mori-packaging/   Debian packaging for every component
  mori-<component>/ one checkout per component
  <upstream-name>/  symlinks, created by scripts/name-bridge.sh
```

The workspace root is a plain directory, not a repository. `mori-os` is a
sibling of the components rather than the directory that holds them, so the
checkouts never appear inside another repository's status.

`debian/build.sh` resolves `$SOURCES` as the parent of `mori-packaging`, which
is why the components have to be siblings of it.

## Remotes

Every checkout is configured the same way and is verified by an actual fetch:

```
origin    https://github.com/Morii-OS/<mori-name>.git     Mori OS: home
upstream  https://github.com/cutefishos/<upstream-name>.git  Cutefish: fetch only
```

Nine repositories are renamed to a word that is not their upstream name
(`filemanager` to `mori-files`), and the rest simply trade `cutefish-` for
`mori-`, so **every** one of the 23 checkouts a build needs is spelled
differently from the project name in `versions`. The human-readable list is
[REPOSITORY_MAP.md](../REPOSITORY_MAP.md); the machine-readable one that
`build.sh`, `project-source.sh` and `name-bridge.sh` all read is
`mori-packaging/project-map`.

`mori-screenshot` and `mori-documentation` have no `upstream`; they are
README-only placeholders. Never invent code for them.

Verify one checkout:

```shell
git remote -v
git rev-parse origin/main upstream/main   # equal until Mori adds commits
```

## The daily loop

```shell
# 1. See what upstream has that Mori does not
git fetch upstream --tags --prune
git log --oneline main..upstream/main

# 2. Work on a Mori branch, never on main
git switch -c mori/<topic> main

# 3. Build and test (see "Building" below)

# 4. Commit on the branch
git commit -m "..."

# 5. Push and open a pull request, once the credential can write contents
git push -u origin mori/<topic>
gh pr create --repo Morii-OS/<repo> --head mori/<topic> --base main
# gh pr merge is never run here; a human reviews and merges.
```

Integration rules:

- Mori work goes on `mori/*` branches. Leave upstream branch names alone so a
  merge stays obvious.
- Prefer `git merge --ff-only upstream/main`. Use `git cherry-pick` when Mori
  already has commits on top.
- Never `git push --force` to `main`, and never rewrite a commit that came from
  upstream. `git remote rename origin upstream` on a Mori clone is wrong: it
  leaves both remotes pointing at Mori. Use `remote add` or `remote set-url`.
- Never push to `upstream`. Each checkout's `remote.upstream.pushurl` is set to
  an unresolvable host, so a mistaken `git push upstream` fails instead of
  writing:

```shell
git remote -v | grep upstream      # fetch URL real, push URL BLOCKED-no-push-to-upstream.invalid
```

Any value other than that string means the checkout is unguarded; to add it:

```shell
git config remote.upstream.pushurl BLOCKED-no-push-to-upstream.invalid
```

## Building

`docs/building.md` describes the toolchain and the dependency list and is
accurate for Mori apart from the clone URLs. Two things differ in practice.

Sources install into `/usr`, because the session and the compositor find their
programs by `/usr/bin` paths. Nothing here is installed: builds stay in
`mori-packaging/out/`, and `--install` is for the CI container, not this laptop.

Mori renamed several repositories, so a project is not spelled the same in
`versions`, on disk and on GitHub. `mori-packaging/project-map` is where that
pairing is written down, and `build.sh` reads it — no symlink is needed:

```shell
cd ~/Projects/Mori-OS/mori-packaging
./debian/build.sh --map          # every project, its checkout, its commit
./debian/build.sh cutefish-toolkit
```

`build.sh` builds committed `HEAD`, so commit before building. It refuses a
project that is not in `versions`, and it leaves out a project whose sources Mori
does not have — `plymouth-theme` today, explained in
`mori-packaging/debian/plymouth-theme/MISSING.md` — with the reason printed
instead of a failure. `../mori-os/scripts/name-bridge.sh` creates compatibility
symlinks from the old names for anything that still expects them; it reads the
same map, and nothing in the build needs it.

`mori-toolkit` and `mori-framework` fetch pinned third-party trees (Skia and
PDFium) into their working trees before they can be packaged; `build.sh` reads
those from the working tree through their `vendor` files. Both fetch scripts are
single-shot `git clone`s against hosts that reset connections, so a failed fetch
is retried by hand rather than debugged as a build failure.

Neither library's tests run during `dpkg-buildpackage`. `cutefish-framework`'s
`debian/rules` configures `-DBUILD_TESTING=OFF` and overrides `dh_auto_test` to
nothing, because its client tests take well-known D-Bus names and the audio suite
starts its own PipeWire and WirePlumber — which on a machine running this desktop
means competing with the audio session you are using. Run them in a chroot with a
private `XDG_RUNTIME_DIR`, not here. A passing package build is therefore not a
passing test suite for these two.

### Inspecting a build instead of installing it

A Mori package carries the same name as the desktop that is running, so a built
`.deb` is not safe to install here even when it builds. This says what is inside
and what an install would displace, against the live dpkg database:

```shell
~/Projects/Mori-OS/mori-os/scripts/check-deb-contents.sh
```

Locally built packages are versioned `1.0-1`, which is *newer* than the
`1.0~git…-1+ci…` snapshot the desktop was installed from: `~` sorts lowest in a
Debian version. An install therefore upgrades the running component, which is
exactly what not to do. A CI run passes `--snapshot --build`, and gets a version
that sorts the same way the installed one does.

### Build order and known gaps

`dpkg-checkbuilddeps mori-packaging/debian/<project>/debian/control` is the
authoritative dependency check, and it passes for 23 of the 26 projects. Three do
not, for different reasons:

- `mori-terminal` needs `cutefish-ghostty-vt-dev`, which no APT repository
  provides. `mori-packaging` builds it from the pinned upstream release tarball,
  which needs Zig 0.17.1:

  ```shell
  PATH="$(mori-packaging/debian/cutefish-ghostty-vt/fetch-zig.sh ~/Projects/Mori-OS/.build/zig):$PATH" \
    mori-packaging/debian/build.sh cutefish-ghostty-vt
  ```

  `fetch-zig.sh` checks the archive's SHA-256 and its minisign signature, and
  unpacks into the directory you name. Nothing about it touches the system.
- `mori-video-player` needs `libmpv-dev`. `apt-get -s install libmpv-dev` on this
  laptop removes `libjack-jackd2-0` and puts `libjack0` in its place, so it is not
  installed here: the audio stack of the working desktop is worth more than one
  application build. Build it where that swap is free — a `mmdebstrap` chroot or
  the CI container — and record it as blocked rather than installed around.
- `mori-computer-use` needs the Rust toolchain. `rustc` and `cargo` are 19
  packages, 0 removals and 0 upgrades in simulation, so a host install is safe;
  it is deferred because nothing else needs it and a chroot build costs the same
  effort.

## Continuous integration

Three workflows in `mori-packaging`, and two rules hold across all of them.

**Mori CI builds Mori sources.** Every place that needs a repository asks
`debian/project-source.sh`, which answers from `project-map` or refuses. Nothing
falls back to `cutefishos/*` if a name does not resolve: an unresolvable project is a
failed job, and a project with a `debian/<project>/MISSING.md` is reported as a gap and
left out. `PUBLISHED` — the archive a run would otherwise compare against and take
unchanged packages from — is empty, so until a Mori archive exists every run builds
everything from source and says so in the log rather than quietly reading
`download.cutefish.org`.

**Nothing publishes unless asked.** `build.yml` runs on a push to `main` and nightly;
`iso.yml` on `iso/**`; `pages.yml` on `web/**`. All three produce artifacts. A push or
a schedule never uploads to a bucket, never writes the site and never prunes a nightly:
publishing takes a `workflow_dispatch` with `publish: true`, and the step also refuses
if `BUCKET` is unset or the repository unsigned. The bucket variables are empty, so an
accidental dispatch cannot reach Cutefish's archive — which matters most in `iso.yml`,
whose pruning step is `aws s3 sync --delete`.

`build.yml` ends its publish job by starting `package.yml` in a repository named by the
`FOLLOW_UP_REPOSITORY` secret. With no secrets configured it prints that no build
follows and exits; if those secrets are ever set, they must name a Morii-OS repository.

## Authentication

Phase 3 changed the arrangement written down here in Phase 2, so this is the
current state rather than the plan.

This laptop has **no disk encryption** — `/dev/sda2` is plain ext4, no LUKS or
device-mapper target — which is why the credential goes to the session keyring and
not to a file:

- `gh` is logged in as the owner's account with a **fine-grained** personal token
  scoped to the `Morii-OS` organisation. `gh auth status` reports the storage as
  `(keyring)`.
- `gh auth setup-git` registered gh as the git credential helper, so a push
  authenticates through the keyring. No token appears in a remote URL, in
  `.git/config`, in a script, in documentation or in a commit.
- The token is not readable in the keyring file: it is not present as plaintext
  in `~/.local/share/keyrings/login.keyring`, because the Login keyring is
  encrypted with the login password. The tradeoff is the usual one for a desktop
  keyring — while the graphical session is unlocked, anything running as this user
  can ask `org.freedesktop.secrets` for it.

What the issued token can actually do was measured rather than assumed, and it is
**read-only for repository contents**:

```console
$ gh api repos/Morii-OS/mori-packaging --jq .permission
{"admin":true,"maintain":true,"pull":true,"push":true,"triage":true}
$ gh api -X POST repos/Morii-OS/mori-packaging/git/blobs -f content=eHkg
{"message":"Resource not accessible by personal access token"}
$ git push -u origin <branch>
remote: Permission to Morii-OS/mori-packaging.git denied to mockifylab.
```

The `permission` object describes the *account*, not the token; a fine-grained token
also needs the permission ticked. This one has Metadata and Pull requests but not
**Contents: Read and write**, so it can list pull requests, read files and fetch —
it cannot push a branch or open a pull request. Until that is changed on the token,
the work stays in local branches and someone with write access pushes them.

```shell
gh auth status                        # what is configured, not the value
gh auth logout --hostname github.com  # remove it
```

What did not change is what gets pushed. `upstream` remotes carry a blocking
`pushurl`, so a misdirected push fails even with a valid credential:

```shell
git remote -v   # upstream fetch URL real, push URL BLOCKED-no-push-to-upstream.invalid
```

Never `git push --force` a shared branch, never push a commit that came from
upstream unchanged, and never merge a pull request from here — a PR is opened for
the owner to review. `git commit` is safe and reversible; a push is what makes a
mistake visible to other people.

Never `credential.store` on this machine; it writes `~/.git-credentials` as
plaintext. If a raw git command ever needs to authenticate without gh, cache in
memory only:

```shell
git config --global credential.helper 'cache --timeout=3600'
```

A token that passes through a chat message or a command argument is exposed on
sight — revoke it, do not reuse it. Any token in a repository, workflow or
document is a bug to fix, not a convenience to keep; `mori-packaging`, which holds
the signing key question, is the place that matters most.


## Rollback

```shell
rm -rf ~/Projects/Mori-OS                     # the workspace is self-contained
gh auth logout --hostname github.com          # the only credential on this machine
```

Nothing in the build or the inspection edits `/etc`, changes an APT source, or
removes a package. The writes to check, all of them inside the workspace:

```shell
du -sh ~/Projects/Mori-OS/mori-packaging/out          # built packages
du -sh ~/Projects/Mori-OS/mori-toolkit/third_party    # fetched Skia
du -sh ~/Projects/Mori-OS/mori-framework/third_party  # fetched PDFium
du -sh ~/Projects/Mori-OS/.build/zig                  # pinned Zig
```

`third_party/` is in each repository's `.git/info/exclude`, which is local and
never pushed, so a fetch cannot be committed by accident.
