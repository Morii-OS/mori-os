# Licences and assets

What Mori OS ships, under what terms, who wrote it, and which of those answers is
still missing. [UPSTREAM_ATTRIBUTION.md](../UPSTREAM_ATTRIBUTION.md) explains why
provenance was preserved during migration and lists the upstream projects; this
file is the inventory that a release has to satisfy, and it is the list of what is
not yet satisfied.

Everything below was read on 2026-12-25 from the repositories themselves —
`gh api orgs/Morii-OS/repos`, `gh api repos/Morii-OS/<repo>/license`, and the
working copies of the clones — not carried over from an earlier report. Where a
number comes from a pull request rather than `main`, the branch is named.

## The shape of it

29 repositories. One licence file each, except four that have none.

| Detected licence | Repositories | Count |
|---|---|---|
| BSD-3-Clause | mori-os, mori-compositor, mori-toolkit, mori-framework, mori-core, mori-display-manager, mori-files, mori-settings, mori-text-editor, mori-preview, mori-video-player, mori-calendar, mori-calculator, mori-clock, mori-disk-utility, mori-system-monitor, mori-qt-plugins, mori-xdg-desktop-portal, mori-installer, mori-computer-use | 20 |
| MIT | mori-terminal | 1 |
| GPL-3.0 | mori-icon-theme, mori-boot-theme, .github | 3 |
| `NOASSERTION` (a text that is not a recognised licence) | mori-wallpapers | 1 |
| none | mori-webkit, mori-packaging, mori-documentation, mori-screenshot | 4 |

The three groups that matter are not the 20 BSD-3-Clause repositories. They are
the GPL ones, because they change what a combined work may do; the wallpapers,
because the people who made them are not named; and the four with no licence at
all, because two of them are things Mori distributes and a user cannot be asked to
guess the terms.

## Code

**BSD-3-Clause, with exceptions inside the same repository.** The applications and
libraries carry a 1,492-byte BSD-3-Clause `LICENSE` whose copyright line is
`Copyright 2026 Reion Wong`, the upstream author. Mori added code to these
repositories without changing that header, which is what a BSD-3-Clause derivative
is allowed to do and what keeps `git blame` honest.

Three repositories hold code that is not BSD-3-Clause, and each says so in its own
tree rather than only in this table:

| Repository | Extra licence file | Bytes | Which code |
|---|---|---|---|
| mori-compositor | `LICENSE.chromium` | 1,536 | the XKB keyboard-tracking code adapted from Chromium |
| mori-compositor | `LICENSE.apsl` | 20,285 | Apple Public Source License 2.0, `src/input/xkb_tracker.cpp` |
| mori-compositor | `LICENSE.sommelier` | 1,538 | Chromium OS Sommelier, `src/wayland/protocols/zwp_text_input_v1.cpp` |
| mori-toolkit | `third_party/skia/*` | — | Google Skia, BSD-3-Clause, fetched at build time |
| mori-framework | PDFium | — | Google PDFium, BSD-3-Clause, fetched at build time |

APSL-2.0 is the one to watch: it is a file-copyleft licence with its own
obligations, it applies to a single translation unit inside the compositor, and it
must keep travelling with that file in every source and binary package.

**MIT.** mori-terminal's `LICENSE` is 1,067 bytes of MIT, upstream's choice. Its
packaging (`cutefish-ghostty-vt`, built and installed in CI) pulls in Ghostty's
vt module, which is MIT as well; MIT nests cleanly under everything here.

**GPL-3.0.** mori-icon-theme is a derivative of Colloid ( vinceliuice /
Colloid-icon-theme) re-skinned by upstream; both upstreams are GPL-3.0, so the
result is GPL-3.0 and nothing is contaminated by the BSD desktop it decorates — a
theme is separate work loaded by the application, and even if it were not, GPL-3
combined with BSD-3 is fine in the direction Mori distributes it. The repository
holds the full 35,129-byte GPL text, 2,242 SVG files (5.0 MB under `src/`) and
1,424 compatibility symlinks under `links/`. No SVG asserts a Creative Commons
licence: the `creativecommons.org` strings in them are Inkscape's `xmlns:cc`
namespace declaration, and only 9 files carry an `rdf:RDF` metadata block at all.

