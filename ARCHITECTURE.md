# Mori OS Architecture

How Mori OS is put together, and — just as important — which names hold the system together and
must not be treated as branding.

Mori OS inherits Cutefish's architecture unchanged. This document describes the system as it is now
built from the Mori repositories. Where Mori intends to diverge, that is stated as intent, not as
fact. The upstream description is at
[docs/architecture.md](docs/architecture.md), which remains the more detailed reference for the code.

## Design principles inherited from the foundation

- **One compositor.** The desktop runs only on Mori's own Wayland compositor. Window management,
  rendering, input, the lock screen, the login screen and the whole shell live in that one process.
  There is no X11 session and no support for other compositors.
- **One toolkit.** Every program, from the shell to the calculator, draws with the Skia-based C++20
  toolkit. It is written for this compositor and this design, which is what keeps it small.
- **Own protocols, version 1.** What standard Wayland protocols cannot express is expressed by
  private `cutefish_*` protocol interfaces. Their XML lives in the compositor and the toolkit carries
  an identical copy of the ones it uses.
- **No desktop frameworks underneath.** No KDE Frameworks, Plasma, KWin, GNOME or GIO. Standard
  system services — systemd, D-Bus, NetworkManager, BlueZ, UPower, PipeWire, polkit, PackageKit —
  are reached directly through Mori's own clients.
- **Third-party applications fit in.** GTK, Qt, Chromium and Electron applications run as ordinary
  Wayland clients, X11 applications through Xwayland, sandboxed applications through the portal.
- **Everything installs into `/usr`.** A prefix other than `/usr` does not work, because the session
  and the compositor start and trust their programs by their `/usr/bin` paths.

## Component map

```
                    +--------------------+
   hardware / KMS ->|  mori-compositor   |  Wayland compositor, WM, renderer,
                    |  (shell, lock,     |  menu bar, dock, launcher, lock,
                    |   login greeter)   |  login greeter, screenshot UI
                    +---------+----------+
                              | uses
                    +---------v----------+       +---------------------+
                    |   mori-framework   | ----> |     mori-toolkit    |  C++20 + Skia
                    | service clients,   | uses  | UI toolkit + base   |  (fetches pinned Skia)
                    | file lib, PDF      |       | library for daemons |  (fetches pinned PDFium)
                    +---------+----------+       +----------+----------+
                              |                             |
        +---------------------+-----------------------------+---------------------+
        |                     |                             |                     |
+-------v-------+     +-------v--------+            +-------v-------+     +-------v--------+
|   mori-core   |     |   mori-files   |            |  mori-settings|     | other apps     |
| session, app  |     | file manager + |            |  system       |     | terminal, text |
| runtime,      |     | desktop icons, |            |  settings     |     | editor, preview|
| services,     |     | file dialogs   |            |               |     | video player,  |
| polkit agent, |     |                |            |               |     | calendar, clock|
| privacy,      |     |                |            |               |     | calculator,    |
| screen record |     |                |            |               |     | disk utility,  |
+---------------+     +----------------+            +---------------+     | system monitor |
                                                                          +----------------+

  mori-display-manager  root daemon on the system bus; starts the greeter (the compositor
                        run as `--login` on VT1), speaks greetd's protocol, runs PAM through
                        cutefish-dm-helper, hands the VT over to the session on VT2.

  mori-xdg-desktop-portal  portal backend: settings, file chooser, idle inhibition, screen cast.
  mori-qt-plugins          Qt 6 platform theme + image formats for third-party Qt applications.
  mori-webkit              WebKit port rendering with Skia into DMA-BUFs.
  mori-computer-use        MCP server for agent applications, with explicit user consent.
  mori-icon-theme          the default icon theme.
  mori-wallpapers          the default wallpapers.
  mori-installer           copies the live system onto a disk.
  mori-packaging           Debian packaging for every component, the APT repository workflow,
                           the live ISO. No component carries its own packaging.
  mori-os                  this repository: project documentation and the workspace root.
```

The build-time dependency chain, read out of `mori-packaging/debian/*/debian/control`, is short and
strictly layered:

