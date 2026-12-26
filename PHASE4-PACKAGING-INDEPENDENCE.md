# Phase 4 — Packaging independence

Milestone M2. The gate this document exists to close is stated in the phase brief as:

> no active Mori package publishing path may point to Cutefish infrastructure

Closing it means three things, and the document is organised around them: what the paths
actually were (§1), what Mori's own package names are now and how a system moves onto them
without breaking (§2–§4), and how each of those claims is checked by a machine rather than
by reading (§5–§7).

## 1. The publishing paths, as they were

The starting point was not a hypothesis. On `mori-packaging@main`:

| what | value found |
| --- | --- |
| fetch host for every component | `https://github.com/cutefishos/$project.git` (workflow lines 62, 182, 303) |
| S3 bucket | `cutefish-deb` |
| published archive URL | `https://download.cutefish.org/debian` |
| nightly job name | `cutefish-debian-13` (three occurrences) |

So Mori's nightly CI cloned another organisation's repositories, built them, and uploaded the
result to another organisation's bucket. Nothing about that output was Mori's, and a green
check on it proved nothing about Mori's code. `identity-scan.sh` reports exactly these lines
when run against `origin/main`, and exits 0 on `mori/phase4-package-identity`.

There is also the inverse mistake, which is easier to make and harder to see: renaming the
*fetch* path while leaving the *publication* path pointed at the old infrastructure, so that
Mori builds its own code and then hands it to somebody else to distribute. The scanner checks
both directions because they fail independently.

## 2. What was already on disk, and why it was not safe

A half-finished rename was present in the working tree. Reading it against the version scheme
in `debian/build.sh` showed four defects, three of which only matter at upgrade time:

1. **Column B was missing.** Each renamed package carried `Provides`/`Breaks`/`Replaces` for
   the old name, but no transitional package existed. That is the direction that does not work:
   `apt-get dist-upgrade` cannot move a system from `cutefish-icon-theme` to `mori-icon-theme`
   unless something *named* `cutefish-icon-theme` depends on the new package. `Provides` makes
   a dependency resolve; it does not uninstall anything.
2. **The bound was wrong in a way that depends on `~`.** Every published snapshot is
   `1.0~git<stamp>` and a renamed one is `1.1~git<stamp>`. `Breaks: cutefish-icon-theme (<< 1.1)`
   is satisfied by `1.0~git…` — correct — but the same bound written on the *transitional*
   breaks the transitional against any build whose version sorts at or above `1.1`, including
   its own replacement. Bounds became `1.0.9`, a version the snapshot scheme cannot produce, so
   they hold for every old build and no new one.
3. **Fields were appended after `Description:`.** Debian's control parser treats a continuation
   line of a description as description text. A `Provides:` written there is silently not a
   `Provides:`, which is the worst kind of packaging defect: it is invisible to review and
   invisible to `lintian` unless lintian is run on the built package.
4. **Two packages cannot own one divert.** Measured, not remembered:

   ```
   dpkg-divert: error: 'diversion of /usr/lib/os-release to /usr/lib/os-release.debian
   by mori-release' clashes with '... by cutefish-release'
   ```

   `dpkg-divert` records exactly one owner per diverted path, so `mori-release.preinst` removes
   the divert recorded against `cutefish-release` before adding its own, and
   `cutefish-release.postrm` was restored and guarded so that removing the old package cannot
   strand the diversion.

The rename is applied by a script rather than by hand — `debian/ci/apply-wave1-rename.py`,
idempotent, driven by `debian/ci/rename-pairs.txt` — because five pairs across four control
files is enough repetition that a hand edit will be applied to four of them correctly.

## 3. Wave 1, and why it is binary-only

```
cutefish-icon-theme  -> mori-icon-theme      debian/icons/debian/control
cutefish-wallpapers  -> mori-wallpapers      debian/wallpapers/debian/control
cutefish-qt-plugins  -> mori-qt-plugins      debian/qt-plugins/debian/control
cutefish-desktop     -> mori-desktop         debian/cutefish-desktop/debian/control
cutefish-release     -> mori-release         debian/cutefish-desktop/debian/control
```

**Source package names are not renamed.** A source name is what an uploader, a `.changes`
file and a builder's `Build-Depends` refer to; renaming it mid-flight changes who can build
what, and it is not what a person on a Mori install notices. Binary names are the product.
`versions` keys stay too, because they are the packaging tree's internal identifiers.

Each rename is two stanzas: the real package at the new name, and a **fileless transitional**
under the old name — `Section: oldlibs`, no files, `Depends: mori-x (= ${binary:Version})` —
so an installed system reaches the new name by upgrade rather than by reinstallation, and
software Mori does not build that still `Depends: cutefish-icon-theme` keeps resolving to the
Mori package instead of dragging the old one back in beside it.

`cutefish-desktop` is a `3.0 (native)` metapackage, which is also why its version bump is
`1.1` and not `1.1-1`: a native package has no Debian revision to increment.

