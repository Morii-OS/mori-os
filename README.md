# Mori OS

*Bloom into your world.*

Mori OS is a personal Linux operating system, developed by [mockifylab](https://github.com/mockifylab)
and built on the [Cutefish](https://github.com/cutefishos) desktop. Its goal is a polished,
modern, macOS-inspired Linux desktop: one cohesive desktop environment, a consistent set of
native applications, thoughtful system integration, and a design language of its own.

Mori OS is **not** a rename of Cutefish and it is not a fork made in anger. Cutefish supplies the
foundation — the Wayland compositor, the Skia toolkit, the system services and the applications —
and Mori OS is the place where that foundation grows an identity of its own: branding, packaging,
its own repositories, and eventually its own installable image.

> **Status: foundation phase.** The source repositories are migrated and complete upstream history
> is preserved. The desktop you get from these repositories today is still the Cutefish desktop,
> with the Mori OS name applied where it is safe to do so. No Mori installer, no Mori APT
> repository and no Mori ISO exist yet. See [MIGRATION_STATUS.md](MIGRATION_STATUS.md).

## Where the name Mori comes from

`Mori` is the brand. The desktop components keep their `cutefish-*` technical identifiers —
D-Bus names (`org.cutefish.*`), Wayland protocol interfaces (`cutefish_*`), C++ namespaces
(`cutefish::`), package names and install paths — because those are the interfaces the desktop
talks to itself with. Renaming them is a separate, deliberate compatibility migration, not a
find-and-replace. The full policy is in [ARCHITECTURE.md](ARCHITECTURE.md#branding-versus-technical-identifiers).

## What is here

Mori OS is made of the components below. Every one of them is a repository under
[github.com/Morii-OS](https://github.com/Morii-OS), migrated from the matching upstream project with
its commit history, branches and tags intact.

| Layer | Mori repositories |
|---|---|
| Desktop | `mori-compositor`, `mori-toolkit`, `mori-framework`, `mori-core`, `mori-display-manager` |
| Applications | `mori-files`, `mori-settings`, `mori-terminal`, `mori-text-editor`, `mori-preview`, `mori-video-player`, `mori-calendar`, `mori-calculator`, `mori-clock`, `mori-disk-utility`, `mori-documentation`, `mori-screenshot` |
| System | `mori-xdg-desktop-portal`, `mori-qt-plugins`, `mori-computer-use`, `mori-webkit`, `mori-installer` |
| Identity | `mori-icon-theme`, `mori-wallpapers`, `mori-packaging` |
| Project | `mori-os` (this repository) |

The exact one-to-one mapping, with purpose, dependencies, license and migration state for each
repository, is [REPOSITORY_MAP.md](REPOSITORY_MAP.md).

## Highlights inherited from the foundation

These are Cutefish's achievements, not Mori's. They are listed because Mori OS builds on them.

- **One compositor.** `mori-compositor` is a Wayland compositor that also draws the menu bar, the
  dock, the launcher, the lock screen and the login greeter. There is no X11 session.
- **One toolkit.** `mori-toolkit` is a C++20 UI toolkit drawing with Skia, used by every component
  from the shell to the calculator.
- **No desktop frameworks underneath.** No KDE Frameworks, no Plasma, no KWin, no GNOME, no GIO.
  Standard system services — systemd, D-Bus, NetworkManager, BlueZ, UPower, PipeWire, polkit,
  PackageKit — are reached through Mori's own clients.
- **Third-party applications still fit in.** GTK, Qt, Chromium and Electron apps run as ordinary
  Wayland clients, X11 apps through Xwayland, sandboxed apps through `mori-xdg-desktop-portal`.

## Building it

Mori OS is built the same way its foundation is: a workspace of component checkouts next to the
`mori-packaging` repository. The authoritative instructions are
[docs/building.md](docs/building.md) — currently upstream's — and the Mori-specific remote layout is
described in [DEVELOPMENT_SETUP.md](DEVELOPMENT_SETUP.md).

Short version, from a workspace that holds the checkouts as siblings:

```shell
mkdir -p ~/Projects/Mori-OS && cd ~/Projects/Mori-OS
git clone https://github.com/Morii-OS/mori-os.git
git clone https://github.com/Morii-OS/mori-packaging.git
git clone https://github.com/Morii-OS/mori-toolkit.git
git clone https://github.com/Morii-OS/mori-framework.git
# the two libraries fetch their pinned third-party trees first:
mori-toolkit/scripts/fetch-skia.sh
mori-framework/scripts/fetch-pdfium.sh
# build.sh resolves each project's checkout through mori-packaging/project-map:
mori-packaging/debian/build.sh cutefish-toolkit cutefish-framework
```

No symlink step is needed: `project-map` pairs every `versions` name with the Mori directory, and
`./debian/build.sh --map` prints the whole table with each checkout's commit.

The full mapping — including the three `versions` entries that have no Mori checkout and the
boot-theme sources that do not exist yet — is in
[DEVELOPMENT_SETUP.md](DEVELOPMENT_SETUP.md#the-naming-mismatch-and-how-the-build-resolves-it-now).

Until `mori-packaging` publishes its own APT repository, the practical way to run this desktop
today is still Cutefish's own ISO or a source build following `docs/building.md`.

## Brand identity: Mori Bloom

The Mori Bloom symbol is a minimal, symmetrical four-petal flower — four rounded leaf-shaped
petals in muted sage and teal, on soft lavender and warm cream.

- Light backgrounds: dark monochrome flower.
- Dark backgrounds: white monochrome flower.
- Boot splash: full-colour Mori Bloom.
- Menu bar: small monochrome flower, no text.
- Application icon: rounded-square version.
- Organization avatar: flower symbol with the Mori OS wordmark.

The masters are committed in
[`mori-boot-theme`](https://github.com/Morii-OS/mori-boot-theme/tree/main/artwork/svg) —
`mori-bloom.svg`, the two monochrome symbolics and the lockup — and the rules they follow, with
the size and format of every surface that carries the brand, are
[the identity specification](https://github.com/Morii-OS/mori-boot-theme/blob/main/docs/IDENTITY.md).
The boot splash, the GRUB menu and the terminal banner are done and are Mori's own artwork. What
is not done is the artwork inside the running desktop: the menu bar, the lock screen, the login
screen, the application icons and the wallpapers still show upstream's, because those are source
changes rather than file moves. No repository other than `mori-boot-theme` carries a Mori Bloom
image today.

## Respecting where this came from

- Every migrated repository keeps its original `LICENSE` files, copyright headers and authorship.
  Nothing was stripped, and no commit history was rewritten.
- The upstream project remains the source of truth for the code it wrote. Mori repositories carry
  `upstream` remotes pointing at [github.com/cutefishos](https://github.com/cutefishos) and are
  re-synced from it.
- Licenses, notices and third-party acknowledgements are catalogued in [UPSTREAM_ATTRIBUTION.md](UPSTREAM_ATTRIBUTION.md).

Cutefish is an independent open-source project. Mori OS is a derivative work, is not affiliated
with it, and does not speak for it.

## Documentation

| Document | What it answers |
|---|---|
| [PROJECT_VISION.md](PROJECT_VISION.md) | What Mori OS is for and what it deliberately is not |
| [ARCHITECTURE.md](ARCHITECTURE.md) | How the system fits together, and what must not be renamed |
| [REPOSITORY_MAP.md](REPOSITORY_MAP.md) | Every Mori repository, its upstream, purpose, dependencies, status |
| [UPSTREAM_ATTRIBUTION.md](UPSTREAM_ATTRIBUTION.md) | Licenses, copyright, third-party code, obligations |
| [DEVELOPMENT_SETUP.md](DEVELOPMENT_SETUP.md) | Remotes, build workspace, the exact steps for the dev laptop |
| [MIGRATION_STATUS.md](MIGRATION_STATUS.md) | What was actually migrated, verified how, and what failed |
| [MORI-IDENTITY-INDEPENDENCE-REPORT.md](MORI-IDENTITY-INDEPENDENCE-REPORT.md) | Every upstream name in the organisation, classified, with what this pass changed and what it deliberately left |
| [PACKAGE_IDENTITY_MIGRATION.md](PACKAGE_IDENTITY_MIGRATION.md) | The Debian package rename: dependency order, transitionals, upgrade tests, rollback |
| [ROADMAP.md](ROADMAP.md) | The ordered plan from here to an installable Mori OS |
| [PHASE2-ACTION-LOG.md](PHASE2-ACTION-LOG.md), [PHASE3-ACTION-LOG.md](PHASE3-ACTION-LOG.md), [PHASE35-ACTION-LOG.md](PHASE35-ACTION-LOG.md) | What was actually run, command by command, with what passed and what was blocked |
| [PHASE4-FINAL-REPORT.md](PHASE4-FINAL-REPORT.md) | The one Phase 4 document to read first: the image, the installation, the six gates with their numbers, the pull-request decisions, what is still the owner's |
| [PHASE4-ARCHITECTURE.md](PHASE4-ARCHITECTURE.md), [PHASE4-IMPLEMENTATION-LOG.md](PHASE4-IMPLEMENTATION-LOG.md), [PHASE4-PACKAGING-INDEPENDENCE.md](PHASE4-PACKAGING-INDEPENDENCE.md), [PHASE4-DESIGN-SYSTEM.md](PHASE4-DESIGN-SYSTEM.md), [PHASE4-DESKTOP-INTEGRATION.md](PHASE4-DESKTOP-INTEGRATION.md), [PHASE4-INSTALLER.md](PHASE4-INSTALLER.md), [PHASE4-ISO-BUILD.md](PHASE4-ISO-BUILD.md), [PHASE4-VM-VALIDATION.md](PHASE4-VM-VALIDATION.md), [PHASE4-QUALITY-REPORT.md](PHASE4-QUALITY-REPORT.md), [PR-TRIAGE.md](PR-TRIAGE.md) | The Phase 4 record: the design it worked to, the runs in order, the package rename, the tokens, the session, the installer, the two images, the boots and the installation, the gate-by-gate measurement, and the inventory of every open pull request in the organisation |

## Feedback

Mori OS is currently a personal operating system. Issues are open on every repository for
discussion, and the organisation carries a
[contribution guide](https://github.com/Morii-OS/.github/blob/main/CONTRIBUTING.md), a
[support note](https://github.com/Morii-OS/.github/blob/main/SUPPORT.md), a
[security policy](https://github.com/Morii-OS/.github/blob/main/SECURITY.md) and a
[code of conduct](https://github.com/Morii-OS/.github/blob/main/CODE_OF_CONDUCT.md). What it does
not have yet is a support commitment or a release cadence: there is no published Mori release, no
Mori APT repository and no Mori ISO to download.

## License

Mori OS's own material in this repository is offered under the same BSD-3-Clause license as the
upstream project it descends from; see [LICENSE](LICENSE). Each component keeps its own license,
which may differ — `mori-terminal` is MIT, `mori-icon-theme` is GPL-3.0, `mori-wallpapers` is
photography under the Unsplash license, `mori-webkit` is a WebKit port under WebKit's own
licenses. The table of record is [UPSTREAM_ATTRIBUTION.md](UPSTREAM_ATTRIBUTION.md).