```
mori-toolkit  ->  mori-framework  ->  mori-core, mori-compositor, mori-files, mori-settings,
                                      mori-preview, mori-xdg-desktop-portal
mori-toolkit  ->  everything else that is an application
mori-terminal ->  cutefish-ghostty-vt-dev  (static libghostty-vt, pinned release)
```

## Runtime picture

### Login

`mori-display-manager` is a root daemon on the system bus (`org.cutefish.DisplayManager`). It starts
the login screen, which is the compositor itself started as `cutefish-compositor --login` on VT1, and
talks to it over greetd's protocol. On login it starts `cutefish-dm-helper`, which runs PAM and then
the chosen session. Because the user's home may be closed or encrypted, the display manager keeps a
world-readable copy of the chosen wallpaper under `/var/lib/cutefish-dm/`.

### The session

`cutefish-session` starts the desktop in a fixed order:

1. the compositor, given the Wayland socket name, a ready pipe and a shell control socket;
2. once the compositor is ready, the session daemons — `cutefish-appruntime` first, because it owns
   every application start, then `cutefish-services`;
3. once `org.cutefish.Services` is on the bus, the desktop: `cutefish-filemanager --daemon` drawing
   the desktop icons, and `cutefish-polkit-agent`;
4. autostart entries, through the app runtime.

Supervision is per-process with backoff: restart one second after the first exit, two seconds more
for each subsequent restart, at most five times; a process that stayed up 30 seconds starts a fresh
count. The compositor is the exception — when it exits, the session ends, since there is no display
left.

### Applications

Nothing in the desktop forks applications directly. The dock, the launchpad, the file manager,
notifications and agents all ask `cutefish-appruntime` (`org.cutefish.AppRuntime`), which starts each
application as its own child in a systemd scope of its own. The runtime therefore knows which
application every process belongs to, so it can quit it and reopen it after a crash.

## Branding versus technical identifiers

This is the central rule of the Mori migration, and it is the reason a blanket rename is forbidden
here.

A survey of the migrated source counted **20,934** case-insensitive occurrences of `cutefish` across
the 25 migrated repositories. Almost none of them are branding. Measured breakdown:

| Category | Occurrences | Examples | Decision |
|---|---:|---|---|
| **1. User-facing branding** | small, targeted | `os-release` `NAME`/`PRETTY_NAME`, the Settings About page label, the session entry name, installer window titles, notification server name, CLI descriptions | **Change to Mori** |
| **2. Internal technical identifiers** | 1,827 | `org.cutefish.*` D-Bus names and object paths, `cutefish_*` Wayland protocol interfaces, `cutefish::` C++ namespaces, `#include <Cutefish/...>`, `cutefish.shell.*` preference files, `/usr/share/cutefish`, the icon theme directory name `Cutefish` | **Preserve.** These are the interfaces the desktop talks to itself with, and third-party theme and preference data reference them by string |
| **3. Package and build dependency names** | 2,116 | `cutefish-toolkit` in `Build-Depends`, CMake package and target names, the `cutefish-ghostty-vt` pkg-config module, binary names in `Exec=` lines, `.install` and `.service` files | **Preserve.** Renaming packages is a distribution-level migration that must land with the APT repository that provides them, or every existing build and install breaks |
| **4. Translation catalogs** | 4,123 | `po/*.po` msgid and translator metadata containing "Cutefish" | **Follow category 1 automatically.** Editing `.po` files by hand goes stale; msgids change in source and catalogs are regenerated |
| **5. Upstream attribution and licensing** | 65 in `LICENSE`/`copyright`, plus 26–83 upstream URL references per repository | `Copyright: Reion Wong`, `Source: https://github.com/cutefishos/...`, `github.com/cutefishos` links | **Preserve always.** These are legal notices and provenance, not branding |
| **6. Application-visible identifiers** | per app | desktop file names such as `cutefish-filemanager.desktop`, `StartupWMClass`, app IDs matched by the compositor and the dock | **Preserve.** Renaming a desktop file breaks icon lookup, dock matching and the app runtime's desktop-entry resolution |

Notably, the survey found **zero** AppStream/metainfo XML files in any upstream application, so
software-center-style branding does not exist as a surface yet.

### The one place branding and identifiers genuinely collide

