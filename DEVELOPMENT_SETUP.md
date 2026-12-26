# Mori OS Development Setup

How to work on Mori OS, in the two places that matter: the cloud workspace where the migration was
done, and the laptop that will become the development environment.

## First, the honest boundary

**The migration was performed in a Qoder cloud workspace with its own filesystem. It did not touch
your installed operating system.** No package was installed, no APT source was changed, no file under
`/etc`, `/usr` or `/var` on your laptop was read or written. There is no access path from this
workspace to your machine.

The commands in [Part C](#part-c--the-laptop-exact-reversible-procedure) below are prepared for you to
run when you choose. They are all reversible and none of them is destructive.

The second distinction that matters:

> **A Git remote is not a package source.** Pointing a checkout at
> `github.com/Morii-OS` changes where *source* comes from. It does not change which `.deb` files your
> system installs. Installed packages come from an APT repository — today
> `https://download.cutefish.org/debian trixie-nightly` — and that will keep supplying Cutefish-named
> packages until Mori builds and publishes its own. GitHub repositories are not APT repositories.

So there are three separate layers, and each has to be migrated on its own schedule:

| Layer | Today | Mori target |
|---|---|---|
| Source of truth for reading and editing code | `github.com/cutefishos` | `github.com/Morii-OS`, with Cutefish as `upstream` — **done** |
| Building components from source | `packaging/debian/build.sh` over upstream checkouts | the same script over Mori checkouts — **done: `project-map` resolves the names (Part B), and Phase 3 built through it** |
| Installed packages on the running system | `download.cutefish.org` APT repository | a Mori APT repository — **does not exist yet** |

## Part A — The remote model

Every Mori repository is configured so that Mori is the default and Cutefish stays fetchable:

```
origin    https://github.com/Morii-OS/<repo>.git     Mori OS: push here, this is home
upstream  https://github.com/cutefishos/<repo>.git   Cutefish: fetch from here, never push
```

Verified on all 25 migrated repositories by fetching `upstream` and confirming `origin/main` and
`upstream/main` resolved to the same commit.

### Staying in step with upstream

```shell
git fetch upstream --tags --prune
git log --oneline main..upstream/main      # what upstream has that Mori does not
git merge --ff-only upstream/main          # when Mori has no divergent commits
git cherry-pick <sha>                      # when Mori has its own commits on top
```

Because migration preserved history byte-for-byte, Mori's `main` is currently an ancestor of, or
identical to, upstream's `main` everywhere. That means merges stay fast-forward for as long as Mori
adds commits on top rather than rewriting. Keeping that property is the whole point of not renaming
or squashing during migration.

### What upstream sync must never do

- Never `git push --force` to `main` to "resolve" a conflict.
- Never drop upstream commits or authorship to make a merge easier.
- Never merge a rename of `org.cutefish.*` or `cutefish_*` into Mori without a designed
  compatibility migration; see [ARCHITECTURE.md](ARCHITECTURE.md#branding-versus-technical-identifiers).

## Part B — The cloud workspace layout

The workspace used for the migration is laid out the way the build script expects:

```
/data/work/
  bare/    mori-*.git          bare mirrors used for the history-preserving push
  src/     <the 25 Mori repos>   working clones, origin=Mori upstream=Cutefish
  results/ migration.tsv, verification.tsv, branding-survey.tsv,
           heads.tsv, licenses.tsv, mori-licenses.tsv
  logs/    per-repository clone and push output
  migrate.sh, verify.sh, workclones.sh, branding-survey.sh, metadata.sh, attribution.sh,
  commit-branding.sh, create-prs.sh, test_id_compat.py
```

### The naming mismatch, and how the build resolves it now

`debian/build.sh` takes its arguments from the **`versions`** file and resolves each one as
`$SOURCES/$project` — a sibling checkout named exactly as the *upstream* project. The Mori
repositories are renamed; the packaging is not. So the Mori checkout names did not match what the
script looked for, and `build.sh mori-toolkit` failed with `Error: mori-toolkit is not in versions`,
while `build.sh cutefish-toolkit` failed the checkout guard because no directory of that name
existed.

This is resolved, in `mori-packaging` on branch `mori/build-name-resolution`. The option chosen is
the mapping, not the symlinks: **`mori-packaging/project-map`** holds one line per project, the
`versions` name and the directory that holds its checkout, and `build.sh` reads it. The pairing is
written down once and three tools read the same file — `debian/build.sh`,
`debian/project-source.sh` (what CI asks) and `../mori-os/scripts/name-bridge.sh` (optional
compatibility symlinks, which nothing in the build needs).

```shell
cd ~/Projects/Mori-OS/mori-packaging
./debian/build.sh --map               # every project, its checkout, its commit
./debian/build.sh cutefish-toolkit    # the versions name, resolved to mori-toolkit
```

Symlinks stay available for a script or a pasted command line that still uses the old names, but they
are no longer the mechanism a build depends on, which was the point: a link farm is invisible to CI,
lives outside Git, and fails silently if one link is missing.

| `versions` entry | Mori checkout | Note |
|---|---|---|
| 23 mapped entries | 23 `mori-*` repositories | resolved through `project-map` |
| `cutefish-desktop` | *no checkout* | `3.0 (native)`; built from the packaging tree alone, version pinned to `1.0` |
| `cutefish-ghostty-vt` | *no repository in either org* | built from pinned ghostty release tarballs via `debian/cutefish-ghostty-vt/upstream`, verified by SHA-256 and minisign, built with Zig 0.17.1 |
| `plymouth-theme` | **no Mori repository exists** | documented as a gap rather than bridged: `debian/plymouth-theme/MISSING.md` |

`plymouth-theme` is the one entry no mapping can fix, because there is nothing to point it at. Its
directory carries a `MISSING.md`, and `build.sh` treats that file as the signal to leave the project
out of every build, host and CI alike, printing the reason instead of failing; naming it explicitly
is an error. Fetching `cutefishos/plymouth-theme` in its place is not an option the tooling offers.

`mori-packaging` is itself one of the migrated repositories and is the workspace anchor; `mori-os`
carries documentation and has no packaging entry. Neither is passed to `build.sh`.

The failing commands above were the evidence for the change, recorded when the script had no map to
read:

```
$ mori-packaging/debian/build.sh mori-toolkit
Error: mori-toolkit is not in versions

$ mori-packaging/debian/build.sh --list cutefish-toolkit
cutefish-toolkit

# before the map existed, build.sh's own checkout guard failed:
Error: /data/work/src/cutefish-toolkit is not a Git checkout with a commit
```

Phase 3 ran real builds through the map — the results, including which projects build and which do
not, are in [PHASE3-ACTION-LOG.md](PHASE3-ACTION-LOG.md), which joins this repository on the
`mori/dev-environment` branch and so reads correctly once both documentation branches are merged.


## Part C — The laptop: exact, reversible procedure

Run these on the Mori OS development machine. Nothing here removes your existing Cutefish
installation, and nothing here changes which packages you install.

### C1. Check what you currently have

Read-only, safe, and it tells you whether you are a package install or a source install:

```shell
cat /usr/lib/os-release                       # ID=cutefish means the cutefish-release package is in use
dpkg -l | grep -E 'cutefish-(desktop|release|compositor|toolkit)' || echo "no cutefish .deb packages"
apt-cache policy cutefish-compositor 2>/dev/null | head -6   # which APT source supplies it
ls /etc/apt/sources.list.d/ /etc/apt/keyrings/               # the Cutefish repository and its key
which cutefish-compositor; dpkg -S "$(readlink -f /usr/bin/cutefish-compositor)" 2>/dev/null
```

If `dpkg -S` reports the file belongs to a package, you have a **package** install: updating means
installing new `.deb` files, and building from source will *not* take effect until you either install
over it or switch to packages. If it reports nothing, you have a **source** install and rebuilding is
how you update.

### C2. Create a Mori workspace beside your existing one

This adds directories; it changes nothing existing.

```shell
mkdir -p ~/mori && cd ~/mori
git clone https://github.com/Morii-OS/mori-os.git .        # this repository is the workspace root
for repo in mori-toolkit mori-framework mori-core mori-compositor mori-files mori-settings \
            mori-terminal mori-text-editor mori-preview mori-video-player mori-calendar \
            mori-calculator mori-clock mori-disk-utility mori-packaging; do
    git clone "https://github.com/Morii-OS/$repo.git"
done
```

Then give every checkout the Mori/upstream pairing:

```shell
# mapping is documented in REPOSITORY_MAP.md; run from ~/mori
while read -r mori up; do
    [ -d "$mori" ] || continue
    git -C "$mori" remote set-url origin "https://github.com/Morii-OS/$mori.git"
    git -C "$mori" remote add upstream "https://github.com/cutefishos/$up.git" 2>/dev/null \
      || git -C "$mori" remote set-url upstream "https://github.com/cutefishos/$up.git"
done <<'MAP'
mori-toolkit cutefish-toolkit
mori-framework cutefish-framework
mori-core cutefish-core
mori-compositor cutefish-compositor
mori-files filemanager
mori-settings settings
mori-terminal terminal
mori-text-editor text-editor
mori-preview preview
mori-video-player video-player
mori-calendar calendar
mori-calculator calculator
mori-clock clock
mori-disk-utility disk-utility
mori-packaging packaging
MAP
git -C . remote add upstream https://github.com/cutefishos/cutefish.git 2>/dev/null; git remote -v
```

> Note on `git remote rename`: a clone taken from Mori already calls the Mori remote `origin`. Use
> `remote add`/`set-url`, never `rename origin upstream` — that is the exact mistake made during this
> migration, recorded in [MIGRATION_STATUS.md](MIGRATION_STATUS.md#4-git-remotes).

### C3. Build from Mori sources, into a throwaway prefix first

`docs/building.md` is currently upstream's and still accurate for the toolchain, the dependency list
and the build order; the only difference is the URL you clone from. The important constraints:

- `cutefish-toolkit` and `cutefish-framework` must fetch their pinned third-party sources first
  (`scripts/fetch-skia.sh`, `scripts/fetch-pdfium.sh`);
- `mori-terminal` needs the static libghostty-vt built with Zig 0.17.1 and verified by minisign;
- everything installs into `/usr`, because the session and the compositor locate and trust programs by
  their `/usr/bin` paths.

Do **not** install to `/usr` on your working machine as your first test. Build a package instead, and
inspect it:

```shell
cd ~/mori
sudo apt install -y git cmake ninja-build pkg-config clang python3 gettext curl minisign debhelper \
    dpkg-dev build-essential fakeroot
# dependency packages are listed in docs/building.md step 1
# create the name bridge from Part B first, or nothing resolves
mori-packaging/debian/build.sh cutefish-toolkit      # builds one package from its checkout HEAD
ls -l mori-packaging/out/debian/                     # inspect before anything is installed
```

`debian/build.sh` takes the components to build as arguments, resolves dependency order from the
control files, and refuses to build from a dirty tree's uncommitted state — it builds committed
`HEAD`, so commit before building.

### C4. If you later want Mori packages installed

Only after you have a Mori APT repository ([ROADMAP.md](ROADMAP.md)) should the installed system
switch its source. When that time comes, the reversible shape of it is:

```shell
sudo cp /etc/apt/sources.list.d/cutefish-reef.sources \
        /etc/apt/sources.list.d/cutefish-reef.sources.bak     # keep the old one
# add the Mori source, then:
sudo apt update && apt install -y --only-upgrade <mori packages you want to try>
# to go back: remove the new source, restore the .bak, apt update
```

Do not do this today; the Mori repository does not exist.

### C5. Rollback for everything in Part C

```shell
rm -rf ~/mori                              # the workspace is self-contained
git remote remove upstream                 # per checkout, if you want the old layout back
```

Nothing above edits `/etc`, replaces an APT source, or removes an installed package.

## Part D — Day-to-day development workflow

| Task | How |
|---|---|
| Work on a component | Branch from `main` in the Mori checkout, commit, `git push -u origin <branch>`, open a pull request against `Morii-OS/<repo>:main` |
| Build-test a change | `mori-packaging/debian/build.sh <project>` from `~/mori`, using the `versions` file's upstream project names and the Part B name bridge — or a normal CMake build in a separate directory |
| Try it interactively | Log out and back in; the file manager also draws the desktop, so a new `mori-files` build only takes effect at the next login |
| Sync upstream | `git fetch upstream --tags && git merge --ff-only upstream/main` |
| Translation work | Change the msgids in source, then regenerate catalogs; do not hand-edit `po/*.po`. Upstream process: `docs/translating.md` |
| Packaging change | Only in `mori-packaging`; components carry no packaging of their own. Keep `versions` and the changelogs consistent — `debian/build.sh` checks it |

### Branch naming

`mori/*` for Mori's own changes, and leave the upstream branch names alone so that a merge stays
obvious. `revert-*` branches from upstream history were preserved rather than cleaned up, because
deleting them is not this project's call to make.

## Security notes

- The GitHub credential used for the migration was a classic personal access token supplied in chat.
  It was stored only in `~/.netrc` and `~/.git-credentials` inside the cloud workspace, with `0600`
  permissions, and never written into a repository, a commit, a document, a workflow or a script.
  **It should be revoked or rotated now**, since it was transmitted in plaintext.
- Prefer a fine-grained token scoped to `Morii-OS` only, with contents read/write and no admin, for
  routine work. Never commit a token, and keep signing keys and cloud credentials out of every
  repository — including the packaging repository, which is where the temptation will appear.
- Any CI that builds packages or images must read secrets from the repository's encrypted secret
  store only, and must never echo them.
