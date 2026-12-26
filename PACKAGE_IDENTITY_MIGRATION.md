# Package identity migration: `cutefish-*` → `mori-*`

Status: **plan, not applied.** No package in this series has been published, renamed or
uploaded. The names below are the names measured in `mori-packaging` at the tip of the
`mori/test-status` chain; every count in this file was read out of the packaging tree and the
control files, not assumed. Merging this document changes nothing about a running system.

The rule the whole plan follows: **a package name is a distribution interface, so it is migrated
with transitional packages; a D-Bus name, a Wayland interface, a config path or a binary name is a
software interface, so it is migrated by code that has to keep working on both spellings.** Renaming
the first is publishing work. Renaming the second is a release with a compatibility window, and it
is not part of this document's scope except where it constrains the order.

## 1. What is named today

Measured from `mori-packaging/debian/*/debian/control` at `26d67b7`:

- **26 source packages**, producing **27 binary packages** (`cutefish-desktop` builds both
  `cutefish-desktop` and `cutefish-release`).
- **25** binary names begin with `cutefish-`, one more contains the word
  (`xdg-desktop-portal-cutefish`), and exactly one — `mori-plymouth-theme` — already carries Mori's
  name. It is the only completed instance of the migration in this tree, and **26 names remain**.
- **18 `.desktop` files** across the source trees are named `cutefish-*.desktop`: 17 application and
  autostart entries plus the one Wayland session entry. None of them is renamed by this plan (§5).
- The nightly repository publishes **49 packages** for `trixie-nightly` on amd64 and arm64
  (run 51842616029, `Repository` job).

Source package → repository, with the binary packages it builds:

| Source package | Mori repository | Binary packages |
|---|---|---|
| `cutefish-toolkit` | `mori-toolkit` | `cutefish-toolkit` |
| `cutefish-framework` | `mori-framework` | `cutefish-framework` |
| `cutefish-compositor` | `mori-compositor` | `cutefish-compositor` |
| `cutefish-core` | `mori-core` | `cutefish-core` |
| `cutefish-dm` | `mori-display-manager` | `cutefish-dm` |
| `cutefish-webkit` | `mori-webkit` | `cutefish-webkit` |
| `cutefish-ghostty-vt` | third-party tarball | `cutefish-ghostty-vt-dev` |
| `cutefish-installer` | `mori-installer` | `cutefish-installer` |
| `cutefish-computer-use` | `mori-computer-use` | `cutefish-computer-use` |
| `filemanager` | `mori-files` | `cutefish-filemanager` |
| `settings` | `mori-settings` | `cutefish-settings` |
| `terminal` | `mori-terminal` | `cutefish-terminal` |
| `text-editor` | `mori-text-editor` | `cutefish-text-editor` |
| `preview` | `mori-preview` | `cutefish-preview` |
| `video-player` | `mori-video-player` | `cutefish-video-player` |
| `calendar` | `mori-calendar` | `cutefish-calendar` |
| `calculator` | `mori-calculator` | `cutefish-calculator` |
| `clock` | `mori-clock` | `cutefish-clock` |
| `disk-utility` | `mori-disk-utility` | `cutefish-disk-utility` |
| `system-monitor` | `mori-system-monitor` | `cutefish-system-monitor` |
| `qt-plugins` | `mori-qt-plugins` | `cutefish-qt-plugins` |
| `icons` | `mori-icon-theme` | `cutefish-icon-theme` |
| `wallpapers` | `mori-wallpapers` | `cutefish-wallpapers` |
| `xdg-desktop-portal-cutefish` | `mori-xdg-desktop-portal` | `xdg-desktop-portal-cutefish` |
| `plymouth-theme` | `mori-boot-theme` | **`mori-plymouth-theme`** — migrated |
| `cutefish-desktop` | written in `mori-packaging` | `cutefish-desktop`, `cutefish-release` |

Note the two names that are *not* a simple prefix swap. `cutefish-dm` installs
`/lib/systemd/system/cutefish-dm.service`, which is the unit a display-manager `ExecStart` and any
drop-in name, so the package, the unit and the socket-activation path move together or not at all;
`mori-os`' repository description currently records the choice to keep the name. `xdg-desktop-portal-cutefish` cannot be renamed
freely either: `xdg-desktop-portal` discovers a backend by the *file name* of its portal
configuration, so the package name, the unit
`xdg-desktop-portal-cutefish.service` and `/usr/share/xdg-desktop-portal/cutefish.portal` are one
decision, not three.