`ID=cutefish` in `/usr/lib/os-release` is *both* the system's identity and a live behavioral switch.
Two components read it:

- `mori-files` — `readIsCutefishSystem()` in `src/core/config.cpp`, which gates showing `/Applications`
  (`src/model/places.cpp:100`) and treating directories as application bundles
  (`src/core/lister.cpp:77`, `src/app/application.cpp:225`);
- `mori-settings` — `isCutefishSystem()` in `src/pages/about/aboutinfo.cpp:63`, which decides whether
  the About page shows a "Running on {system}" line.

Both compare the literal string `cutefish`. Changing `ID` without changing them would silently make
Mori OS behave like a foreign desktop: no `/Applications`, no bundle handling. So the migration is
done as one deliberate change, not as a rename:

1. both checks accept `cutefish` **and** `mori` — so the code is correct whichever the running system
   declares, and the change is safe to merge in any order;
2. `mori-packaging` then sets `ID=mori`, with `ID_LIKE=debian` and `VERSION_CODENAME=trixie` kept so
   the system stays Debian-compatible and the installer's `plan::codename()` parsing — which is the
   only thing the installer reads out of `os-release` — continues to work.

Package names, D-Bus names and protocol interfaces are unchanged by that step; they remain in
category 2 until a designed compatibility migration is planned and tested.

## Where Mori's own code will live

Mori is not a rebrand, so the interesting question is where new work goes:

| Goal | Repository | Why |
|---|---|---|
| Window animations, effects, shell interactions, menu bar, dock, launcher | `mori-compositor` | The shell is drawn inside the compositor; visual polish of the desktop is nearly always a change here |
| Widgets, drawing, text, theming primitives, animation curve | `mori-toolkit` | Shared by every application; a change here moves the whole system's feel at once |
| New or redesigned applications | `mori-settings`, `mori-files`, … | One repository per application, as upstream |
| A Mori screenshot application | `mori-screenshot` | Currently empty; would need to be written, not copied |
| Boot splash | *needs a repository* | `plymouth-theme` has no Mori destination yet |
| Packaging, APT, ISO, signing, release infra | `mori-packaging` | Everything installable is defined here |
| Project documentation | `mori-os` (`docs/`) and `mori-documentation` if a separate site is wanted | |

## Build system

`mori-packaging` is the only repository that knows how to turn sources into something installable:

- `debian/<component>/debian/` holds the packaging for each component; the components themselves
  carry none.
- `versions` pins the upstream version of every project, and `debian/build.sh` checks that the
  Debian changelogs follow it.
- `debian/build.sh` builds source and binary packages from the component checkouts **sitting next to
  the packaging checkout**, in dependency order derived from `Build-Depends`/`Depends`, from each
  checkout's committed `HEAD`. Native packages (the desktop metapackage) build from packaging alone;
  `cutefish-ghostty-vt` builds from pinned, minisign-verified release tarballs.
- `debian/publish.sh` lays built packages out as an APT suite, optionally `--sign`ing with the
  default GnuPG key; `debian/fetch-published.sh` downloads an existing publish to keep it in the pool.
- `iso/` is a `live-build` configuration: `package-lists/desktop.list.chroot` selects the desktop,
  `config/archives/` pins the APT repository and its key, `config/bootloaders/` configures GRUB
  (with a `themes/cutefish` theme) and isolinux, `config/hooks/` runs the post-build steps, and
  `includes.chroot` supplies the release artwork and the fastfetch configuration.
- GitHub Actions: `build.yml` builds packages on push and nightly at 18:00, comparing each project's
  `HEAD` against the published `dists/<suite>/commits` file so only what changed is rebuilt;
  `iso.yml` builds amd64 and arm64 images in a privileged Debian trixie container, checksums and
  attests them, and uploads to object storage; `pages.yml` publishes the download site.

## What is not true yet

To keep this document honest: there is no Mori APT repository, no Mori signing key, no Mori ISO, no
Mori boot theme, no Mori application icon set, and the Mori Bloom artwork is not yet in any
repository. The install path today is still upstream's. [ROADMAP.md](ROADMAP.md) is the plan to
change that, in order.
