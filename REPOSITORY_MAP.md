# Mori OS Repository Map

The authoritative mapping between the migrated repositories under
[github.com/Morii-OS](https://github.com/Morii-OS) and the upstream projects at
[github.com/cutefishos](https://github.com/cutefishos).

Every figure in this file comes from actual inspection, not from a plan: commit, branch and tag
counts were measured on the migrated repositories and compared ref-by-ref against upstream on
2026-12-24. The organisation totals (29 upstream, 27 Mori) were counted again through the API on
2026-12-25. The organisation held **30** repositories when counted again on 2026-12-27: the 27
above, plus `mori-boot-theme` and `.github` created on 2026-12-25 and **`mori-website`**, created
2026-12-26 and added to the table below because it is now the published home of the website.
Only `mori-website` has GitHub Pages enabled, and all 30 now carry an explicit repository
`homepage`. Verification method and results: [MIGRATION_STATUS.md](MIGRATION_STATUS.md).

Upstream currently publishes **29** repositories. **25** of them map onto a Mori repository.
**4** have no Mori destination yet (`plymouth-theme`, `looks`, `.github`, `cutefishos.github.io`)
— the last of those is now moot as a destination, because Mori's site publishes its build output
through GitHub Pages from `mori-website` instead of a second repository, and `mori-boot-theme`
exists, so `plymouth-theme` is a packaging question rather than a missing repository.
**3** Mori repositories have no upstream equivalent: `mori-screenshot`, `mori-documentation` and
`mori-website`.

## Core desktop

| Mori repository | Upstream repository | Purpose | Build dependencies (from `packaging/debian/*/debian/control`) | License | Commits | Branches | Tags | Status |
|---|---|---|---|---|---:|---:|---:|---|
| [mori-compositor](https://github.com/Morii-OS/mori-compositor) | `cutefish-compositor` | Wayland compositor, window manager, renderer, desktop shell, menu bar, dock, launcher, lock screen and login greeter | `mori-toolkit`, `mori-framework` | BSD-3-Clause (+ Apache-2.0, Chromium, Sommelier notices for derived code) | 649 | 2 | 0 | migrated |
| [mori-toolkit](https://github.com/Morii-OS/mori-toolkit) | `cutefish-toolkit` | C++20 UI toolkit drawing with Skia; also the base library daemons use on their own | none (fetches pinned Skia) | BSD-3-Clause | 366 | 2 | 0 | migrated |
| [mori-framework](https://github.com/Morii-OS/mori-framework) | `cutefish-framework` | Clients of system services, the file library, PDF documents | `mori-toolkit` (fetches pinned PDFium) | BSD-3-Clause | 358 | 1 | 5 | migrated |
| [mori-core](https://github.com/Morii-OS/mori-core) | `cutefish-core` | The session (`cutefish-session`), the app runtime, the services daemon, polkit agent, privacy service, screen recorder | `mori-toolkit`, `mori-framework` | BSD-3-Clause | 612 | 1 | 7 | migrated |
| [mori-display-manager](https://github.com/Morii-OS/mori-display-manager) | `cutefish-dm` | Display manager: starts the greeter, talks greetd's protocol, runs PAM, hands over the VT | `mori-toolkit` | BSD-3-Clause | 43 | 1 | 0 | migrated |

## Native applications

| Mori repository | Upstream repository | Purpose | Build dependencies | License | Commits | Branches | Tags | Status |
|---|---|---|---|---|---:|---:|---:|---|
| [mori-files](https://github.com/Morii-OS/mori-files) | `filemanager` | File manager; its daemon also draws the desktop, the desktop icons and the file dialogs | `mori-toolkit`, `mori-framework` | BSD-3-Clause | 943 | 2 | 7 | migrated |
| [mori-settings](https://github.com/Morii-OS/mori-settings) | `settings` | System Settings | `mori-toolkit`, `mori-framework` | BSD-3-Clause | 844 | 2 | 7 | migrated |
| [mori-terminal](https://github.com/Morii-OS/mori-terminal) | `terminal` | Terminal emulator, statically linked against libghostty-vt 1.0.1 | `mori-toolkit`, `cutefish-ghostty-vt-dev` | MIT | 346 | 1 | 3 | migrated |
| [mori-text-editor](https://github.com/Morii-OS/mori-text-editor) | `text-editor` | Plain-text editor | `mori-toolkit` | BSD-3-Clause | 61 | 1 | 0 | migrated |
| [mori-preview](https://github.com/Morii-OS/mori-preview) | `preview` | Image and PDF viewer | `mori-toolkit`, `mori-framework` | BSD-3-Clause | 156 | 1 | 0 | migrated |
| [mori-video-player](https://github.com/Morii-OS/mori-video-player) | `video-player` | Video player built on libmpv | `mori-toolkit`, libmpv | BSD-3-Clause | 74 | 1 | 0 | migrated |
| [mori-calendar](https://github.com/Morii-OS/mori-calendar) | `calendar` | Calendar and reminders | `mori-toolkit` | BSD-3-Clause | 58 | 1 | 0 | migrated |
| [mori-calculator](https://github.com/Morii-OS/mori-calculator) | `calculator` | Calculator | `mori-toolkit` | BSD-3-Clause | 37 | 1 | 3 | migrated |
| [mori-clock](https://github.com/Morii-OS/mori-clock) | `clock` | World clocks, alarms, stopwatch, timers | `mori-toolkit` | BSD-3-Clause | 132 | 1 | 0 | migrated |
| [mori-disk-utility](https://github.com/Morii-OS/mori-disk-utility) | `disk-utility` | Disks, partitions, volumes, disk images | `mori-toolkit` | BSD-3-Clause | 149 | 1 | 0 | migrated |
| [mori-system-monitor](https://github.com/Morii-OS/mori-system-monitor) | `system-monitor` | Resource usage and process management | `mori-toolkit` | BSD-3-Clause | 76 | 1 | 0 | migrated |
| [mori-screenshot](https://github.com/Morii-OS/mori-screenshot) | *none* | Reserved for a standalone screenshot application | — | — | 1 | 1 | 0 | **no upstream equivalent — README only, no code** |

## System and infrastructure

| Mori repository | Upstream repository | Purpose | Build dependencies | License | Commits | Branches | Tags | Status |
|---|---|---|---|---|---:|---:|---:|---|
| [mori-installer](https://github.com/Morii-OS/mori-installer) | `cutefish-installer` | Copies the live system onto a disk | `mori-toolkit` | BSD-3-Clause | 26 | 1 | 0 | migrated |
| [mori-os](https://github.com/Morii-OS/mori-os) | `cutefish` | Central project repository: vision, architecture, documentation and status. Upstream, this repository *is* the documentation source published at cutefish.org/docs | none (docs site workflow) | BSD-3-Clause | 26 | 1 | 0 | migrated |
| [mori-xdg-desktop-portal](https://github.com/Morii-OS/mori-xdg-desktop-portal) | `xdg-desktop-portal-cutefish` | Portal backend: settings, file chooser, idle inhibition, screen cast | `mori-toolkit` | BSD-3-Clause | 34 | 1 | 0 | migrated |
| [mori-qt-plugins](https://github.com/Morii-OS/mori-qt-plugins) | `qt-plugins` | Qt 6 platform theme and image formats (dark mode, system fonts and icons, the file chooser, SVG/HEIF/AVIF/JPEG XL) | none (Qt 6) | BSD-3-Clause | 86 | 1 | 4 | migrated |
| [mori-computer-use](https://github.com/Morii-OS/mori-computer-use) | `cutefish-computer-use` | MCP server letting agent applications see and use the desktop with user consent | none (Rust + Cargo) | BSD-3-Clause | 10 | 1 | 0 | migrated |
| [mori-webkit](https://github.com/Morii-OS/mori-webkit) | `cutefish-webkit` | Web engine: a WebKit port rendering with Skia into DMA-BUFs | none | **no `LICENSE` file in the repository**; WebKit's per-file licenses apply (mostly BSD-2-Clause, LGPL-2.1, plus Apache-2.0 pdfjs) | 25 | 1 | 0 | migrated, **license action required** |
| [mori-icon-theme](https://github.com/Morii-OS/mori-icon-theme) | `icons` | Default icon theme | none | GPL-3.0 | 84 | 1 | 7 | migrated |
| [mori-wallpapers](https://github.com/Morii-OS/mori-wallpapers) | `wallpapers` | Default wallpapers | none | Unsplash photograph license; GitHub detects `NOASSERTION` | 24 | 1 | 4 | migrated, **redistribution limits apply** |
| [mori-packaging](https://github.com/Morii-OS/mori-packaging) | `packaging` | Debian packaging for every component, the APT repository workflow, and the live ISO | native (no source checkout) | **no `LICENSE` file in the repository** | 132 | 1 | 0 | migrated, **license action required** |
| [mori-documentation](https://github.com/Morii-OS/mori-documentation) | *none* | Still reserved, and no longer the website. The website and its source live in [mori-website](https://github.com/Morii-OS/mori-website); the documentation *source* lives in `mori-os/docs/`, and upstream's `cutefishos.github.io` is a build-output repository pushed automatically on deploy, not a source. Its repository description still says it is reserved to become the site — stale | — | — | 1 | 1 | 0 | **README only, no code — description needs an owner's correction or the repo needs archiving** |
| [mori-website](https://github.com/Morii-OS/mori-website) | *none* | **The Mori OS website: its source, its generator and its publisher.** A zero-dependency Node generator (`build/build.mjs`), its own build gate (`build/verify.mjs`), and `.github/workflows/deploy.yml`, which builds on every push to `main` and publishes the artifact through `actions/deploy-pages`. Live at [https://morii-os.github.io/mori-website/](https://morii-os.github.io/mori-website/) — seven routes, two appearances, Pages source `build_type: workflow` | none (Node >= 20 standard library) | **no `LICENSE` file in the repository** | 18 | 2 | 0 | **published**, `main` = `b328af4` on 2026-12-27; **licence file action required** |

## Upstream repositories with no Mori destination

These exist upstream and matter to a complete system, but none of the 27 Mori repositories is an
obvious home for them. They are **not** dropped — they are unmapped, and each needs a decision.

| Upstream repository | What it is | Commits | Recommendation |
|---|---|---:|---|
| `plymouth-theme` | The boot splash background shown by Plymouth | 1 | Still no Mori home, and now a **documented build gap** rather than a missing piece: `mori-packaging/debian/plymouth-theme/MISSING.md` is what tells `build.sh` and CI to leave it out with a reason. GitHub reports no license for it and its README's GPLv3 claim has no text behind it, so copying the artwork is the part to settle, not creating the repository. Needs an approved Mori boot-theme repository or Mori-original artwork. |
| `looks` | Community looks for the desktop | 1 | No Mori home yet. Decide later whether Mori carries a curated equivalent. |
| `.github` | Organization default community health files (`profile`/`SECURITY`/templates) | 1 | Add the equivalent to the Mori organization. Organization-level, not a component. |
| `cutefishos.github.io` | The *built* cutefish.org site, pushed automatically on every deploy — verified as output: 19 root entries (`_astro/`, `index.html`, `sitemap-*.xml`, `rss.xml`, `CNAME`, `.nojekyll`) with no `package.json`, `astro.config.mjs` or `src/` anywhere, ~21 MB | 1 | Do not migrate as source. When Mori's documentation site exists, its build output will have its own repository. |

## Packaging-only components with no source repository

`mori-packaging` builds two things that are not source repositories in either organization. Both
are still required by the build.

| Packaging component | What it is | Where the code comes from |
|---|---|---|
| `cutefish-desktop` | Metapackage pulling in the whole desktop, plus `cutefish-release`, which installs the system's `/usr/lib/os-release` and the APT source that points at the Cutefish repository | Written inside `packaging` (native Debian package, no checkout) |
| `cutefish-ghostty-vt` | The static libghostty-vt 1.0.1 that `mori-terminal` links, found as the pkg-config module `cutefish-ghostty-vt` | Pinned upstream release tarballs from [ghostty-org/ghostty](https://github.com/ghostty-org/ghostty), verified against minisign signatures, built with Zig 0.17.1 |

## Renamed, not renamed

Nine upstream repositories are renamed in the move because the Mori name is longer or clearer.
The rename applies to the **repository name only** — never to the binary names, D-Bus names,
CMake targets or package names inside, which still say `cutefish`.

Counted another way, the rename is total: of the 25 migrated repositories, **none** keeps the name
upstream uses, and the 23 that a build checks out are each spelled differently in `versions`, on
disk and on GitHub. That is why `mori-packaging/project-map` exists — it pairs the `versions` name
with the checkout directory for all 23, and `build.sh`, `project-source.sh` and `name-bridge.sh` all
read it. A build never resolves a Mori repository by the name in this table.

| Upstream | Mori | Note |
|---|---|---|
| `cutefish-dm` | `mori-display-manager` | binary is still `cutefish-dm` |
| `filemanager` | `mori-files` | binary is still `cutefish-filemanager` |
| `xdg-desktop-portal-cutefish` | `mori-xdg-desktop-portal` | D-Bus name unchanged |
| `settings` | `mori-settings` | binary is still `cutefish-settings` |
| `text-editor` | `mori-text-editor` | |
| `disk-utility` | `mori-disk-utility` | |
| `system-monitor` | `mori-system-monitor` | |
| `icons` | `mori-icon-theme` | the theme directory is still named `Cutefish` |
| `cutefish` | `mori-os` | |

## Totals

- 27 Mori repositories inspected: all 27 existed and all 27 were **completely empty** (GitHub
  returned HTTP 409 `Git Repository is empty`) before the migration, so no destination work was at
  risk and nothing was overwritten.
- 25 repositories migrated with full history: **5,351 commits**, 29 branches and 47 tags preserved.
- 25 of 25 verified ref-by-ref identical to upstream — every branch and tag name and SHA matched,
  with no extra refs introduced.
- 2 Mori repositories have no upstream code to migrate. Both carry a README-only commit
  explaining why, and no source code: `mori-screenshot` (`7a30a94`), `mori-documentation`
  (`3f1d43e`).
- A third Mori repository has no upstream equivalent either, and it is not part of the migration
  totals above: **`mori-website`**, created 2026-12-26, holds the website — source, generator and
  publish workflow — and is live at [https://morii-os.github.io/mori-website/](https://morii-os.github.io/mori-website/).
  `mori-documentation` is therefore *not* the website's home, whatever its repository description
  still says. Website ownership, checks and the publishing gate:
  [docs/WEBSITE.md](docs/WEBSITE.md).
- 0 migrations skipped, 0 conflicts, 0 force-pushes.
- 7 branding pull requests are open against `main` and none is merged:
  [mori-os#1](https://github.com/Morii-OS/mori-os/pull/1),
  [mori-packaging#1](https://github.com/Morii-OS/mori-packaging/pull/1),
  [mori-files#1](https://github.com/Morii-OS/mori-files/pull/1),
  [mori-settings#1](https://github.com/Morii-OS/mori-settings/pull/1),
  [mori-core#1](https://github.com/Morii-OS/mori-core/pull/1),
  [mori-installer#1](https://github.com/Morii-OS/mori-installer/pull/1),
  [mori-compositor#1](https://github.com/Morii-OS/mori-compositor/pull/1).
  The `Commits`/`Branches` columns above still describe the migration result on `main`; each
  pull request branch adds one or two commits on top.