## 2. The graph that sets the order

Internal edges, read from `Depends`/`Recommends` in the control files. `A -> B` means A needs B, so
B has to be renamed before A can be relied on to resolve:

```
cutefish-toolkit <- cutefish-framework <- cutefish-core
                                   <- cutefish-filemanager
                                   <- cutefish-settings  (also <- cutefish-wallpapers)
                 <- cutefish-compositor (also <- cutefish-toolkit)
                        ^   ^   ^
                        |   |   +-- cutefish-computer-use
                        |   +------ xdg-desktop-portal-cutefish (also <- cutefish-toolkit)
                        +--------- cutefish-dm

cutefish-toolkit <- the ten applications, each depending on nothing else:
                    cutefish-calculator  cutefish-calendar  cutefish-clock
                    cutefish-disk-utility  cutefish-installer  cutefish-preview
                    cutefish-system-monitor  cutefish-terminal
                    cutefish-text-editor  cutefish-video-player

no internal edge: cutefish-icon-theme  cutefish-wallpapers  cutefish-qt-plugins
                  cutefish-webkit  cutefish-ghostty-vt-dev  cutefish-release
                  mori-plymouth-theme (already migrated)

cutefish-desktop -> 23 of the other 26 packages; it does not pull in
                    cutefish-ghostty-vt-dev, cutefish-webkit or cutefish-installer
```

Dependency depth over the **27 binary packages**, grouped into the levels the waves walk. A package
only appears in a wave once everything it names in `Depends`/`Recommends` is already covered by a
`Provides` or a transitional:

- **level 0 — no internal dependency (7):** `cutefish-toolkit`, `cutefish-icon-theme`,
  `cutefish-wallpapers`, `cutefish-qt-plugins`, `cutefish-webkit`, `cutefish-ghostty-vt-dev`,
  `cutefish-release`. `mori-plymouth-theme` is level 0 and is already done.
  Executed in **wave 1** (the five with no dependants inside the desktop) and **wave 2**
  (`cutefish-toolkit`, alone, because everything else waits for it). `cutefish-release` is deferred
  to wave 6 for the reason in §7.
- **level 1 — needs the toolkit only (11):** `cutefish-framework` plus the ten toolkit-only
  applications `cutefish-calculator`, `cutefish-calendar`, `cutefish-clock`,
  `cutefish-disk-utility`, `cutefish-installer`, `cutefish-preview`, `cutefish-system-monitor`,
  `cutefish-terminal`, `cutefish-text-editor`, `cutefish-video-player` — **wave 3**.
- **level 2 — needs toolkit and framework (4):** `cutefish-compositor`, `cutefish-core`,
  `cutefish-filemanager`, `cutefish-settings` — **wave 4**.
- **level 3 — needs the compositor (3):** `cutefish-computer-use`,
  `xdg-desktop-portal-cutefish`, `cutefish-dm` — **wave 5**.
- **level 4 — the metapackage (1):** `cutefish-desktop`, whose `Depends` names 23 of the other
  26 — **wave 6**, together with `cutefish-release`.

The order matters for one reason. Renaming a dependency while an old package still names it is the
one arrangement that can leave two desktops on disk: if `cutefish-y` (old) `Depends:
cutefish-x (>= 1.0)` and `mori-x` (new) `Breaks: cutefish-x`, apt cannot satisfy both by replacing
`cutefish-x`, so it keeps the old package installed alongside the new one and `Replaces` is left
fighting over the same files. Walking the levels bottom-up means that when a package `mori-y` is
published, everything `cutefish-y` depended on is already covered by a `Provides` from its renamed
successor, so the solver has a single installable solution to find.

## 3. How a rename is expressed in Debian

`mori-plymouth-theme` is the shipped instance; its control file is the pattern for everything
below. It declares, on the **new** name:

```
Package: mori-plymouth-theme
Architecture: all
Provides: cutefish-plymouth-theme (= ${binary:Version})
Replaces: cutefish-plymouth-theme
Breaks: cutefish-plymouth-theme
```

Each of the three fields does a different job and all three are needed:

- **`Provides: old (= ${binary:Version})`** keeps every existing `Depends: old` and
  `Recommends: old` satisfiable by the new package, so nothing outside this repository has to be
  rebuilt in the same window. The exact-version relation is what stops apt from pairing an old
  dependent with a new provider of a different version.