mori-boot-theme and .github are GPL-3.0 too. The boot theme is Mori's own artwork
and Mori's own Plymouth script, released under the same terms as the icon theme so
that a user who has the theme has the same rights in both.

**No licence file.**

- `mori-webkit` is a fork of WebKit, 88 MB, and it has **no `LICENSE` file**, which is why
  GitHub reports no licence for it. The terms are not undocumented: the root `README.md` has a
  `## License` section that states them file by file and points at
  `Source/WebCore/LICENSE-APPLE`, `Source/WebCore/LICENSE-LGPL-2.1`,
  `Source/JavaScriptCore/COPYING.LIB` and `Source/ThirdParty/pdfjs/LICENSE` (PDF.js is
  Apache-2.0) — all four verified present in the tree on 2026-12-25. WebKit's own terms are
  BSD-2-Clause and LGPL-2.1-or-later under Apple's and the contributors' copyright, and the
  port's files carry BSD-3-Clause SPDX tags. The packaging `debian/cutefish-webkit/debian/copyright`
  file added in mori-packaging PR #4 records the same split. What is missing is the file at the
  root, and **writing it is a statement about Apple's copyright as much as Mori's, so it needs a
  person rather than an agent.**
- `mori-packaging` is the repository that builds the distribution and nothing in it
  says who may use it. Its `debian/*/debian/copyright` files describe the
  *packaged* software; the packaging scripts, ISO configuration and web tooling
  around them are unlicensed. The choice of licence is the owner's; see
  [PHASE4-BLUEPRINT.md](PHASE4-BLUEPRINT.md).
- `mori-documentation` and `mori-screenshot` are empty reserved repositories. They
  need a licence when they get content, not before.

## Assets

Assets are where a distribution most often ships something it cannot legally
distribute, and Mori has exactly one such item.

| Asset | Count | Bytes | Terms | Named creators |
|---|---|---|---|---|
| mori-wallpapers `sources/*.jpg` | 12 | 7,920,955 | Unsplash licence | **none recorded** |
| mori-wallpapers `avatars/*.jpg` | 10 | 670,213 | Unsplash licence | 10, in `avatars/README.md`, with the photo URL for each |
| mori-icon-theme SVGs | 2,242 (+1,424 symlinks) | 5.0 MB | GPL-3.0 | upstream contributors |
| mori-boot-theme bitmaps | 12 PNG + 4 SVG masters | 790,898 total in repo | GPL-3.0, drawn for Mori | Mori |
| mori-toolkit `tests/data/fonts` | 2 TTF | 1,023,180 | OFL-1.1 | `OFL.txt` (4,182 B), `Copyright 2015 Google LLC` |

The fonts are test fixtures, not shipped: Noto Sans Medium and SemiBold, distributed
with the toolkit repository, with the licence text present in the same directory and
a `Files: tests/data/fonts/* / License: OFL-1.1` stanza in the packaging copyright.

### The wallpapers are the open blocker

None of the 12 files under `sources/` carries an EXIF segment at all — checked for
`Exif` in the first 4 KB of every file — so there is no embedded author, no
copyright note, and no original resolution to look up. The repository's `README.md`
credits nothing and its `LICENSE` is a 406-byte plain-language summary of the
Unsplash licence, which is why GitHub reports `NOASSERTION`.

The Unsplash licence does not require attribution, so Mori is not infringing by
shipping these files. It is still not finished:

- the licence also forbids *compiling photos from Unsplash to replicate a similar or
  competing service* and *selling them without significant modification*, so a
  wallpaper pack is inside the terms only as long as it stays a desktop's default
  artwork and is not the product being sold;
- `avatars/README.md` proves upstream did credit the ten account pictures
  individually, which makes the silence around the twelve wallpapers a gap to close
  rather than a house style;
- a user who wants to know who photographed their desktop cannot find out.

Three ways to close it, all owner decisions: recover the twelve source URLs from
the upstream authors and add a `sources/README.md` in the format the avatars
already use; commission or choose Mori's own photography and retire upstream's; or
ship a smaller set that can be fully documented. Until one is taken, the wallpaper
package is the reason Mori cannot call a release final.

## Third-party code that arrives at build time

Two components are downloaded while building, from Google's git hosts, with no
mirror:

