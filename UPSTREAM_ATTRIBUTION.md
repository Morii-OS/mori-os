# Mori OS Upstream Attribution

Everything Mori OS is built from, who wrote it, under what terms, and what Mori therefore owes.
The facts below were read from the migrated repositories and the packaging `copyright` files on
2026-12-24, not assumed.

## The rule

Mori OS is a derivative work of the [Cutefish](https://github.com/cutefishos) desktop. Migration
preserved provenance rather than removing it:

- no commit was rewritten, squashed or dropped, so `git log` and `git blame` still name the original
  authors in every repository;
- no `LICENSE`, `COPYING` or copyright header was modified or deleted;
- upstream source URLs inside packaging `copyright` files were left in place;
- `upstream` is configured as a real remote on every repository, and the repositories are re-synced
  from it rather than cut off from it.

Removing any of the above would not make Mori OS more independent — it would make it unattributed
code. Independence comes from writing new code, not from deleting names.

## License of each Mori repository

`cutefish-computer-use` and most applications are BSD-3-Clause; the exceptions matter.

| Mori repository | Upstream | SPDX detected | Principal copyright | Contributors upstream |
|---|---|---|---|---|
| mori-compositor | cutefish-compositor | BSD-3-Clause | 2026 Reion Wong; plus Apache-2.0, Chromium and Sommelier notices for derived code | 23 |
| mori-toolkit | cutefish-toolkit | BSD-3-Clause | 2026 Reion Wong | 9 |
| mori-framework | cutefish-framework | BSD-3-Clause | 2026 Reion Wong | 11 |
| mori-core | cutefish-core | BSD-3-Clause | 2026 Reion Wong | 31 |
| mori-display-manager | cutefish-dm | BSD-3-Clause | 2026 Reion Wong | 6 |
| mori-files | filemanager | BSD-3-Clause | 2026 Reion Wong | 25 |
| mori-settings | settings | BSD-3-Clause | 2026 Reion Wong | 34 |
| mori-terminal | terminal | **MIT** | (c) 2026 Reion Wong | 52 |
| mori-text-editor | text-editor | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-preview | preview | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-video-player | video-player | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-calendar | calendar | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-calculator | calculator | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-clock | clock | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-disk-utility | disk-utility | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-system-monitor | system-monitor | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-installer | cutefish-installer | BSD-3-Clause | 2026 Reion Wong | 5 |
| mori-xdg-desktop-portal | xdg-desktop-portal-cutefish | BSD-3-Clause | 2026 Reion Wong | 2 |
| mori-qt-plugins | qt-plugins | BSD-3-Clause | 2026 Reion Wong | 2 |
| mori-computer-use | cutefish-computer-use | BSD-3-Clause | 2026 Reion Wong | 1 |
| mori-webkit | cutefish-webkit | **none detected** | 2001-2026 Apple Inc. and the other WebKit contributors | 1 |
| mori-icon-theme | icons | **GPL-3.0** | CutefishOS contributors | 5 |
| mori-wallpapers | wallpapers | **NOASSERTION** | the photographers of the Unsplash photos | 1 |
| mori-packaging | packaging | **none detected** | 2026 Reion Wong; plus Chromium, WebKit and Ghostty notices | 2 |
| mori-os | cutefish | BSD-3-Clause | 2026 Reion Wong | 1 |

The individual commit history is the record of authorship beyond the top copyright line; the
contributors column counts GitHub's contributor listing for the upstream repository.

## Third-party code Mori distributes

Read from the `debian/*/debian/copyright` files in `mori-packaging`, and from the `LICENSE*` files
carried in-tree:

| Third party | Where it enters | License |
|---|---|---|
| [Skia](https://skia.org) | built from a pinned revision by `mori-toolkit/scripts/fetch-skia.sh` | BSD-3-Clause |
| [PDFium](https://pdfium.googlesource.com/pdfium/) | built from a pinned revision by `mori-framework/scripts/fetch-pdfium.sh` | BSD-3-Clause |
| Chromium-derived code | `mori-compositor` carries `LICENSE.chromium`; architecture follows Chromium's Exo/Ash/Ozone/Viz/views, reimplemented | BSD-3-Clause |
| Apple / WebKit | `mori-webkit` is a WebKit port; `LICENSE.apsl` (Apple Platform Source License) also ships in `mori-compositor` | BSD-2-Clause and LGPL-2.1 per file, plus Apple notices |
| pdf.js | vendored under `Source/ThirdParty/pdfjs` in the WebKit port | Apache-2.0 |
| Sommelier | `mori-compositor` carries `LICENSE.sommelier` (X11/Xwayland bridge lineage) | MIT |
| [libghostty-vt](https://github.com/ghostty-org/ghostty) 1.0.1 | built statically into `mori-terminal` as the `cutefish-ghostty-vt` pkg-config module, from pinned tarballs verified against minisign signatures, compiled with Zig 0.17.1 | Apache-2.0 / MIT (Mitchell Hashimoto and Ghostty contributors) |
| Unsplash photographs | `mori-wallpapers` | the Unsplash license — see the redistribution risk below |
| Debian, systemd, PipeWire, NetworkManager, BlueZ, UPower, polkit, PackageKit, libmpv, Qt 6, FreeType, HarfBuzz, ICU, libpng, libjpeg, WebP, TIFF, HEIF, JPEG XL, fontconfig, xkbcommon, libinput, libseat, and the rest | linked or installed as ordinary system dependencies | their own licenses, unmodified |

## Obligations Mori must honour

These are the practical consequences, stated plainly because they are easy to break:

1. **GPL-3.0 in `mori-icon-theme`.** The icon theme is GPL-3.0, not BSD. If Mori ships it, Mori must be
   able to supply its corresponding source. That is satisfied while the repository stays public and
   mirrors upstream, but it rules out ever shipping those icons inside a closed asset bundle.
2. **LGPL-2.1 in the WebKit port.** Distributing `mori-webkit` requires permitting reverse engineering
   for debugging and providing the LGPL sources — including Mori's modifications, which is fine while
   the repository stays public, but the port must keep the file-by-file license notices intact.
3. **Unsplash photographs in `mori-wallpapers`.** The upstream `LICENSE` is the Unsplash permission
   text for photographs by named third-party photographers. Unsplash's terms are permissive for use,
   but they are not a free-content license, and they do not obviously authorise redistributing the
   photographs as a collection inside an operating-system image that Mori distributes.
   **Action:** before any Mori ISO ships wallpapers, either replace them with photography Mori has a
   clear right to redistribute, or obtain per-image confirmation. Until then the wallpapers repository
   should be treated as upstream-provided content, not as Mori's own to license.
4. **Attribution notices.** The `copyright` files in `mori-packaging` and the `LICENSE.*` files in
   `mori-compositor` are the notices that carry obligations 1–3. They must not be edited away by a
   branding pass.

## Open licensing gaps to resolve

| Gap | Detail | Needed |
|---|---|---|
| `mori-webkit` has no `LICENSE` file | GitHub detects no license because it looks for one at the repository root. The notices are there: `Source/WebCore/LICENSE-APPLE`, `Source/WebCore/LICENSE-LGPL-2`, `Source/WebCore/LICENSE-LGPL-2.1`, `Source/JavaScriptCore/COPYING.LIB`, `Source/WTF/LICENSE-{LLVM,libc++,dragonbox,simde}.txt` and seven `Source/ThirdParty` directories that carry their own (ANGLE, gtest, libsysprof-capture, pdfjs, skia, unifdef, xdgmime), and the README's License section points at them. `mori-packaging/debian/cutefish-webkit/debian/copyright` declares BSD-2-Clause and LGPL-2+ per file | Add a root `LICENSE`/`NOTICE` that repeats what the tree already states, so the repository is not ambiguous to a scanner |
| `mori-packaging` has no `LICENSE` file | Detected as none. Its README has a License section, but it answers a different question: "each package's licence is in its `debian/copyright`". Nothing states the terms on which the scripts and packaging themselves are offered, though every `debian/*/debian/copyright` names `2026 Reion Wong <reionwong@gmail.com>` | Same: state the license of the packaging itself, or ask its author to |
| Upstream `plymouth-theme` has no license | 31 files, 37 KB, and GitHub reports no license; the README's closing sentence claims GPLv3 with no `LICENSE`, no `COPYING` and no SPDX header anywhere in the tree. Its content is artwork — the logo, the bullet and entry pixmaps, a Plymouth script, sixteen GRUB menu images — so the claim cannot be repaired by writing a license text ourselves. Two screenshots its README embeds are absent from the tree. Mori has no destination for it, and `mori-packaging/debian/plymouth-theme/MISSING.md` records the gap so the build leaves it out | Decide with the boot-theme repository. Ask the upstream author to publish the terms, or draw Mori-original boot art |
| `mori-wallpapers` detected as NOASSERTION | The Unsplash text is not an SPDX license. Its provenance is also uneven: `avatars/README.md` names all ten photographers with the source photo URL for each, and the twelve files in `sources/` — `default.jpg` and `wallpaper-1.jpg` through `wallpaper-11.jpg`, the ones actually installed to `/usr/share/backgrounds` — record no photographer at all | Keep as-is upstream; resolve by replacing the photography Mori cannot trace, and keep the avatars' credits file in any copy |
| Mori contributions' license policy | Nothing yet states under what license *new* Mori code is offered, or whether contributions must be BSD-3-Clause for compatibility | Write a `CONTRIBUTING.md` for Mori and a per-repository licensing policy |

## Phase 3 re-check of the four flagged repositories

Inspected on the migrated checkouts on 2026-12-25, after the build work, to see whether anything
above had changed or had been misread:

| Repository | What was checked | Result |
|---|---|---|
| `mori-webkit` | root license file, in-tree license files, `Source/ThirdParty` contents, README License section | No root `LICENSE`; per-component notices intact; packaging `copyright` declares the terms. Nothing to redistribute is unlicensed, but the repository still reads as unlicensed to a scanner |
| `mori-packaging` | root `LICENSE`, README License section, one `copyright` per packaged project | No license for the repository itself; each package's `debian/copyright` present and specific, including the statically linked Ghostty dependencies listed in `terminal` |
| `mori-icon-theme` | `LICENSE` body, file inventory | Full canonical GPLv3 text (674 lines), 2,242 SVGs and no PNGs, a `links/` tree of theme fallback links, and no third-party icon attribution anywhere in the tree — the theme's own work under GPL-3+ |
| `mori-wallpapers` | `LICENSE` body, `README.md`, `avatars/README.md`, installed file list | A 12-line paraphrase of the Unsplash permission, not its full text; 10 avatars credited with URLs; 12 uncredited wallpapers in `sources/`, which are the files the build installs |
| `mori-terminal` | `LICENSE`, the packaging `copyright` comment on static linking | MIT, with libghostty-vt (MIT), simdutf, Highway, Wuffs and uucode named in `debian/terminal/debian/copyright` — a statically linked binary whose notices are carried |

No license text, copyright header or attribution file was edited, added or removed in any component
repository during Phase 3. Checked file by file: none of the seven open branding pull requests lists
a `LICENSE`, `COPYING`, `NOTICE` or third-party path among its changes, which is what obligation 4
requires of a branding pass.

## Who to credit

Mori OS stands on work by the Cutefish project, above all **Reion Wong**, with contributions from
the upstream contributors listed per repository above, including those reached through Weblate for
localisation. Mori OS is not affiliated with, endorsed by, or speaking for the Cutefish project.

The way to repay the foundation is the way it is usually best repaid: send genuinely useful changes
back upstream where they belong to the foundation rather than to Mori's identity.
[Roadmap item](ROADMAP.md) — decide an upstream-first policy for fixes that are not brand-specific.