## 4. Version policy for a nightly archive

The archive is snapshots, in the scheme `build.sh` already implements:

```
1.0~git<UTC stamp of the commit>.<7-char commit>-1+ci<build id>
```

Three properties matter and none of them is cosmetic:

- **A rebuild of an unchanged commit still produces a different, greater version**, because
  the build id changes. Two runs of the same sources cannot collide in the pool, which is why
  `--install` between passes is well-defined.
- **A snapshot sorts before the release it leads up to**, because of the `~`. That is what makes
  the `1.0.9` bound in §2 reachable and what makes `1.1~git…` the correct way to publish the
  rename: the renamed packages are greater than every old snapshot and less than a future
  `1.1` release.
- **The rename is an upload at a higher version, not a swap of names at equal version.** An
  equal-version name swap is the thing apt refuses to do: dpkg will not replace a package with
  a differently-named one of the same version without an explicit transaction, and a nightly
  archive cannot assume the user runs one.

Blueprint §3 option 1 ("nightly snapshot, promote on release") is therefore what the tree
implements; the alternative — renaming at the same version and republishing — would have needed
the old names deleted from the archive, which is a destructive change to a published suite and
out of scope for this phase.

## 5. The checks, and their negative cases

A check that has never failed is not evidence. Each of these was made to fail before it was
trusted.

**`debian/ci/identity-scan.sh`** — the M2 gate. It resolves every project in `project-map`
against the Mori organisation and greps the build and publish paths for a Cutefish archive,
bucket or fetch host. On `origin/main` it exits 1 naming `cutefish-deb`,
`download.cutefish.org/debian`, three `github.com/cutefishos` fetches and `name:
cutefish-debian-13` ×3. On this branch:

```
ok   24 projects in project-map resolve under the Morii-OS organisation
ok   no Mori build or publish path names a Cutefish archive, bucket or fetch host
```

Writing it found four bugs in the scanner itself, each fixed: it matched its own pattern line;
it flagged a legitimate upstream attribution in `web/index.sh:82`; `set -e` plus `pipefail`
made a *no-match* grep abort the script with exit 1, so a clean tree looked like a failure; and
it read `project-map` from the wrong directory (`debian/`, but the file is at the repository
root) with the wrong column semantics (the directory name, not `Org/repo`). `iso/build.sh`'s
guard line, which names the old host in order to refuse it, is excluded with an
`identity-scan:ignore` marker rather than by narrowing the pattern.

**`debian/ci/rename-static-check.sh`** — the metadata check. Three negative cases, each
rejected with exit 1: the un-renamed tree; a tree with only the real stanzas and no
transitionals; and a stale `cutefish-icon-theme.install` file left beside a renamed `Package:`
line, which is how a rename silently installs nothing. The corrected tree exits 0 with five
`ok` lines.

**`debian/ci/migration-test.sh`** — takes two directories of `.deb` files built from the *same
commits*, indexes each into a real apt archive with `dpkg-scanpackages --multiversion` plus a
hand-written `Release` (`apt-ftparchive` is in `apt-utils`, which the build chroot does not
carry and cannot gain while a build holds the dpkg lock), runs `rename-parity.sh`, then runs
`upgrade-check.sh` inside a Debian 13 reached through `RUNNER` or docker. With neither
available it **exits 2 rather than reporting a migration nobody ran**.

**`debian/ci/upgrade-check.sh`** — four steps: install `cutefish-desktop` from the old archive;
`dist-upgrade` against both archives left enabled at once, because a published suite keeps its
history and an upgrade that only resolves once the old names are deleted is an upgrade that
will not happen; assert the new names are installed, the old ones gone, `dpkg --audit` silent,
`apt-get check` satisfied, `/usr/lib/os-release` reads `ID=mori` with `NAME="Mori OS"`, the
divert has exactly one owner and that owner is `mori-release`, and no divert is recorded against
`cutefish-release`; then build a probe package that `Depends: cutefish-icon-theme` and assert it
resolves to `mori-icon-theme` without bringing the old name back.

## 6. CI

`.github/workflows/build.yml` gained an `identity` job that runs `identity-scan.sh`, and the
`changes` job now has `needs: identity` — a build whose output would be published cannot report
before the independence gate has passed. The dependency was verified with PyYAML rather than by
eye.

## 7. Results

Fill this section from the run; nothing here is a prediction.

- Old-name archive: build id `20261226115251`, log `/data/mori-p4/logs/build-all-2.log`.
- New-name archive: build id recorded below at run time.
- `rename-parity.sh`: not yet run.
- `upgrade-check.sh`: not yet run. The test chroot is `/data/mori-p4/chroot/mig`, reached with
  `/root/bin/p4-mig-chroot.sh`, deliberately separate from the build chroot because the test
  mutates a dpkg database and a divert.

Until those four lines change, M2's gate is enforced in CI and the rename is *designed* to be
survivable, which is not the same as being proven so.
