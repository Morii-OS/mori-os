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

**`debian/ci/rename-static-check.sh`** — the metadata check. Four negative cases, each
rejected with exit 1: the un-renamed tree; a tree with only the real stanzas and no
transitionals; a stale `cutefish-icon-theme.install` file left beside a renamed `Package:`
line, which is how a rename silently installs nothing; and — added after the new-name build
failed, see §7 — a renamed package with no install file and no rules line naming its destdir,
which is the same defect arriving by another route. The corrected tree exits 0 with five
`ok` lines.

**`debian/ci/rename-parity.sh`** — the file-list comparison. Given the old-name and new-name
directories of `.deb` files, each pair must hold exactly one archive and those two archives must
install identical file lists, with one exception stated in the open: Debian policy names
`/usr/share/doc/<binary-package>` after the package, so that path *must* differ in a rename. It is
normalised by a substitution anchored to that prefix and to nothing else, and each side is then
separately required to ship its own documentation directory — otherwise the normalisation would be
matching an absence against an absence and calling it a match. Five negative cases, each rejected
with exit 1: a payload `.so` removed from the new package; a doc directory missing from both; an
extra file added under the new doc directory; a doc directory missing from the new package alone;
and one symlink installed at a different path.

That last case is why the check was rewritten once it was run. It read the last field of every
`dpkg-deb -c` line, and for a symlink that field is the link's *target*: two archives in which
every link had moved would have agreed. Measured on `mori-icon-theme`, which installs 2299 entries
of which **1438 are symlinks**, the last-field reading collapses them to 1273 distinct lines — just
over a thousand installed paths the comparison could not see. Entries are now read as
`path -> target`. The same first run also produced a failure that was not true — the icon theme was
reported as shipping no doc directory while shipping one, because the assertion piped `dpkg-deb`
into `grep -q`, `grep -q` stopped reading at its first match, the writer died of a broken pipe, and
`pipefail` reported that as a failed check. Both bugs are the check's, not the packaging's, and
both are visible in the run logs in §7.

**`debian/ci/migration-test.sh`** — takes two directories of `.deb` files built from the *same
commits*, indexes each into a real apt archive with `dpkg-scanpackages --multiversion` plus a
hand-written `Release` (`apt-ftparchive` is in `apt-utils`, which the build chroot does not
carry and cannot gain while a build holds the dpkg lock), runs `rename-parity.sh`, then runs
`upgrade-check.sh` inside a Debian 13 reached through `RUNNER` or docker. With neither
available it **exits 2 rather than reporting a migration nobody ran**.

**`debian/ci/upgrade-check.sh`** — five steps, written after the first run rather than before it.
Step 0 clears `/etc/apt/sources.list.d` so a rerun cannot inherit the previous run's renamed
archive and install the stand-in as its own starting point. Step 1 installs `cutefish-desktop` from
the old archive and counts the files that actually arrived. Step 2 `dist-upgrade`s against both
archives left enabled at once, because a published suite keeps its history and an upgrade that only
resolves once the old names are deleted is an upgrade that will not happen. Step 3 asserts, for
each pair in `rename-pairs.txt`, that the old name survived as a stand-in — installed, in section
`oldlibs`, at the same version as its Mori counterpart, `Depends` on it by name, owning no file
outside its own documentation directory — while the Mori name owns the payload; plus `dpkg --audit`
silent, `apt-get check` satisfied, `/usr/lib/os-release` reading `ID=mori` with `NAME="Mori OS"`,
the divert owned by exactly one package and that package being `mori-release`, and no divert
recorded against `cutefish-release`. Step 4 installs a probe package that `Depends:
cutefish-icon-theme` and asserts the old name still resolves, resolves *to* `mori-icon-theme`, and
does not put the old payload back. Step 5 asserts `apt-get -s autoremove` offers the stand-ins and
that removing them breaks neither dpkg nor apt nor the installed files nor the divert.

Step 3 originally read "the old names are gone". It was written that way and it failed that way,
and the assertions were the wrong ones: a transitional is *meant* to stay installed, so that
software Mori does not rebuild keeps resolving, and `cutefish-settings` at 1.0 is that software.
The assertions were changed to describe what has to be true, not what was assumed, and §7 records
which of the five stand-ins `autoremove` was then able to remove and why the other two could not.

## 6. CI

`.github/workflows/build.yml` gained an `identity` job that runs `identity-scan.sh`, and the
`changes` job now has `needs: identity` — a build whose output would be published cannot report
before the independence gate has passed. The dependency was verified with PyYAML rather than by
eye.