- **`Breaks: old`** makes the old and new packages mutually un-installable *at the same version*,
  which is what turns "upgrade" into a real replacement rather than two desktops on disk. It needs
  the version bound in the second column below: unqualified `Breaks: old` would also break the
  transitional.
- **`Replaces: old`** is what lets dpkg overwrite the files the old package owned. Without it the
  upgrade fails with `trying to overwrite ... which is also in package ...` on the first shared
  path — and every one of these packages shares *all* of its paths, because the installed files are
  not renamed by this migration.

**`Version` is not a rename mechanism and must not be reused.** `${binary:Version}` above is the
*package* version; the new name's version series continues from the last old-name upload, otherwise
apt sees a downgrade and refuses.

Two things this pattern does **not** solve, which is why the series has a second column:

1. A **third-party package that `Depends: cutefish-x (>= 1.0)`** and is *not* in this repository is
   satisfied by `Provides` only when the version relation is met, and `Provides` with an exact
   version is fragile under pinning. For a named dependent, ship a **real transitional**: an
   architecture-all dummy package `cutefish-x` whose only content is
   `Depends: mori-x (= ${binary:Version})`, `Replaces: cutefish-x (<= LAST-OLD)`,
   `Breaks: cutefish-x (<= LAST-OLD)` and empty file lists. It resolves the dependency, carries no
   files, and can be dropped once the archive's reverse dependencies are gone.
2. **Conflicting files between the transitional and the old binary.** If `cutefish-x` (old, with
   files) and `mori-x` (new, with the same files) both exist in the archive in one version set, a
   user who installs `mori-x` explicitly over an existing `cutefish-x` needs the `Replaces` above to
   be *unversioned* or versioned high enough to cover the installed version. This plan uses
   unversioned `Replaces` and `Breaks: cutefish-x (<< FIRST-MORI-VERSION)` — the old package is
   replaced whatever version it is, and broken only below the first new-name upload, which keeps the
   transitional installable.

So each of the 26 renamed binaries ships in the same upload as its own entry:

| column | package | contents |
|---|---|---|
| A | `mori-x` (real) | the files, `Provides: cutefish-x (= ${binary:Version})`, `Replaces: cutefish-x`, `Breaks: cutefish-x (<< FIRST-MORI-VERSION)` |
| B | `cutefish-x` (transitional) | no files, `Depends: mori-x (= ${binary:Version})`, `Replaces: cutefish-x (<< FIRST-MORI-VERSION)`, `Section: oldlibs`, `Priority: optional` |

Column B is *not* published in the same version as column A's first upload; see the wave sequence —
publishing both at once makes apt free to keep the transitional and never install the real package
when a dependent only asks for the old name, which is the outcome people mistake for a silent
failure of `Provides`.

### Naming decisions before any of this is published

These are owner decisions, listed because the plan cannot be executed without them; each has a
different compatibility cost.

| Current | Option 1 | Option 2 | Cost of getting it wrong |
|---|---|---|---|
| `cutefish-dm` | `mori-display-manager` | keep `cutefish-dm` | its unit `cutefish-dm.service` is what a `systemctl` unit file, an installer and any drop-in name; renaming the package without the unit changes nothing user-visible and renaming the unit without the package splits the two |
| `cutefish-filemanager` | `mori-files` (match the repository) | `mori-filemanager` | the repository is already `mori-files`; a third spelling (`filemanager`) exists in `versions`, so two of the three names in this row are already in use for one component |
| `xdg-desktop-portal-cutefish` | `xdg-desktop-portal-mori` | `mori-xdg-desktop-portal` | option 1 keeps the `xdg-desktop-portal-<backend>` convention that portal tooling and documentation use; option 2 breaks it. Neither renames `/usr/share/xdg-desktop-portal/cutefish.portal`, which is a *file* decision (see §6) |
| `cutefish-release` | `mori-release` | — | this package owns a `dpkg-divert` registered under its own name; see §7 |
| `cutefish-desktop` | `mori-desktop` | — | the ISO's `Task:`/metapackage selection and any preseed name it |
| `cutefish-ghostty-vt-dev` | `mori-ghostty-vt-dev` | keep | it is a build dependency of `mori-terminal` only, found through the pkg-config module `cutefish-ghostty-vt`, so the package can move before the module does |
| `cutefish-toolkit`, `cutefish-framework` | `mori-toolkit`, `mori-framework` | keep | these two are also `-dev`-style build inputs for any out-of-tree Mori application; they are the last names anyone still depends on by hand |