| Fetched by | Host | Licence | Pinned |
|---|---|---|---|
| `mori-toolkit/scripts/fetch-skia.sh` | `https://skia.googlesource.com/skia` | BSD-3-Clause | by commit in the script |
| `mori-framework/scripts/fetch-pdfium.sh` | `https://pdfium.googlesource.com/pdfium` | BSD-3-Clause | by commit in the script |

Both hosts have refused connections from CI before, and neither fetch has a retry
budget or a second source. A build that cannot download Skia is a build that fails
for a reason Mori does not control, which is a packaging defect with a licence
flavour: the copyright files describe `third_party/skia/*` as if it were part of the
source package, and it is only there if the network cooperated. Fixing the fetch is
tracked in [PHASE4-BLUEPRINT.md](PHASE4-BLUEPRINT.md); pinning, checksumming and
snapshotting the fetched licence text into the repository are the same change.

## Licences that are not Mori's to decide

The ISO pulls in the whole Debian 13 base plus Qt 6, KWin-free Wayland libraries,
PAM, logind, PulseAudio/PipeWire, libmpv, GRUB and Plymouth. Two of those deserve a
sentence because they constrain the release rather than just being free:

- **GRUB is GPL-3.0**, and it boots Mori. That is fine for a distribution that
  ships GPL-3 code and Mori does, but it is also why the boot menu theme directory
  is a runtime asset (`grub/themes/mori/`) and not something linked into a binary.
- **libmpv** — which mori-video-player links — is LGPL-2.1-or-later, and mpv can be
  built against FFmpeg libraries that are GPL-2.0-or-later. Mori does not build
  mpv; Debian does, and the ISO inherits Debian's build. The licence of the
  resulting binary is therefore Debian's answer, and the release checklist has to
  record it rather than assume it. This has not been verified from the trixie
  package in this phase; it is on the Phase 4 list.

## What a release has to carry

For each Mori component package: the `debian/copyright` file — 26 of them exist now,
added across mori-packaging PR #4 — which dpkg renders into
`/usr/share/doc/<package>/copyright`, so a binary package installs its own terms.
The files are: calculator, calendar, clock, cutefish-compositor,
cutefish-computer-use, cutefish-core, cutefish-desktop, cutefish-dm,
cutefish-framework, cutefish-ghostty-vt, cutefish-installer, cutefish-toolkit,
cutefish-webkit, disk-utility, filemanager, icons, plymouth-theme, preview,
qt-plugins, settings, system-monitor, terminal, text-editor, video-player,
wallpapers, xdg-desktop-portal-cutefish.

Beyond that, a release needs:

1. the source for every binary it publishes, reachable by someone who asks — for
   the APT repository that means source packages alongside the binaries, and for a
   WebKit build it means LGPL-grade completeness, including the ability to relink;
2. the GPL text where a GPL component ships (icon theme, boot theme, `.github`);
3. the credit list for the wallpapers;
4. `UPSTREAM_ATTRIBUTION.md` published somewhere a user can find it without opening
   a git repository, which is a website decision — see [WEBSITE.md](WEBSITE.md);
5. a licence for mori-packaging and mori-webkit that a person has signed off on.

## SPDX headers

Headers were counted, not estimated, over the source trees:

| Repository | Files with an SPDX identifier | Source files | Coverage |
|---|---|---|---|
| mori-toolkit | 402 | 516 | 78% |
| mori-framework | 157 | 229 | 69% |
| mori-settings | 248 | 346 | 72% |
| mori-compositor | 6 | 1324 | <1% |

The compositor number is not a licence hole; it is upstream's habit of writing
`Copyright (C) 2026 ...` in a comment instead of an SPDX tag, plus 1,300 files of
generated Wayland protocol code. Filling it in is a mechanical change that must not
touch generated files, so it belongs to a component owner's quiet week and not to a
release gate. It is recorded here so that nobody reports it as compliant later.

## Reading this file against the action logs

[PHASE4-BLUEPRINT.md](PHASE4-BLUEPRINT.md) turns the gaps above into steps with
owners and rollback. The per-repo PR and CI evidence lives in the action logs at the
top level of this repository: PHASE3-ACTION-LOG.md and PHASE35-ACTION-LOG.md, which
record what was measured when, including the claims that turned out to be wrong.