The job has since run on a hosted runner. `Build packages` run #10 (id `51954960738`) was
dispatched against `mori/phase4-package-identity` at `3128813`; the `Package identity` job (id
`160635095973`, `ubuntu-24.04`) completed successfully at 13:33:14Z with:

```
ok   cutefish-icon-theme      -> mori-icon-theme        debian/icons/debian/control
ok   cutefish-wallpapers      -> mori-wallpapers        debian/wallpapers/debian/control
ok   cutefish-qt-plugins      -> mori-qt-plugins        debian/qt-plugins/debian/control
ok   cutefish-desktop         -> mori-desktop           debian/cutefish-desktop/debian/control
ok   cutefish-release         -> mori-release           debian/cutefish-desktop/debian/control
ok   24 projects in project-map resolve under the Morii-OS organisation
ok   no Mori build or publish path names a Cutefish archive, bucket or fetch host
```

`Changes` succeeded on the same run, and it reported `SUITE: trixie-nightly` with `PUBLISHED:`
and `BUCKET:` empty — the run builds, it publishes nothing, which is also what the `publish`
job's `if` requires (`github.event_name == 'workflow_dispatch' && inputs.publish`).

One thing this does *not* prove: the workflow triggers on `push` to `main`, on the nightly
schedule and on dispatch, and not on `pull_request`. So a rename branch has no CI unless someone
dispatches it, which is what run #10 was. The gate is enforced automatically only once the branch
is on `main`.

The same run's two `Build packages` jobs did not succeed, and both are worth recording precisely
rather than as "CI was red".

`Debian 13 arm64` (id `160635241398`) failed at its `Build` step at 13:48:38Z:

```
dh_missing: warning: usr/lib/aarch64-linux-gnu/libcutefish-qt-scrolling-quick.so
    exists in debian/tmp but is not installed to anywhere
dh_missing: error: missing files, aborting
     * dh_installdocs: cutefish-qt-plugins (0), mori-qt-plugins (0)
make: *** [debian/rules:4: binary] Error 255
```

That is the pass-4 defect found locally two hours earlier — a transitional package added a second
binary stanza, `dh_auto_install` switched to `debian/tmp`, and every renamed package without an
explicit `.install` file silently received nothing — and it is fixed by `5c70f75`, which run #10's
head `3128813` does not contain. So the hosted failure is the same bug seen on a second
architecture, before the fix, not a new one. Its value is that the hosted build reproduces the
local one exactly, on arm64, where the library directory is different.

`Debian 13 amd64` (id `160635241457`) is reported `cancelled` at 13:48:56Z, nine seconds after the
arm64 failure, with no error of its own — the log ends mid-compile of `cutefish-toolkit`
(`ui/image_view.cpp`) with `##[error]The operation was canceled.` and `Terminate orphan process:
pid (docker)`. Nothing in the workflow can do that: the only concurrency block is the run-level
`group: packages` with `cancel-in-progress: false`, there are no job-level concurrency groups, and
no step cancels anything. It was cancelled from outside the workflow, by the runner or the account,
and it is recorded here as unexplained rather than counted as a build failure — the distinction
matters, because a cancelled job says nothing about whether the code builds.

Run #11 (id `51955752850`, head `5c70f75`) was dispatched at 13:40:13Z and an hour later still had
no jobs: the run-level concurrency group serialises it behind run #10, whose two WebKit jobs were
still building. A queued run is not a passing run, so nothing was claimed for it at that point.

It has since finished, and the claim can be made: **completed `success` at 15:56:27Z**, ten jobs,
`Changes`, `WebKit amd64`, `WebKit arm64`, `Debian 13 arm64`, `Debian 13 amd64`, `Repository`,
`Install amd64`, `Install arm64` and the aggregate `Package identity` job all `success`, `Publish`
`skipped` because publishing was never authorised. That is the fixed head building clean on both
architectures, which is what §6 was waiting for.

The scheduled run of `main` that followed is the opposite result and is owner item **O-1**: run #12
(id `52009694475`, `schedule`, `main` @ `16ea4895`, created 21:15:07Z, completed 22:45:02Z) ended
`failure` — `Debian 13 arm64` `error: could not find Cargo.toml at cutefish-computer-use-1.0~git20261226175508.e6b7586`,
`Debian 13 amd64` `cancelled`, `Repository` and `Install` skipped. Two things follow from reading its job list rather than its
conclusion. The first is the reason it is owner item **O-1**: `main` does not build the package set the
feature branch builds, because the rename of `cutefish-computer-use` exists only on the branch, so the red
scheduled build is an unreconciled `main`, not a regression introduced by the migration.