## 4. The series

Each wave is one publishing action plus its verification in §8. Nothing is merged or published by
this document; the waves are written so each can be run, checked and stopped independently. In every
wave the order inside §3 applies: the real package under the new name first, the transitional in the
following upload.

**Wave 0 — decide and record. No upload.**
The owner fixes the seven naming questions in §3, and `REPOSITORY_MAP.md` plus the control files
record the answer. Gate: no "TBD" left in this file, and `FIRST-MORI-VERSION` has a value (§9).

**Wave 1 — the five level-0 packages nobody else depends on.**
`cutefish-icon-theme`, `cutefish-wallpapers`, `cutefish-qt-plugins`, `cutefish-webkit`,
`cutefish-ghostty-vt-dev`. Chosen first because a mistake here is the cheapest to undo: none of them
appears in another package's `Depends`, so a wrong version bound cannot strand the desktop.
`mori-plymouth-theme` already completed this shape of change and is the reference.
Gate: in a clean `debootstrap trixie` chroot, `apt install mori-icon-theme` succeeds and `apt install
cutefish-icon-theme` on a second chroot pulls `mori-icon-theme` as a dependency, with `dpkg -L`
identical between the two.

**Wave 2 — `cutefish-toolkit`, alone.**
Everything else in the desktop depends on it directly or transitively, so it is renamed by itself and
before any dependant. Gate: `apt install mori-toolkit` in a chroot already carrying the previous
nightly's `cutefish-toolkit` — the upgrade replaces files rather than failing on them, and
`dpkg-query -W -f='${Package} ${Status}\n' '*toolkit*'` lists exactly one installed package.

**Wave 3 — `cutefish-framework` and the ten toolkit-only applications.**
One level up: `cutefish-calculator`, `cutefish-calendar`, `cutefish-clock`,
`cutefish-disk-utility`, `cutefish-installer`, `cutefish-preview`, `cutefish-system-monitor`,
`cutefish-terminal`, `cutefish-text-editor`, `cutefish-video-player`, in any order — no application
depends on another application. `cutefish-framework` is the one package in the tree that already
carries transitional machinery from an earlier consolidation (`Replaces: libcutefish,
Breaks: libcutefish`), so the new stanzas add to that line rather than replace it.
Gate: as wave 2, plus §8 item 4 for both `cutefish-toolkit` and `cutefish-framework`.

**Wave 4 — level 2.** `cutefish-compositor`, `cutefish-core`, `cutefish-filemanager`,
`cutefish-settings`. The `cutefish-filemanager` decision from §3 must be settled before this wave,
because it is the only rename in the series that does not follow the prefix rule.
Gate: as wave 2, with the *whole* previous nightly desktop installed, and `dpkg --audit` clean
afterwards.

**Wave 5 — level 3.** `cutefish-computer-use`, `xdg-desktop-portal-cutefish`, `cutefish-dm`. These
three need the compositor already renamed. `xdg-desktop-portal-cutefish` is the package whose name is
not a prefix swap — `xdg-desktop-portal-<backend>` is the convention portal tooling uses — and
`cutefish-dm` is the package whose systemd unit is the reason its name is load-bearing.
Gate: as wave 4, plus a greeter run: the session is still offered, starts, and the shell's panels are
visible.

**Wave 6 — `cutefish-release`, then `cutefish-desktop`.**
`cutefish-release` goes first inside this wave, with the divert transfer in §7, because the
metapackage `Depends` on it. The metapackage is renamed only after every package in its `Depends` is
covered by a `Provides` or by a transitional, since its dependency list is the one place where a
missed rename becomes visible to a user rather than to a build log.
Gate: the ISO build selects `mori-desktop` and the image boots to the session on amd64 and arm64.

**Wave 7 — retire the transitionals.**
## 5. What must not move with a package name

Renaming a package does not, and in this plan must not, rename:

- D-Bus names and `.service` files under `org.cutefish.*`
  (`org.cutefish.Clock.service`, `org.cutefish.FileManager1.service`,
  `org.cutefish.FilePreview.service`, the polkit actions
  `org.cutefish.locales.*`, `org.cutefish.privacy.*`, `org.cutefish.applications-folder.*`,
  `org.cutefish.installer.*`). These are IPC contracts with third-party code.
