# Local Development on the Mori OS Laptop

The development machine is a laptop running an installed Cutefish OS
(`ID=cutefish`, Debian 13 trixie, nightly packages from
`download.cutefish.org`). Everything below is inside the source workspace;
none of it changes which packages the running system installs.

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

Nine repositories are renamed in the move, so `upstream` does not always match
the directory name. The authoritative list is
[REPOSITORY_MAP.md](../REPOSITORY_MAP.md); the machine-readable copy used by
tooling is `scripts/name-bridge.sh`.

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

# 4. Commit on the branch; the owner pushes to Mori (see Authentication)
git commit -m "..."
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
accurate for Mori apart from the clone URLs. Two things differ in practice:

- Sources install into `/usr`, because the session and the compositor find
  their programs by `/usr/bin` paths. Do not use `--install` or
  `sudo cmake --install` on this laptop until you accept that Mori builds
  overwrite the packaged Cutefish files. Keep builds to `out/` until then.
- `debian/build.sh` takes the **upstream** project names from `versions`, and
  looks each one up as a sibling checkout. The Mori directories are renamed,
  so the name bridge has to exist first:

```shell
~/Projects/Mori-OS/mori-os/scripts/name-bridge.sh          # create
~/Projects/Mori-OS/mori-os/scripts/name-bridge.sh --remove # undo
```

Then a package build, inspected but not installed:

```shell
cd ~/Projects/Mori-OS
mori-packaging/debian/build.sh cutefish-toolkit     # builds committed HEAD
ls -l mori-packaging/out/debian/
```

`build.sh` builds committed `HEAD`, so commit before building. It refuses a
project that is not in `versions`. `plymouth-theme` is in `versions` but has no
Mori repository yet, so a whole-set build needs `--skip plymouth-theme`.

`mori-toolkit` and `mori-framework` fetch pinned third-party trees (Skia and
PDFium) into their working trees before they can be packaged; `build.sh` reads
those from the working tree through their `vendor` files.

### Build order and known gaps

`dpkg-checkbuilddeps mori-packaging/debian/<project>/debian/control` is the
authoritative dependency check, and it passes for 23 of the 26 projects. Three
do not, for different reasons:

- `mori-terminal` needs `cutefish-ghostty-vt-dev`, which no APT repository
  provides — `mori-packaging` builds it. Install that package once before the
  first terminal build, otherwise every later one fails the same way.
- `mori-video-player` needs `libmpv-dev`. On this laptop installing it replaces
  `libjack-jackd2-0` with `libjack0`. That is benign — `libjack0` provides
  `libjack-0.125` — but it touches the audio stack of a working desktop, so it
  is a deliberate decision rather than a dependency to sweep in.
- `mori-computer-use` needs the Rust toolchain, which is a separate install
  entirely and nothing else here requires.

`libghostty-vt` itself is built with Zig, which Debian trixie does not package.
Use the released tarball pin in `mori-packaging` instead of rebuilding it.

## Authentication

This laptop has **no disk encryption** — `/dev/sda2` is plain ext4, no LUKS or device-mapper
target. That decides the model here: any credential written to a file sits in plaintext for anyone
with the machine. So **no credential is installed on this laptop at all**, and the split of work is:

- The agent clones, fetches, branches, builds and **commits**. It never authenticates.
- The owner pushes, from a terminal on this machine, after reading the diff.

The Mori repositories are public, so fetching upstream and origin needs no credential either.

```shell
cd ~/Projects/Mori-OS/<repo>
git log --oneline origin/main..HEAD        # what would go
git diff origin/main..HEAD --stat
git push -u origin <branch>                # owner runs this, never the agent
```

A push from this laptop still has to authenticate *somehow*; what is avoided is a credential the
agent can use or that outlives the command in a file. With no helper configured git prompts each time
and stores nothing, which is the intent. If that becomes tedious, cache in memory only:

```shell
git config --global credential.helper 'cache --timeout=3600'
```

Never `credential.store` here — it writes `~/.git-credentials` as plaintext on an unencrypted disk.

Never `git push --force` a shared branch, and never push a commit that came from upstream unchanged.
The `upstream` remotes carry a blocking `pushurl` as a second belt, so a misdirected push fails even
with valid credentials.

### If an agent-side push is ever wanted

Prefer a passphrase-protected SSH key over any token: the private key is encrypted at rest, so the
missing disk encryption stops mattering, and an agent socket is already running at
`/run/user/1000/openssh_agent`. Add the public key as a per-repository deploy key rather than
account-wide to keep the blast radius small. Then keep the HTTPS remotes documented above and rewrite
locally, reversibly:

```shell
git config --global url."git@github.com:".insteadOf "https://github.com/"
git config --global --unset url."git@github.com:".insteadOf   # undo
```

A fine-grained token (owner `Morii-OS`, Contents read/write, no administration, short expiry) is the
fallback, not the first choice: `gh` stores it in `~/.config/gh/hosts.yml`, unencrypted.
`gh` 2.46.0 is in Debian trixie main if it is ever wanted.

Never put a token in a repository, a workflow, a document, or a commit — including in
`mori-packaging`, where the temptation to stash a signing key is strongest. Any token that passes
through a chat message or a command argument is compromised on sight; revoke it rather than reusing
it.

## Rollback

```shell
rm -rf ~/Projects/Mori-OS        # the whole workspace is self-contained
```

No step above edits `/etc`, changes an APT source, or removes a package.
