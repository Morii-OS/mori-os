# Mori OS Roadmap

The ordered path from a migrated source tree to a Mori OS that boots, installs and updates as itself.
Each stage ends in something testable, and no stage is marked done until it actually exists.

Current position: **stage 0 complete, stage 1 in progress.**

## Stage 0 — Foundation and migration (complete)

- Inspect all 27 Mori repositories and the 29 upstream repositories.
- Migrate the 25 confirmed components with full history, branches and tags.
- Verify ref-for-ref and SHA-for-SHA equality with upstream.
- Establish `origin` = Mori, `upstream` = Cutefish on every clone.
- Write the mapping, architecture, attribution, development and status documents.

Evidence: [MIGRATION_STATUS.md](MIGRATION_STATUS.md).

## Stage 1 — Identity where it is safe (in progress)

Text-only branding changes that keep every intermediate state a working desktop. Done in reviewable
pull requests, never merged straight to `main`.

| Surface | Repository | State |
|---|---|---|
| `os-release` `NAME` / `PRETTY_NAME` / `ID` | mori-packaging | open: [mori-packaging#1](https://github.com/Morii-OS/mori-packaging/pull/1) |
| Compatibility reads of `ID=cutefish` | mori-files, mori-settings | open: [mori-files#1](https://github.com/Morii-OS/mori-files/pull/1), [mori-settings#1](https://github.com/Morii-OS/mori-settings/pull/1) — accept both `cutefish` and `mori` |
| Settings About page product name | mori-settings | open: [mori-settings#1](https://github.com/Morii-OS/mori-settings/pull/1) |
| Session entry shown by the display manager | mori-core | open: [mori-core#1](https://github.com/Morii-OS/mori-core/pull/1) |
| Installer window titles and warnings | mori-installer | open: [mori-installer#1](https://github.com/Morii-OS/mori-installer/pull/1) |
| Notification server name and vendor | mori-compositor | open: [mori-compositor#1](https://github.com/Morii-OS/mori-compositor/pull/1) |
| CLI program description | mori-settings | open: [mori-settings#1](https://github.com/Morii-OS/mori-settings/pull/1) |
| Organization avatar, descriptions, topics | GitHub settings | descriptions, topics and homepage applied to 27/27 repositories; avatar still upstream's |

Nothing in this table is merged. All seven pull requests are open against `main` and each is
`MERGEABLE`; the merge decision is the owner's. Details in
[MIGRATION_STATUS.md](MIGRATION_STATUS.md#9-branding-pull-requests-now-open).

Still to do in this stage, blocked or deliberate:

- **Mori Bloom artwork.** Not present in any Mori repository. Until the approved flower is committed,
  no change can swap an image. Needed for: `mori-icon-theme` application icons, the menu bar symbol,
  the Settings About logo, the boot splash, the ISO bootloader theme, the documentation and organization
  avatar. **This is the main blocker in the whole branding phase.**
- **Boot splash.** `plymouth-theme` has no Mori destination. **Needs approval to create
  `mori-boot-theme`**, then the full-colour Mori Bloom goes there.
- **Wallpapers.** Mori needs its own. Upstream's are Unsplash photographs by third-party
  photographers, which is a redistribution problem for an image as well as a branding one — see
  [UPSTREAM_ATTRIBUTION.md](UPSTREAM_ATTRIBUTION.md#obligations-mori-must-honour).
- **Deliberately preserved.** Every `org.cutefish.*` D-Bus name, `cutefish_*` Wayland interface,
  `cutefish::` namespace, `#include <Cutefish/…>` path, `/usr/share/cutefish` path, `cutefish-*`
  binary, desktop file name, CMake target and Debian package name. Reasoning and counts:
  [ARCHITECTURE.md](ARCHITECTURE.md#branding-versus-technical-identifiers).

## Stage 2 — Development environment on the laptop

- Run the read-only inspection of the installed system ([DEVELOPMENT_SETUP.md](DEVELOPMENT_SETUP.md#c1-check-what-you-currently-have)).
- Create the Mori workspace and wire the remotes on the laptop.
- Build `mori-toolkit` through `mori-compositor` from Mori sources and confirm the desktop still starts.
- Decide the update loop: source build into `/usr`, or local `.deb` files, or a Mori APT repository
  from the start.

Exit test: a change edited in a Mori checkout, built, installed and visible on screen on the laptop.

## Stage 3 — Mori packaging and the Mori APT repository

This is where Mori stops borrowing upstream's distribution infrastructure. `mori-packaging` already
contains everything needed to build Mori's own; what has to change is which sources it builds from,
what it calls the packages, and where it publishes.

### 3.1 Package builds

Keep upstream's layout, which is good: one `debian/<component>/debian/` directory per component, a
single `versions` file driving every changelog, and `debian/build.sh` resolving build order from the
control files.

Changes needed:

| Item | From | To |
|---|---|---|
| Source remote read by CI | `github.com/cutefishos/<project>` | `github.com/Morii-OS/<mori-name>`, which requires a component-name to repository-name map in the workflow, because Mori renamed nine repositories |
| Suite names | `trixie-nightly` | `trixie-mori-nightly`, so a Mori suite can never be mistaken for upstream's |
| Publication target | the `cutefish-deb` bucket and `download.cutefish.org` | Mori's own bucket/host, plus `iso/config/archives/` pointing at it |
| APT keyring and `.sources` | `cutefish-reef.asc` / `cutefish-reef.sources` | a Mori keyring and source file installed by the Mori release package |
| Metapackage | `cutefish-desktop` | `mori-desktop`, initially `Depends:` on the existing `cutefish-*` binary package names |

### 3.2 Versioning

`versions` is the single source of truth and `debian/build.sh` cross-checks the changelogs against it.
Proposed Mori scheme, staying inside what the existing scripts already support:

- upstream version stays aligned with upstream's (currently `1.0`, and `2.54.6` for the WebKit port,
  which follows WebKit), so a sync is always a recognisable version move;
- Mori's own increment goes in the Debian revision, e.g. `1.0-1mor1`, `1.0-1mor2`;
- CI snapshot builds use the existing `--snapshot` form — `1.0~git<timestamp>.<shortsha>-1+ci<build>` —
  which already encodes the exact commit a package came from. Keep that; it is what makes a bad
  nightly bisectable.

### 3.3 Signing and release infrastructure

- Generate one long-lived Mori archive key, store its secret in the CI secret store, publish only the
  public half in `mori-packaging` and in the release package. Never commit the secret key material.
- Use a subkey for daily signing so the revocable key is the one the runners hold.
- Keep `debian/publish.sh --sign`, which already signs with the default GnuPG key.
- Continue upstream's build provenance attestation (`actions/attest-build-provenance`) for ISOs, and
  add it for packages.
- Record for every published suite: the packaging commit, each component's commit (upstream writes
  this as `dists/<suite>/commits` — keep that file), the key fingerprint, and the SHA-256 of artifacts.

### 3.4 Automated builds

Adapted from upstream's `build.yml`, which is worth keeping close because its change detection is
subtle: it compares each project's remote `HEAD` against the published `commits` file and rebuilds
only what moved, plus every dependent package (`--dependents`).

For Mori:

- schedule nightly, plus on push to `main`;
- build amd64 and arm64 on their native runners;
- gate publishing on the tests that exist in each component (`mori-compositor` and `mori-settings`
  carry real test suites and scenario drivers);
- publish packages only from `main`, never from a branch.

## Stage 4 — Mori ISO

Deliberately last of the infrastructure stages, and explicitly **not** part of this phase.

`iso/` is a `live-build` configuration and mostly needs retargeting rather than rewriting:

- `package-lists/desktop.list.chroot` → the Mori metapackage name;
- `config/archives/` → Mori's APT source and key;
- `config/bootloaders/grub-pc/config.cfg` → the `themes/cutefish` theme path and menu strings;
- `config/hooks/normal/0200-grub-theme.hook.binary` and `includes.chroot/usr/share/cutefish/fastfetch/`
  → Mori artwork and the terminal banner logo;
- the Plymouth theme → the full-colour Mori Bloom boot splash (needs `mori-boot-theme`);
- the live-session autostart entry and the installer's own branding.

Exit test for stage 4: an image that boots on the laptop, installs to disk, and after reboot names
itself Mori OS in `os-release`, on the login screen, in the About page and in the boot splash — with
the desktop fully functional.

Do not build an ISO before stages 1–3 are settled. An ISO made now would only prove that upstream's
build still works, under a name the system does not yet honestly carry.

## Stage 5 — Becoming genuinely Mori's own

The part the project is actually for, and the reason stages 0–4 were kept short:

1. **Design language.** Define Mori's spacing, typography, colour and material rules, replacing the
   inherited `docs/design-rules.md` deliberately rather than by accretion.
2. **Motion.** Window open/close/minimise and space-switch animation, in `mori-compositor` and
   `mori-toolkit`, since that is where the shell is drawn.
3. **macOS-class interaction.** Global menu bar behaviour, window tiling and gestures, the dock's
   magnification and expose, Spotlight-style search. Some exist; the gaps should be enumerated from
   actual use rather than from ambition.
4. **Mori applications.** Fill in what the foundation does not have — starting with
   `mori-screenshot`, which is empty today because there is nothing upstream to migrate.
5. **Own the interfaces.** Only once the system is stable and tested: a designed migration of
   `org.cutefish.*` to `org.mori.*`, the Wayland protocol XMLs, the namespaces, the install paths and
   the package names, with compatibility shims and a deprecation period. This is the point at which
   Mori could no longer fast-forward from upstream, so it must be a decision made with working
   software behind it, not an early convenience.

## Standing risks worth watching

| Risk | Why | Mitigation |
|---|---|---|
| Upstream moves fast | The foundation had commits across most repositories within the last week; 25 repositories drifting is expensive | fetch and merge on a schedule, never in bulk panics |
| Branding touching identifiers by accident | 20,934 occurrences of `cutefish`, of which only a few dozen are branding | change surfaces one pull request at a time; keep the classification in `ARCHITECTURE.md` current |
| Wallpaper licensing | third-party photography in a distributed image | replace before the first ISO |
| Missing licenses in `mori-webkit` and `mori-packaging` | ambiguous terms for redistributed binaries | add explicit license files |
| Single-person project bus factor | everything is one maintainer, including the infrastructure | documentation first — which is why stage 0 produced it |