- The private Wayland interfaces `cutefish_*` and their XML.
- Executable names (`/usr/bin/cutefish-*`), because `StartupWMClass`, dock matching,
  `/etc/skel` autostart and every user's running session name match on them.
- Desktop entry file names (all 18 `cutefish-*.desktop` entries), because `.desktop`
  names are how bookmarks, launchers, `OnlyShowIn`, mimeapps and the compositor's own window-to-entry
  matching identify an application.
- `XDG_CURRENT_DESKTOP=Cutefish` and `DesktopNames=Cutefish` in the session entry — see §6.
- Config and state paths (`~/.config/cutefish`, `/var/lib/cutefish-privacy`), C++ namespaces,
  CMake targets and config packages (`CutefishClients`, `CutefishFiles`, `CutefishPdf`), the gettext
  domains (`cutefish-toolkit`, …) and the `cutefish-webkit`/`cutefish-ghostty-vt` pkg-config modules.
- The `mori-*` *repository* names, which are already Mori's and are deliberately spelled differently
  from the package names in `versions` — that gap is bridged by
  `mori-packaging/project-map`, and the bridge must not be "fixed" by renaming `versions` keys,
  because `versions` is what the changelogs and `debian/build.sh` are indexed by.

## 6. Desktop integration during the window

While both spellings can appear in an archive, a session must not depend on which package name
installed it. The pieces that decide that, measured from the source trees:

- Session entry: `mori-core/session/cutefish-wayland.desktop` installs
  `/usr/share/wayland-sessions/cutefish.desktop` with `Name=Mori OS (Wayland)` (corrected by
  `mori-core` PR #1) and `DesktopNames=Cutefish`. The **file name** is what a display manager offers
  and what `WAYLAND_SESSION` reports; the **Name** is what a user reads. They are allowed to differ,
  and only one of them is branding. Renaming the file is a separate, later step, because a user's
  saved session choice and any `/etc/sddm.conf`/`~/.pam_environment` reference names the file.
- `mori-compositor/data/*.desktop` carry `OnlyShowIn=Cutefish;`, and `XDG_CURRENT_DESKTOP` is set to
  `Cutefish` by the session entry. Those two must keep matching each other or the shell's own panels
  disappear. `mori-computer-use` reads the same variable and falls back to the same string.
- Portal: the backend is found by the *file name* of `/usr/share/xdg-desktop-portal/*.portal` and the
  D-Bus name inside it; `xdg-desktop-portal-cutefish.service` is the unit. Renaming the package
  changes none of them.
- Icons: the theme directory names and `Default-theme`/`index.theme` entries in
  `mori-icon-theme` are user-visible through every application's icon lookup; `Name=Cutefish` in
  `src/index.theme` is the theme's *display* name and is deliberately not touched by this pass — it
  is one of the remaining user-facing strings and it is listed in the central report as an open item
  rather than changed under a packaging rename.

## 7. `cutefish-release`, the one package that cannot simply be renamed

`cutefish-release` is `arch: all`, `Section: admin`, `Depends: base-files`, and it owns a **divert**
registered under its own name:

```
dpkg-divert --package cutefish-release --rename \
    --divert /usr/lib/os-release.debian --add /usr/lib/os-release
```

with `cutefish-release.postrm` removing it. Consequences, all of which must be true before wave 6:

1. Renaming the package while a `cutefish-release` divert is registered leaves an **orphan divert**
   on `/usr/lib/os-release` owned by a package that is no longer installed; `dpkg-divert --list` then
   shows a divert nothing will remove, and `base-files` upgrades keep the diverted path forever.
   Therefore: `mori-release.preinst` must `--add --rename` under the *new* name (divert registration
   is idempotent), and the old package's `postrm remove` must `--remove` **only when the divert is no
   longer needed by the new package** — which in practice means the old `postrm` gains a check for
   whether `mori-release` is installed, or the divert is left registered and `mori-release` adopts it
   by name in a follow-up upload. Either way this is a deliberate script change, not a rename.
2. `/usr/lib/os-release` is already Mori's content (`ID=mori`, `ID_LIKE=debian`,
   `PRETTY_NAME="Mori OS @VERSION@ (trixie)"`), so an installed system *identifies* as Mori while the
   package that made it so is still named `cutefish-release`. That mismatch is exactly what the
   transitional resolves; nothing else should be inferred from `ID=mori` about the package set.