The second is a reading trap, and an earlier draft of this paragraph fell into it. Run #12 lists a job named
`Install ${{ matrix.arch }}`, unexpanded, where run #11 lists `Install amd64` and `Install arm64`. That is
not two job definitions: `install` (`build.yml:474-485` on `16ea4895`) declares a correct
`strategy.matrix.include` over both architectures and `needs: repository`, and in run #12 `Repository` was
`skipped`, so the matrix never expanded and the API returns the name as written in the file. A skipped
matrix job appears once, with its template name — which means a job list read without its `needs` graph can
make a job look tested when it was never scheduled, and can make a workflow look broken when it is only
blocked upstream. The rule recorded from this: count a job as having run only when `status` is `completed`
and `conclusion` is not `skipped`, never from the presence of a name.

## 7. Results

Two archives, built from the same commits, one under each name:

- **Old-name archive**, build id `20261226115251`, kept at `/root/p4/archives/old-20261226115251`:
  171 files, 399 MB, 25 projects, **25 OK and 0 failed**. Logs `/data/mori-p4/logs/build-all-2.log`
  (the first ten projects, which aborted at `cutefish-ghostty-vt` with `make[1]: zig: No such file
  or directory`) and `/data/mori-p4/logs/build-all-3.log` (the same ten plus the remaining fifteen,
  run after a pinned Zig 0.17.0 was placed in the chroot). 46 binary packages including `-dbgsym`.
  `cutefish-webkit` is not in it: it has its own CI job because it takes hours, and it is not
  installed by `mori-desktop`.
- **New-name archive**, first attempt build id `20261226133440` — **it failed, and the failure is
  the point of building it.** `qt-plugins` aborted at:

  ```
  dh_missing: warning: usr/lib/x86_64-linux-gnu/libcutefish-qt-scrolling.so exists in debian/tmp but is not installed to anywhere
  dh_missing: error: missing files, aborting
       * dh_installdocs: cutefish-qt-plugins (0), mori-qt-plugins (0)
  make: *** [debian/rules:4: binary] Error 255
  ```

  The cause is not the `.install` file the rename left behind — there is no `.install` file.
  `dh_auto_install` installs into `debian/<package>` only while a source package has **one**
  binary stanza, and into `debian/tmp` from two onwards; the transitional is the second stanza.
  The old packaging relied on that implicit single-stanza destdir, so `cutefish-qt-plugins` built
  and `mori-qt-plugins` built empty. `icons` and `wallpapers` are packaged the same way and would
  have failed identically had the run reached them.

  Neither `rename-static-check.sh` nor CI saw it: the check looked for a stale
  `debian/<old-name>.install`, and the workflow's build job does not build the renamed stanzas
  until they are on `main`. Two commits followed. `65b5350` extends the check to require that each
  renamed package says where its files come from — an install file of its own, or a rules file
  naming `debian/<package>` — and run against the tree as it stood it failed exactly those three
  and passed `mori-desktop` (which has `mori-desktop.install`) and `mori-release` (whose rules
  writes `debian/mori-release/usr/lib/os-release`). `5c70f75` adds the stated
  `dh_auto_install --destdir=debian/<new-name>` to the three, which keeps the installed file list
  identical to the old name's, so `rename-parity.sh` has something to prove.

  Second attempt: build id `20261226134017`, log `/data/mori-p4/logs/build-all-4b.log`, from a
  second workspace `/root/p4/ws2` whose `packaging` is a worktree at `5c70f75` and whose projects
  are the same pinned commits — `--map` resolves all 24 projects under Morii-OS at the same hashes
  pass 3 used, so the two archives differ only by the rename. It is built without `--install`: the
  build chroot already holds the old names, and installing the renamed packages would remove them
  from under a build still using them.
- Composed for the test by `/root/bin/p4-compose.sh`: NEW is every pass-3 binary except the five
  renamed names, plus every pass-4 binary — **51 `.deb` files, 31 indexed packages**, against the
  old archive's **46 files, 26 indexed packages**. The two differ by exactly the rename:
  `cutefish-{icon-theme,wallpapers,qt-plugins,desktop,release}` and their `-dbgsym` go out,
  `mori-*` for the same five come in, and the five `cutefish-*` names reappear at 1.1 as
  stand-ins.

### `rename-parity.sh` — run, and passing

Log `/data/mori-p4/logs/migration-3.log`. The archive-level result of the M2 gate:

```
ok   cutefish-icon-theme          -> mori-icon-theme          2298 files  (doc: /usr/share/doc/cutefish-icon-theme -> /usr/share/doc/mori-icon-theme)
ok   cutefish-wallpapers          -> mori-wallpapers          32 files  (doc: /usr/share/doc/cutefish-wallpapers -> /usr/share/doc/mori-wallpapers)
ok   cutefish-qt-plugins          -> mori-qt-plugins          19 files  (doc: /usr/share/doc/cutefish-qt-plugins -> /usr/share/doc/mori-qt-plugins)
ok   cutefish-desktop             -> mori-desktop             12 files  (doc: /usr/share/doc/cutefish-desktop -> /usr/share/doc/mori-desktop)
ok   cutefish-release             -> mori-release             8 files  (doc: /usr/share/doc/cutefish-release -> /usr/share/doc/mori-release)
```

Every file the old package installed is installed by the new one at the same path, and the only
difference in each list is the documentation directory's name, which the check prints rather than
hides. Two earlier runs of this line are part of the record: `/data/mori-p4/logs/migration-1.log`
failed the icon-theme pair on a doc directory that was present (the `grep -q`/`pipefail` bug above),
and `migration-2.log` passed all five pairs only after the symlink paths were actually compared.

### `upgrade-check.sh` — run against a real Debian 13, and passing

Same log, run inside `/data/mori-p4/chroot/mig` — a Debian 13 debootstrapped for this purpose and
kept separate from the build chroot because the test mutates a dpkg database and a divert. Reached
through `RUNNER=/root/bin/p4-mig-chroot.sh`, which binds `/root/p4` at the same path inside it.

- step 1, from the old archive alone: **440 packages newly installed**, `cutefish-icon-theme`
  owning **2234 files**, `/usr/lib/os-release` diverted *by cutefish-release*, `ID=mori`.
- step 2, `dist-upgrade` against both archives: **5 upgraded, 5 newly installed, 0 removed** — the
  five old names moved to 1.1 and the five `mori-*` names appeared, for 47 kB of net change and
  8.8 MB of archives. The five stand-ins are 2044, 2216, 2456, 2528 and 3004 bytes between them —
  12 kB — against 331 kB for `mori-icon-theme` alone, which is what "owns no files" costs.
- steps 3 to 5: **19 assertions, 19 ok, 0 failed** — 24 `ok` lines across the whole run once the
  five parity lines above are included.

```
ok   cutefish-icon-theme -> mori-icon-theme: name survived, payload moved
ok   cutefish-wallpapers -> mori-wallpapers: name survived, payload moved
ok   cutefish-qt-plugins -> mori-qt-plugins: name survived, payload moved
ok   cutefish-desktop    -> mori-desktop: name survived, payload moved
ok   cutefish-release    -> mori-release: name survived, payload moved
ok   nothing is left half-installed
ok   apt is satisfied
ok   the system still identifies as Mori
ok   os-release is Mori content, not Debian's
ok   the divert survived with exactly one owner
ok   no divert is recorded against the old name
ok   a Depends on the old name still resolves
ok   resolving it did not put the old payload back
ok   and the Mori package is what carries the files
     autoremove would remove: cutefish-desktop cutefish-qt-plugins cutefish-release
ok   the stand-ins are automatically removable
ok   removing them left nothing half-configured
ok   removing them left apt satisfied
ok   the icon theme is still on disk afterwards
ok   the divert outlived them
```

`apt-get autoremove` took three of the five and left two, and the two it left are the interesting
part of the result rather than a defect: `cutefish-wallpapers` is still named by
`cutefish-settings` at 1.0 — a Mori package that has not been rebuilt with the renamed dependency,
which is exactly the case the stand-in exists to cover — and `cutefish-icon-theme` was pinned by
this check's own probe package. Once wave 2 rebuilds `cutefish-settings` against
`mori-wallpapers`, the last dependency-by-old-name disappears and autoremove takes it too.

The first run of the upgrade half (`migration-2.log`) reached step 3 with the parity check green and
then produced `FAIL cutefish-desktop is gone`, `FAIL cutefish-release is gone`, `FAIL
cutefish-icon-theme is gone` before dying in step 4 with `dpkg-checkbuilddeps: error: unmet build
dependencies: build-essential:native`. Both were the check's faults, not the packaging's, and §5
records how each was corrected. The assertions were not weakened to reach green: they were replaced
by ones that describe what a transitional is for, and the file counts those new assertions check are
measured from the installed system rather than from the package database.

With both of those checks executed and green, M2's gate — no active Mori package path points at
Cutefish infrastructure, and the renamed packages are upgradable from the old ones — is now
demonstrated rather than designed. What remains unproven is the same list as before: the renamed
packages have not yet been installed from a *signed* archive, and nothing here exercised
`cutefish-webkit`, which is still unbuilt.