3. The package also installs the APT source that points at the repository and
   `/etc/modprobe.d/cutefish-nouveau-atomic.conf` (from `cutefish-desktop`'s file list). The
   modprobe drop-in is a *file* name; renaming it is a kernel-behaviour change and belongs with the
   compositor's DRM requirements, not with this migration.

## 8. Verification: what has to be run before any wave is declared done

For each wave, all of the following, on both amd64 and arm64:

1. **Build both spellings from one source.** The same upstream commit must produce `cutefish-x` and
   `mori-x` in the same run so that `dpkg -L` diffs to nothing; this is a real property of the tree
   (a rename in `debian/rules` produces a different `dh` install directory), and it is the cheapest
   proof that no file moved.
2. **Fresh install.** `debootstrap trixie` → `apt install mori-<wave>` → `dpkg -V` clean,
   `dpkg --audit` empty, `update-desktop-database`/`gtk-update-icon-cache` exit 0.
3. **Upgrade from an existing install.** Start from the *last nightly that carries only old names*
   (`cutefish-desktop` installed), then `apt-get dist-upgrade` against the new archive. This is the
   case that a `Provides`-only change silently breaks, and it is the case the current CI never
   exercises: the `Install` job of run 51842616029 installed 27 Mori `.deb` per arch **into a fresh
   Debian trixie**, and it still does not verify signatures — its output is `Ign:1 file:/repo
   trixie-nightly InRelease`, because `mori-packaging/.github/workflows/build.yml` line 533-534
   never passes `signed-by=/repo/mori.asc`. A rename series must not be judged by that job.
4. **Reverse-dependency resolution.** A synthetic third-party package with
   `Depends: cutefish-toolkit (>= 1.0)` and one with `Depends: cutefish-framework (>= 1.0)` must install from
   the mixed archive with `apt-get -s install` showing the `mori-*` package being pulled in — and
   with the transitional published, the same test must show it resolving *through* the transitional.
5. **Removal and purge.** `apt remove mori-x` must not leave `cutefish-x` installed and orphaned;
   `apt purge` must remove the files once, not twice, and `dpkg-divert --list` must be empty of
   entries owned by neither package.
6. **Session boot in a VM.** The metapackage installs, the display manager starts, the session
   appears in the greeter under `Mori OS (Wayland)`, panels are visible (`OnlyShowIn` matching
   survives), and a translated session (`LANG=fr_FR.UTF-8`) shows the re-synced catalogues. This is
   the only step that proves the `po/` msgid re-sync actually landed.
7. **The ISO.** `mori-packaging`'s ISO workflow builds with the renamed metapackage and the image
   boots. Until then the only images that exist are upstream-based ones, and they are not Mori
   releases.

Rolling back a wave: because the real package keeps its files under their original paths, the old
name's last version is still installable. Rollback is
`apt-get install cutefish-x=<LAST-OLD-VERSION>` **plus removing `mori-x` in the same transaction**,
which is what the `Breaks` version bound permits; a plain `apt-get -f install` will not do it, since
the transitional `Depends` on the new name. That is why the bound in §3 is
`Breaks: cutefish-x (<< FIRST-MORI-VERSION)` and not an unconditional `Breaks`: the unconditional form
makes rollback unresolvable, which for a desktop metapackage means an unbootable graph, not a
warning.

## 9. What this plan cannot answer

- **There is no published Mori archive yet.** The `Publish` job of run 51842616029 was *skipped*
  (0 steps) and `Repository` restored nothing (`0` `Cache restored from key` lines), so
  `PUBLISHED` and `BUCKET` are empty and nothing in this document has been tested against a real
  upgrade. Wave 1 cannot start before Mori publishes an archive at all.
- **Versioning policy is undecided.** `FIRST-MORI-VERSION` needs the project's version-and-changelog
  policy, which is the owner's call: the tree currently emits
  `1.0+git<timestamp>.<commit>+ci<timestamp>` for `cutefish-desktop` and
  `1.0~git<timestamp>.<commit>-1+ci<timestamp>` for `mori-plymouth-theme` — two shapes for one
  nightly, which any `Breaks`/`Provides` version bound inherits.
- **No reverse-dependency data outside the archive.** Which third parties depend on
  `cutefish-*` by name is unknown until an archive exists to query; the plan therefore ships
  transitional packages rather than assuming `Provides` alone is enough.
- Signing: the APT key `mori.asc` is referenced by the install job's path but not used by it, and
  publishing an archive for real is an owner action with an owner-held key.
