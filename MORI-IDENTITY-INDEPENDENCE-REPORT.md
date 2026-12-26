# Mori OS identity independence report

Central record of the organisation-wide identity pass over
[github.com/Morii-OS](https://github.com/Morii-OS). Every change made by this pass, the evidence for
it, and the accounting for everything that was deliberately **not** changed, in one file.

Identity of record, as approved by the owner and used throughout:

| field | value |
|---|---|
| name | **Mori OS** |
| tagline | **Bloom into your world.** |
| visual identity | **Mori Bloom** — four-petal mark, approved |
| upstream | [Cutefish](https://github.com/cutefishos), acknowledged centrally in [UPSTREAM_ATTRIBUTION.md](UPSTREAM_ATTRIBUTION.md) |

The objective was never to reach zero occurrences of the upstream name. It was genuine identity
independence: the product introduces itself as Mori OS everywhere a user, a packager or an operator
reads it, while compatibility, legal attribution and technical identifiers keep working. Where those
two goals conflict, this file says which one won and why.

## 1. Headline

Two passes over the organisation, both with the same rule set, so the before/after table is a
measurement rather than a comparison of two different methods: the chain tips as they stood before
this pass (`cand` in all 29 repositories, `.github` included), and the same trees with this
pass's commits applied. The two audit documents this pass wrote are moved out of the tree while both
scans run and put back afterwards — they quote the old name hundreds of times by nature, and counting the
instrument would make the total move every time this report is reworded.

| | before | after | change |
|---|---:|---:|---|
| occurrences of the upstream name | 19,864 | 18,671 | −1,193 |
| **C — unnecessary user-facing identity** | **1,318** | **63** | **−1,255 (−95.2 %)** |
| A — technically required | 13,203 | 13,202 | −1 (one test fixture moved with the string it asserts) |
| B — legally / historically required | 794 | 873 | +79 (80 rows of this pass's own work records, −1 hard-coded upstream link) |
| D — needs a migration, not an edit | 4,549 | 4,533 | −16 (10 `Report-Msgid-Bugs-To`, 3 `<vendor_url>`, 2 `cutefish.org` links, 1 blueprint row naming two upstream heads) |
| unresolved / unclassified | 0 | 0 | — |

1,274 inventory rows disappeared across 464 files. 81 appeared: 80 of them are the Phase 3 and
Phase 3.5 action logs this branch merges into the documentation chain — work records, therefore B, and
they grew the B column rather than the C one — and **one** is a comment in `mori-settings` that
deliberately names both systems to explain a compatibility switch (§12).

Delivered: **22 branches named `mori/identity-independence`, 22 pull requests** across 22
repositories, plus this `mori-os` pull request; **0 merged, 0 released, 0 published**, because merging
and publishing are the owner's decisions. Every one of the 63 remaining C rows is listed with a reason
in §11, and none of them is text whose only job is to introduce the product.


## 2. Method

Everything below was measured, not inferred. The tooling is in the sandbox that ran this pass and is
described here so a reviewer can repeat it.

| tool | what it does | output it produced |
|---|---|---|
| `identity-inventory.py` | walks every clone in `/root/work/id`, finds every case-insensitive occurrence of the upstream name, classifies it A/B/C/D by ordered rules, and reports rows it cannot place | an independent base-branch scan: 19,825 rows, 0 unresolved after triage. Not the before/after pair — it looks at the PR bases, not at what a merge would produce |
| `merged-inventory.py` | the same classifier pointed at `/root/work/merged`, recording the checked-out commit per repository so a scan is tied to a SHA | `final8-cand.tsv` (19,864) and `final8-post.tsv` (18,671) |
| `scan-pass.sh` | runs `merged-inventory.py` twice — every worktree at HEAD, then every worktree at `cand` — with the two audit documents removed from the tree, and warns on a dirty worktree | `hold/scan-final8.log`: 29 repositories, 0 checkout failures, every worktree restored |
| `manual-triage.tsv` | the hand-written decisions the rules could not make: 133 rows, each with a category and a reason | 0 rows left unresolved in either scan |
| `make-merged.sh` | builds each candidate tree by merging the whole open pull-request chain for a repository, so the pass edits what a reviewer would actually merge | `merge-report.tsv` |
| `identity-edits.py` + `make-identity-pr-bodies.py` | apply the per-repo edits from patch files, then write PR bodies from measured numbers rather than prose | 22 branches, 22 bodies |
| `po-msgid-audit.py` | asks, for every `msgid` naming the upstream product, whether the source still asks for that string | the §5 finding |
| `po-resync.py` | rebuilds a catalogue from the current source strings, keeping translations, `PO-Revision-Date` and the file's own formatting | 408 files rewritten where needed |
| `po-bugs-to.py` | rewrites only the `Report-Msgid-Bugs-To` header line of every catalogue | 408 files, 0 structural changes |
| `packaging-identity.py` | parses `mori-packaging/debian/*/debian/control` into a package graph: source names, binary names, `Depends`, `Provides`, `Breaks`, `Replaces` | `packages.json`, `packaging-graph.json` |
| `msgfmt -c --check` | the catalogue validity gate, run over every `.po` and `.pot` file in the organisation | 408 files, 0 hard failures |
| `scripts/check-docs.sh` | `mori-os`'s own documentation gate: links, anchors, and the identity rules that repository already enforces | `ok: 21 documents` (§11) |

Two things deliberately did not exist in this pass: a blind find-and-replace across the
organisation, and any edit made without the inventory row that justified it. Every deleted line in
§6 was matched back to a classified row first — 1,274 of 1,274 matched, none unmatched.

One defect in the tooling was found while checking its own arithmetic, and is worth recording because
it understated the work rather than the result: the first scanners skipped any *path* containing
`/.git`, and `.github` contains `/.git` — so the CI recipe directories of 24 repositories, their issue
and pull-request templates, and the organisation profile were outside the inventory while the "all 29"
totals were printed. They hold 69 rows between them (39 in 22 repositories' `.github` directories, 30 in
the `.github` repository itself: A 1, B 21, D 8, **C 0**), the same 69 in both trees, which is why no
removal or addition in this report came from the blind spot. The exclusion is now a directory named
exactly `.git`, and the organisation profile and shared CI recipe are audited like any other file.


## 3. The classification scheme

Four categories, one occurrence per line, first matching rule wins:

| category | meaning | who decides it goes away |
|---|---|---|
| **A** | technically required: the string is matched by something outside the file — a build system, a runtime protocol, another repository, a test harness | nobody; it stops being required only when the interface changes |
| **B** | legally or historically required: copyright, SPDX, licence text, dep5 metadata, changelog history, attribution prose, preserved upstream documents, work records | never deleted; only relocated to a central notice |
| **C** | unnecessary user-facing identity: text whose only job is to introduce the product, and which currently introduces the wrong one | this pass |
| **D** | compatibility-sensitive identifier: correct to change, but not by editing one file — package names, D-Bus names, config paths, protocol names, install paths | the migration plan ([PACKAGE_IDENTITY_MIGRATION.md](PACKAGE_IDENTITY_MIGRATION.md)) |

Three judgement calls in the scheme are worth stating plainly, because they decide thousands of rows:

- **A licence line is B even when it also contains a package name.** Ordering the B rules first is
  what stops a find-and-replace from damaging an attribution notice.
- **A translated string is C, not A.** A `.po` file's `msgid` mirrors the source; the translation is
  user-facing text. That is what turned 408 stale catalogue lines in 72 files into the largest single
  finding of this pass (§5).
- **A document that declares itself upstream's is B.** `docs/architecture.md` and `docs/building.md`
  open with `<!-- identity: upstream -->`, the marker `scripts/check-docs.sh` already exempts. Their
  51 occurrences are a preserved reference, not stale branding, and rewriting them would misrepresent
  somebody else's document.

## 4. Inventory, before

Every repository at its chain tip (`cand`), one row per occurrence:

| repository | A | B | C | D | total |
|---|---:|---:|---:|---:|---:|
| `mori-compositor` | 3,996 | 18 | 34 | 1,351 | 5,399 |
| `mori-toolkit` | 897 | 4 | 29 | 539 | 1,469 |
| `mori-framework` | 453 | 8 | 31 | 404 | 896 |
| `mori-core` | 2,137 | 2 | 134 | 556 | 2,829 |
| `mori-display-manager` | 44 | 2 | 25 | 111 | 182 |
| `mori-files` | 316 | 4 | 26 | 186 | 532 |
| `mori-settings` | 966 | 58 | 215 | 258 | 1,497 |
| `mori-terminal` | 310 | 3 | 27 | 54 | 394 |
| `mori-text-editor` | 385 | 3 | 25 | 43 | 456 |
| `mori-preview` | 341 | 3 | 25 | 50 | 419 |
| `mori-video-player` | 339 | 3 | 25 | 59 | 426 |
| `mori-calendar` | 431 | 3 | 25 | 60 | 519 |
| `mori-calculator` | 113 | 2 | 25 | 33 | 173 |
| `mori-clock` | 558 | 3 | 25 | 83 | 669 |
| `mori-disk-utility` | 523 | 3 | 25 | 45 | 596 |
| `mori-system-monitor` | 251 | 3 | 25 | 42 | 321 |
| `mori-installer` | 295 | 3 | 543 | 109 | 950 |
| `mori-xdg-desktop-portal` | 87 | 3 | 4 | 68 | 162 |
| `mori-computer-use` | 1 | 2 | 5 | 32 | 40 |
| `mori-webkit` | 674 | 2 | 10 | 75 | 761 |
| `mori-icon-theme` | 29 | 3 | 4 | 1 | 37 |
| `mori-packaging` | 1 | 170 | 7 | 202 | 380 |
| `.github` | 1 | 21 | 0 | 8 | 30 |
| `mori-boot-theme` | 1 | 1 | 0 | 2 | 4 |
| `mori-documentation` | 0 | 0 | 1 | 2 | 3 |
| `mori-os` | 3 | 461 | 22 | 131 | 617 |
| `mori-qt-plugins` | 51 | 3 | 1 | 41 | 96 |
| `mori-screenshot` | 0 | 0 | 0 | 1 | 1 |
| `mori-wallpapers` | 0 | 3 | 0 | 3 | 6 |
| **all 29** | **13,203** | **794** | **1,318** | **4,549** | **19,864** |


The D column is the migration surface, not a backlog of edits: 4,549 rows are package names, D-Bus and Wayland identifiers, config and state paths, X11 atoms, unit names and desktop-entry keys. The C column — 1,318 rows — is the work of this pass, and its composition is what §5 is about.


## 5. The finding that changed the plan: branding had already been done, badly

Five repositories already had branding pull requests — `mori-settings#1`, `mori-installer#1`,
`mori-core#1`, `mori-compositor#1`, `mori-files#1` — and they had done the obvious half of the job:
`src/` strings, desktop entries, About pages. **None of them touched `po/`.**

Because every catalogue was generated from the source before those string changes, the running
product in a non-English locale still introduced itself with the upstream name, even in the
components that a reader of `src/` would call "branded". Measured with `po-msgid-audit.py` against the
candidate trees:

| repository | translated strings naming the upstream product | no longer requested by the source | catalogue files affected |
|---|---:|---:|---:|
| `mori-installer` | 11 | 11 | 24 |
| `mori-settings` | 5 | 4 (+1 licence notice, kept as B) | 24 |
| `mori-core` | 2 | 1 (+1 session name still live in the source) | 24 |
| **total** | **18** | **16 stale** | **72 files, 408 stale `msgid` lines** |

The stale strings were exactly the user-facing ones: `"Welcome to Cutefish"`, `"Install Cutefish"`,
`"Try Cutefish without changing your computer, or install it now."`,
`"Cutefish could not be installed. The details are in {path}."`,
`"Restart the computer and remove the installation medium to start using Cutefish."`,
`"Input methods can only be selected in a Cutefish Wayland session."`,
`"Keyboard shortcuts are managed by the Cutefish compositor, which is not running."`,
`"Cutefish desktop session"` — 16 strings, in 23 languages each.

`po-resync.py` rebuilt those catalogues from the current source. It did **not** drop the
translations: the renamed msgids were matched to their old counterparts and the existing translation
text was carried across with the product name replaced. After the resync, **391 `Mori`-named entries
across the three repositories carry a translation and 0 are untranslated** (installer 253, settings
92, core 46 — 23 catalogues each; the 24th file is the `.pot`).

The catalogue gate ran over all 408 `.po`/`.pot` files in the organisation: `msgfmt -c --check`
reports **0 hard failures**, and every one of the 408 now points `Report-Msgid-Bugs-To` at the
`Morii-OS` repository instead of upstream's, which the previous pass had left behind in 398 header
lines.

Two follow-on fixes were needed to make that durable rather than a one-off:

- `mori-toolkit/cmake/CutefishTranslationsUpdate.cmake` regenerated the header from upstream's URL on
  every `update-translations` run, which would have undone all 408 files at the next translation
  sync. It now reads `Report-Msgid-Bugs-To` out of the existing `.pot` (falling back to
  `https://github.com/Morii-OS`). Verified twice with `cmake -P` on a scratch domain: the first run
  preserves the header, the second is a no-op, and the output still matches the committed `.pot`
  byte-for-byte including the leading `#, fuzzy`.
- `mori-installer`, `mori-settings` and `mori-core` needed the resync itself; the other 14 catalogue
  repositories needed only the header, which is why their catalogue commits touch 24 files with one
  line each.


## 6. What this pass implemented

22 branches named `mori/identity-independence`, 22 pull requests, 491 files, +1,579/−1,340. Each branch
starts from the deepest tip of that repository's existing open chain — `mori/readme-identity` for 21 of
them, `mori/test-status` for `mori-packaging` — so nothing already reviewed was discarded and the identity
work sits on top of what a merge of that chain would produce. Seven branches additionally merge another
open branch of the same repository, because it touches the same files and had already been reviewed:
`mori/branding` in compositor, installer and settings, `mori/session-branding` in core,
`mori/os-release-compat` in files, `mori/fetch-hardening` in framework and toolkit. Each of those merges
is named in the pull request body, because it changes what the diff is relative to.

Three commit shapes carry all of it:

1. **"Say Mori where the software still introduces itself as Cutefish"** — the source, build and
   metadata surfaces: application descriptions, CMake `DESCRIPTION`, systemd `Description=`, polkit
   `<vendor>`/`<vendor_url>`, PAM stack comments, PipeWire names, the logind inhibitor strings, the
   compositor's output names, the About-dialog default link, the icon theme's `Comment=`, the terminal's
   sample prompt, and the README lines that still introduced the wrong product.
2. **"Point 23 translation catalogues at this repository"** — one `Report-Msgid-Bugs-To` line in each of
   the 408 `.po`/`.pot` files (24 files in each of the 17 repositories that carry catalogues), so bug
   reports stop routing to upstream's issue tracker. 14 of those repositories needed nothing else;
   `mori-toolkit`'s commit also carries the durability fix described in §5, and three repositories instead
   carry **"Bring 23 translation catalogues back in step with the source"** — the resync, because theirs
   were the catalogues whose translated strings had gone stale.
3. One extra commit in `mori-terminal`: **"The palette preview showed a prompt for a machine that is not
   Mori's"**, kept separate because it changes a preview a user reads rather than a string the software
   speaks.

Nothing here is a rewrite of a paragraph into a Mori paragraph: the requirement was that a Mori
introduction not be pasted above an intact Cutefish introduction, and §11 shows the result by rows —
1,256 C rows removed, 63 left with a reason each. Every commit is authored and committed as the agent
identity `Mori OS <devel@morii-os.invalid>` — a reserved, non-routable domain, so no human address is
claimed on this machine's behalf — and none of these pull requests was merged, released or published.

| repository | PR | base branch | files | + | − | mergeable |
|---|---:|---|---:|---:|---:|---|
| `mori-calculator` | [#3](https://github.com/Morii-OS/mori-calculator/pull/3) | `mori/readme-identity` | 25 | 25 | 25 | clean |
| `mori-calendar` | [#3](https://github.com/Morii-OS/mori-calendar/pull/3) | `mori/readme-identity` | 25 | 25 | 25 | clean |
| `mori-clock` | [#3](https://github.com/Morii-OS/mori-clock/pull/3) | `mori/readme-identity` | 25 | 25 | 25 | unstable |
| `mori-compositor` | [#4](https://github.com/Morii-OS/mori-compositor/pull/4) | `mori/readme-identity` | 39 | 43 | 43 | clean |
| `mori-computer-use` | [#2](https://github.com/Morii-OS/mori-computer-use/pull/2) | `mori/readme-identity` | 2 | 3 | 3 | clean |
| `mori-core` | [#4](https://github.com/Morii-OS/mori-core/pull/4) | `mori/readme-identity` | 40 | 140 | 140 | clean |
| `mori-disk-utility` | [#3](https://github.com/Morii-OS/mori-disk-utility/pull/3) | `mori/readme-identity` | 25 | 25 | 25 | clean |
| `mori-display-manager` | [#3](https://github.com/Morii-OS/mori-display-manager/pull/3) | `mori/readme-identity` | 26 | 26 | 26 | clean |
| `mori-files` | [#4](https://github.com/Morii-OS/mori-files/pull/4) | `mori/readme-identity` | 25 | 37 | 25 | clean |
| `mori-framework` | [#4](https://github.com/Morii-OS/mori-framework/pull/4) | `mori/readme-identity` | 27 | 182 | 49 | clean |
| `mori-icon-theme` | [#3](https://github.com/Morii-OS/mori-icon-theme/pull/3) | `mori/readme-identity` | 1 | 1 | 1 | clean |
| `mori-installer` | [#4](https://github.com/Morii-OS/mori-installer/pull/4) | `mori/readme-identity` | 36 | 563 | 563 | clean |
| `mori-packaging` | [#8](https://github.com/Morii-OS/mori-packaging/pull/8) | `mori/test-status` | 2 | 2 | 2 | clean |
| `mori-preview` | [#3](https://github.com/Morii-OS/mori-preview/pull/3) | `mori/readme-identity` | 25 | 25 | 25 | clean |
| `mori-settings` | [#4](https://github.com/Morii-OS/mori-settings/pull/4) | `mori/readme-identity` | 33 | 225 | 221 | clean |
| `mori-system-monitor` | [#3](https://github.com/Morii-OS/mori-system-monitor/pull/3) | `mori/readme-identity` | 25 | 25 | 25 | clean |
| `mori-terminal` | [#3](https://github.com/Morii-OS/mori-terminal/pull/3) | `mori/readme-identity` | 26 | 26 | 26 | clean |
| `mori-text-editor` | [#3](https://github.com/Morii-OS/mori-text-editor/pull/3) | `mori/readme-identity` | 25 | 25 | 25 | clean |
| `mori-toolkit` | [#4](https://github.com/Morii-OS/mori-toolkit/pull/4) | `mori/readme-identity` | 31 | 127 | 37 | clean |
| `mori-video-player` | [#3](https://github.com/Morii-OS/mori-video-player/pull/3) | `mori/readme-identity` | 25 | 25 | 25 | clean |
| `mori-webkit` | [#2](https://github.com/Morii-OS/mori-webkit/pull/2) | `mori/readme-identity` | 1 | 1 | 1 | clean |
| `mori-xdg-desktop-portal` | [#3](https://github.com/Morii-OS/mori-xdg-desktop-portal/pull/3) | `mori/readme-identity` | 2 | 3 | 3 | clean |
| **22 pull requests** | | | **491** | **1579** | **1340** | |


## 7. Source and application identity audit

Requirement: audit the identity the *running software* presents, and do not rename internal
identifiers merely because they spell "cutefish".

The audit asked one question per surface: *does the running software introduce itself here?* If yes, it
became Mori OS. If the string is instead an identifier something else looks up, it stayed.

| surface | evidence | what this pass did | what stayed, and why |
|---|---|---|---|
| `--help` / `--version` application description | `src/main.cpp` in calculator, calendar, clock, disk-utility, preview, system-monitor, terminal, text-editor, video-player; `mori-compositor/src/core/compositor_options.cpp:18`; `mori-xdg-desktop-portal/src/main.cpp:54` | `setApplicationDescription("…")` now names Mori OS; `mori-terminal`'s hand-written `Usage:` block likewise | — |
| CMake project description (feeds package metadata) | `mori-compositor/CMakeLists.txt:5,879,891`, `mori-toolkit/CMakeLists.txt:5`, `mori-display-manager/CMakeLists.txt:5` | `DESCRIPTION "Mori OS …"` | `project(cutefish-…)` **name** kept: it is the identifier `find_package()` and the packaging tree use |
| About dialog | `mori-toolkit/src/ui/about_dialog.h:31,53` | the default documentation link is now `https://github.com/Morii-OS` | no website URL was invented; the organisation page is what actually exists |
| polkit authorisation dialog (shown before a system change) | `mori-core/{applicationsfolder,locales,privacy}/org.cutefish.*.policy`, `mori-installer/daemon/org.cutefish.installer.policy` | `<vendor>Mori OS</vendor>` and `<vendor_url>` now name Mori | the action ids `org.cutefish.*` are the ABI: policy keys, third-party callers and existing rules depend on them. The translated annotation strings beside them went back into the catalogues (§5) |
| systemd unit descriptions (journal, `systemctl status`, boot) | `mori-display-manager/data/cutefish-dm.service:2`, `mori-core/{applicationsfolder,locales,privacy}/*.service.in`, `mori-installer/daemon/cutefish-installer.service.in`, `mori-xdg-desktop-portal/data/xdg-desktop-portal-cutefish.service.in:2` | every `Description=` now reads "Mori OS …" | unit **names** (`cutefish-dm.service`, `cutefish-privacy.service`) are masked/wanted by enablement state on existing installs — migration, not edit |
| lock screen / PAM | `mori-compositor/data/cutefish-auth`, `cutefish-auth-fingerprint`, `cutefish-auth-fingerprint-fedora` | comments and the CMake descriptions of the PAM files say Mori OS | file names stay `cutefish-auth*`: `/etc/pam.d/cutefish-auth` is what the installed system and the compositor already reference |
| media session names (visible in PipeWire/pipewire-clients, some mixers) | `mori-compositor/src/shell/menubar/device_usage.cpp:192`, `mori-framework/clients/audio/volume_monitor.cpp:66` | `PW_KEY_APP_NAME` → "Mori OS Privacy", stream name → "Mori OS volume monitor" | `PW_KEY_APP_ID` stays `org.cutefish.Privacy`: app- ids are the stable key routing rules and per-application volume state are stored under |
| power-policy inhibitor (visible in `systemd-inhibit`) | `mori-core/cutefish-services/power/displaypolicy.cpp:608-609` | who/why strings → "Mori OS", "Mori OS manages lid power policy" | no test asserted these strings (checked before changing) |
| Wayland output names (display labels, `wlr-randr`-style tools) | `mori-compositor/src/compositor/output.h:59`, `src/backend/headless/headless_backend.cpp:27,38` | the primary output is `Mori-1`, subsequent ones `Mori-<n>` | `tests/subsurface_output_protocol_test.cpp:405` asserts the name, so the test moved with it — the only A-classified line this pass deleted. `cutefish_*` Wayland protocol names untouched |
| portal failure log line | `mori-xdg-desktop-portal/src/main.cpp:85` | "Cannot own the Mori OS portal service" | — |
| icon theme metadata | `mori-icon-theme/src/index.theme:3` | `Comment=` → "Mori OS icon theme." | `Name=Cutefish` stays: it is the theme directory name every `gtk-icon-theme-name`/`index.theme` lookup and existing user setting resolves |
| terminal palette preview | `mori-terminal/src/settingsdialog.cpp:207` | the sample prompt shows `user@mori`, not `user@cutefish` | — |
| agent-facing text | `mori-computer-use/src/main.rs:4,56` | the MCP server header and `INSTRUCTIONS` string describe Mori OS | `src/apps.rs:164,285` keep the desktop name `"Cutefish"`, because `XDG_CURRENT_DESKTOP` / `DesktopNames=` / `OnlyShowIn=` are one coupled set — see §12 |
| pkg-config descriptions | `mori-webkit/Source/WebKit/cutefish-webkit.pc.in:6`, `mori-packaging/debian/cutefish-ghostty-vt/debian/cutefish-ghostty-vt.pc.in:5` | descriptions name Mori OS | `Name:` and the `.pc` filename stay `cutefish-webkit`: they are what `pkg-config --exists cutefish-webkit` and `Build-Depends` resolve |
| kernel-module drop-in comment | `mori-packaging/debian/cutefish-desktop/debian/cutefish-nouveau-atomic.conf:1` | comment names the Mori OS compositor | the file name and `options nouveau atomic=1` are functional |
| screenshots, wallpapers, boot artwork | `mori-icon-theme`, `mori-wallpapers`, `mori-boot-theme`, `mori-*/screenshots/` | **not touched by this pass** | swapping artwork is not a text edit; the approved Mori Bloom files are not in any repository yet (§13) |

Internal identifiers were *not* renamed for spelling: `cutefish::` namespaces, `Cf` class prefixes,
`CF_CRITICAL` and friends, CMake targets (`CutefishClients`, `CutefishFiles`, `CutefishPdf`), gettext
domains (`cutefish-clock`), include paths `#include <cutefish/…>`, the build option names
(`-DPORT=Cutefish`, `CUTEFISH_ENABLE_XWAYLAND`) and the Wayland/X11 protocol names all remain, because
renaming them changes an interface without changing what a user reads.


## 8. Package naming

Audited separately from the string work, because a package name is an interface a user's upgrade
travels across. The result is [PACKAGE_IDENTITY_MIGRATION.md](PACKAGE_IDENTITY_MIGRATION.md):
26 source packages, 27 binary packages, 26 names still to migrate, the dependency graph that fixes
the order, the transitional mechanics, the `dpkg-divert` trap in `cutefish-release`, the test matrix,
and the rollback arithmetic. **Nothing in it has been published or merged**; the plan is executable
only after the archive exists, and the archive is the owner's call.

The audit that §4 of the plan is built on, measured from `mori-packaging/debian/*/debian/control` at
`26d67b7`:

| measured | value |
|---|---|
| source packages | 26 |
| binary packages | 27 (`cutefish-desktop` builds `cutefish-desktop` **and** `cutefish-release`) |
| binary names beginning `cutefish-` | 25 |
| binary names containing the word | 1 more — `xdg-desktop-portal-cutefish` |
| already carrying Mori's name | 1 — `mori-plymouth-theme`, and it is the reference implementation of the whole mechanic (`Provides: cutefish-plymouth-theme (= ${binary:Version})`, `Replaces`, `Breaks`) |
| names still to migrate | **26** |
| `cutefish-*.desktop` files | 18 — 17 application/autostart entries + 1 Wayland session; **none renamed by the plan**, because a `.desktop` filename is what `OnlyShowIn`, bookmarks and existing launchers resolve through |
| packages published nightly | 49, `trixie-nightly` amd64 + arm64 (run 51842616029, `Repository` job) |

Dependency levels, which fix the order: level 0 — toolkit, icon-theme, wallpapers, qt-plugins, webkit,
ghostty-vt-dev, release; level 1 — framework plus the ten toolkit-only applications; level 2 —
compositor, core, filemanager, settings; level 3 — computer-use, xdg-desktop-portal-cutefish, dm;
level 4 — `cutefish-desktop`, which depends on 23 of the other 26.

Waves 0–7 turn that into publishing actions, with a gate per wave: Wave 0 decides and records the seven
naming questions (no upload); Wave 1 the five level-0 packages nobody else depends on; Wave 2
`cutefish-toolkit` alone; Wave 3 framework and the applications; Wave 4 level 2; Wave 5 level 3; Wave 6
`cutefish-release` then `cutefish-desktop`; Wave 7 retires the transitionals. The mechanics in every
wave are the same: the real package under the new name first with `Provides`/`Replaces`/`Breaks`
against the old one, the transitional in the following upload, and a version bound that cannot let the
two file sets coexist.

Three properties of the current tree make a naive rename unsafe, and the plan is written around them:

- `cutefish-release.preinst` runs `dpkg-divert --package cutefish-release`; renaming the package while a
  divert is registered under its name leaves an **orphan divert** that outlives the package that asked
  for it, so the divert has to be transferred, not re-issued.
- `/usr/lib/os-release` is already Mori's content (`ID=mori`, `ID_LIKE=debian`,
  `PRETTY_NAME="Mori OS @VERSION@ (trixie)"`) while the package that ships it is named `cutefish-release`.
- The `Install` job cannot grade this work: it installs 27 `.deb` per architecture **into a fresh Debian
  trixie**, and its output is still `Ign:1 file:/repo trixie-nightly InRelease`, because
  `mori-packaging/.github/workflows/build.yml:533-534` never passes `signed-by=/repo/mori.asc`. An
  upgrade-across-a-rename test does not exist in CI yet, and seven verification steps (§8 of the plan)
  are named that must be run per wave before it is declared done.

The plan ends with what it cannot answer: there is no published archive to migrate anyone *from*, and the
version policy is undecided (`1.0+git…+ci…` versus `1.0~git…-1+ci…` changes whether a renamed package
sorts above or below the one it replaces). Both are owner decisions, listed as blockers rather than
resolved by assumption.


## 9. Legal attribution and licensing

Nothing classified B was deleted by this pass in the sense that matters: no attribution, licence,
copyright or historical record was removed from the organisation. The B population **grew** by 79 rows
(794 → 873), and both movements inside it are accounted for row by row:

| B rule | before | after | |
|---|---:|---:|---|
| `work-record` (this project's own action logs, handoffs, prompts, reports) | 227 | 307 | +80 lines from `PHASE35-ACTION-LOG.md` and `PHASE3-ACTION-LOG.md`, which this `mori-os` branch merges into the documentation chain — records of work done under the old name, kept because they are history |
| `upstream-mirror-verbatim` (documents `mori-os` carries as upstream wrote them) | 174 | 174 | unchanged |
| `legal-file` (copyright / `debian/copyright` / `LICENSE` / `NOTICE`) | 148 | 148 | unchanged |
| `provenance-comment` (source comments naming where code came from) | 48 | 48 | unchanged |
| `upstream-repo-link` | 42 | 41 | −1: the `--msgid-bugs-address` line in `mori-toolkit/cmake/CutefishTranslationsUpdate.cmake`, which now reads the address from the `.pot` instead of hard-coding upstream's |
| `project-record-doc` | 36 | 36 | unchanged |
| `legal-notice-line` | 34 | 34 | unchanged |
| `attribution-sentence` | 33 | 33 | unchanged |
| `dep5-upstream` (quilt-style `Origin:`/`Upstream:` metadata) | 25 | 25 | unchanged |
| `legal-notice-entry` (translated licence notices, including the CJK forms) | 23 | 23 | unchanged |
| `prose-provenance/manual` | 4 | 4 | unchanged |

Where the historical record lives now:

- **One central notice**: `mori-os/UPSTREAM_ATTRIBUTION.md` is the place upstream is acknowledged, and
  every repository README rewritten in this chain points at it rather than repeating a paragraph —
  the point being that the acknowledgement exists in one file that can be kept correct.
- **Per-repository provenance is one short paragraph, not a rewrite.** Each README states plainly what
  Mori OS took from Cutefish and what it changed. Requirement: *do not paste a Mori paragraph above a
  still-standing Cutefish introduction* — the `user-facing-text` rule counted 37 of those before this
  pass and 35 remain, all of them naming/provenance explanations rather than introductions (§11).
- **Licence headers were left alone as a rule**, including `Copyright … Cutefish` lines, SPDX
  identifiers, `debian/copyright` dep5 blocks and the translated Apple Public Source License notice in
  `mori-settings` — 214 lines of that catalogue were stale (4 of its 5 upstream-named strings) but the
  APSL notice itself was **kept** in all 23 catalogues because it is a licence obligation, not branding.
- **Unresolved items stay separate**: image credits in `mori-wallpapers`, and the repositories the API
  reports without a single licence (`mori-packaging`, `mori-webkit`), remain recorded in
  `docs/LICENCES.md` / `UPSTREAM_ATTRIBUTION.md`. This pass did not "resolve" them by editing them, and
  did not count them as attribution work.


## 10. Repository organisation and presentation

Measured through the API at the time this report was written, not from memory of an edit.

**Repository descriptions — 29 of 29 lead with Mori.** None opens with the upstream name; 25 acknowledge
the base in the same sentence (`"Based on Cutefish OS <project>"`). The four that do not are exactly the
four with no upstream base:

| repository | description, verbatim opening |
|---|---|
| `mori-screenshot` | "Reserved for a Mori OS screenshot application. No direct upstream equivalent: …" |
| `mori-documentation` | "Reserved to become the Mori OS website. The documentation itself lives in `mori-os/docs` …" |
| `mori-boot-theme` | "The Mori OS boot splash and boot menu: the Mori Bloom Plymouth theme and the Mori GRUB theme. Written for Mori rather th…" |
| `.github` | "Organisation profile, community health files, and the shared Mori component build recipe …" |

Two of those are **honest placeholders**: they say what the repository is reserved for and where the
content actually lives today, rather than pretending to source that does not exist. No repository in the
organisation describes a capability it does not contain, and no source was invented to fill one.

**Homepages.** 27 repositories point at `https://github.com/Morii-OS/mori-os`; `mori-os` and `.github`
point at the organisation page. No repository advertises a domain that does not resolve.

**README openings.** 24 of the 26 repository READMEs that exist open with a Mori-first heading
(`# Mori Compositor`, …). The exceptions are the two reserved placeholders, which title themselves by
repository name and say so in the next line. The organisation's own `mori-os/README.md` states the
relationship in its first paragraph and that the desktop built from these repositories today is still
upstream's — the pass did not convert that sentence into a claim.

**Badges.** There are no status badges in any Mori markdown file (the only `img.shields.io` string in
the organisation is inside `mori-webkit`'s vendored ANGLE tree). Nothing in the presentation asserts a
build, a release or a coverage number that was not observed, and no upstream-based ISO is labelled a
Mori release.

**Documentation links.** `mori-os/README.md` carries the document table and `mori-os/docs/README.md` the
`docs/` index; both were missing the Phase 3.5 log, and this pull request adds three rows/entries —
`PHASE35-ACTION-LOG.md`, [MORI-IDENTITY-INDEPENDENCE-REPORT.md](MORI-IDENTITY-INDEPENDENCE-REPORT.md)
and [PACKAGE_IDENTITY_MIGRATION.md](PACKAGE_IDENTITY_MIGRATION.md) — so the two records this pass produced
are reachable from the index rather than only from a `git ls`. `scripts/check-docs.sh` validates every
relative link and anchor in those files (§11).

**Presentation still owed by the owner, not by this pass:** the organisation's profile README, the
`mori-documentation` site, and the repository *topics* — none of which this pass invented content for.


## 11. Verification after implementation

| repository | before C | after C | removed | before D | after D | after total |
|---|---:|---:|---:|---:|---:|---:|
| `mori-compositor` | 34 | 0 | 34 | 1,351 | 1,349 | 5,362 |
| `mori-toolkit` | 29 | 4 | 25 | 539 | 535 | 1,439 |
| `mori-framework` | 31 | 8 | 23 | 404 | 402 | 871 |
| `mori-core` | 134 | 1 | 133 | 556 | 551 | 2,691 |
| `mori-display-manager` | 25 | 1 | 24 | 111 | 109 | 156 |
| `mori-files` | 26 | 2 | 24 | 186 | 186 | 508 |
| `mori-settings` | 215 | 2 | 214 | 258 | 258 | 1,284 |
| `mori-terminal` | 27 | 1 | 26 | 54 | 54 | 368 |
| `mori-text-editor` | 25 | 0 | 25 | 43 | 43 | 431 |
| `mori-preview` | 25 | 0 | 25 | 50 | 50 | 394 |
| `mori-video-player` | 25 | 0 | 25 | 59 | 59 | 401 |
| `mori-calendar` | 25 | 0 | 25 | 60 | 60 | 494 |
| `mori-calculator` | 25 | 0 | 25 | 33 | 33 | 148 |
| `mori-clock` | 25 | 0 | 25 | 83 | 83 | 644 |
| `mori-disk-utility` | 25 | 0 | 25 | 45 | 45 | 571 |
| `mori-system-monitor` | 25 | 0 | 25 | 42 | 42 | 296 |
| `mori-installer` | 543 | 0 | 543 | 109 | 109 | 407 |
| `mori-xdg-desktop-portal` | 4 | 1 | 3 | 68 | 68 | 159 |
| `mori-computer-use` | 5 | 2 | 3 | 32 | 32 | 37 |
| `mori-webkit` | 10 | 9 | 1 | 75 | 75 | 760 |
| `mori-icon-theme` | 4 | 3 | 1 | 1 | 1 | 36 |
| `mori-packaging` | 7 | 5 | 2 | 202 | 202 | 378 |
| `.github` | 0 | 0 | 0 | 8 | 8 | 30 |
| `mori-boot-theme` | 0 | 0 | 0 | 2 | 2 | 4 |
| `mori-documentation` | 1 | 1 | 0 | 2 | 2 | 3 |
| `mori-os` | 22 | 22 | 0 | 131 | 130 | 696 |
| `mori-qt-plugins` | 1 | 1 | 0 | 41 | 41 | 96 |
| `mori-screenshot` | 0 | 0 | 0 | 1 | 1 | 1 |
| `mori-wallpapers` | 0 | 0 | 0 | 3 | 3 | 6 |
| **all 29** | **1,318** | **63** | **1,256** | | | **18,671** |

*removed* counts rows that exist in the candidate scan and not in the implementation scan, so it is a gross figure: organisation-wide 1,256 rows went and 1 was written, which is the net 1,318 → 63. The written row sits in `mori-settings` (214 removed against a net fall of 213) and it is a comment that has to name both systems to explain a compatibility switch — §12 item 5.

**Which rules the C population was made of, before and after**

| rule (what kind of text it is) | before | after |
|---|---:|---:|
| translated-ui-string | 799 | 0 |
| gettext-header | 398 | 0 |
| comment | 35 | 21 |
| package-description-text | 12 | 0 |
| application-description | 7 | 0 |
| help-or-banner-text | 5 | 0 |
| polkit-or-notification-text | 4 | 0 |
| output-display-name/manual | 3 | 0 |
| user-facing-message/manual | 2 | 0 |
| media-or-session-app-name | 2 | 0 |
| cmake-option-help/manual | 2 | 0 |
| user-facing-text | 37 | 35 |
| logind-inhibitor-why/manual | 1 | 0 |
| logind-inhibitor-who/manual | 1 | 0 |
| preview-sample-text/manual | 1 | 0 |
| desktop-or-theme-label | 2 | 1 |
| agent-instructions/manual | 1 | 0 |
| packaging-file-text | 3 | 3 |
| fallback-desktop-name/manual | 2 | 2 |
| ui-string | 1 | 1 |

**What was removed, per repository** (inventory rows that exist in the candidate scan and not in the implementation scan; the A/B/D rows are explained in §12)

| repository | PR | commits in the PR | identity commits | files | catalogue files | A | B | C | D |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `mori-compositor` | 4 | 4 | 2 | 34 | 24 | 1 | 0 | 34 | 2 |
| `mori-toolkit` | 4 | 4 | 2 | 29 | 24 | 0 | 1 | 25 | 4 |
| `mori-framework` | 4 | 4 | 2 | 25 | 24 | 0 | 0 | 23 | 2 |
| `mori-core` | 4 | 4 | 2 | 39 | 24 | 0 | 0 | 133 | 5 |
| `mori-display-manager` | 3 | 2 | 2 | 26 | 24 | 0 | 0 | 24 | 2 |
| `mori-files` | 4 | 3 | 1 | 24 | 24 | 0 | 0 | 24 | 0 |
| `mori-settings` | 4 | 5 | 2 | 26 | 24 | 0 | 0 | 214 | 0 |
| `mori-terminal` | 3 | 3 | 3 | 26 | 24 | 0 | 0 | 26 | 0 |
| `mori-text-editor` | 3 | 2 | 2 | 25 | 24 | 0 | 0 | 25 | 0 |
| `mori-preview` | 3 | 2 | 2 | 25 | 24 | 0 | 0 | 25 | 0 |
| `mori-video-player` | 3 | 2 | 2 | 25 | 24 | 0 | 0 | 25 | 0 |
| `mori-calendar` | 3 | 2 | 2 | 25 | 24 | 0 | 0 | 25 | 0 |
| `mori-calculator` | 3 | 2 | 2 | 25 | 24 | 0 | 0 | 25 | 0 |
| `mori-clock` | 3 | 2 | 2 | 25 | 24 | 0 | 0 | 25 | 0 |
| `mori-disk-utility` | 3 | 2 | 2 | 25 | 24 | 0 | 0 | 25 | 0 |
| `mori-system-monitor` | 3 | 2 | 2 | 25 | 24 | 0 | 0 | 25 | 0 |
| `mori-installer` | 4 | 6 | 2 | 26 | 24 | 0 | 0 | 543 | 0 |
| `mori-xdg-desktop-portal` | 3 | 1 | 1 | 2 | 0 | 0 | 0 | 3 | 0 |
| `mori-computer-use` | 2 | 1 | 1 | 2 | 0 | 0 | 0 | 3 | 0 |
| `mori-webkit` | 2 | 1 | 1 | 1 | 0 | 0 | 0 | 1 | 0 |
| `mori-icon-theme` | 3 | 1 | 1 | 1 | 0 | 0 | 0 | 1 | 0 |
| `mori-packaging` | 8 | 1 | 1 | 2 | 0 | 0 | 0 | 2 | 0 |
| `mori-os` | #9 | 20 | 5 | 8 | 0 | 0 | 0 | 0 | 1 |
| **22 component repositories** | | | | **463** | **408** | **1** | **1** | **1,256** | **15** |

`files` and `catalogue files` are counted against each repository's own `cand` tip — what this pass changed. The pull-request diffstats are against each PR's base and therefore also carry the branches these merge on top of, which is why they total 491 files rather than 463.

`mori-os` is this report and the migration plan: 5 commits writing them, 8 files against the chain tip it builds on (its pull request shows 7 against its own base, because the Phase 3 log it merges is already in that base). Its A/B/C/D row is the `docs/PHASE4-BLUEPRINT.md` line trimmed to what has been measured, and the 80 action-log rows it brings in are counted as additions, not removals — §1.

**The 63 rows that remain, by file**

| repository | file | rule | lines |
|---|---|---|---|
| `mori-computer-use` | `src/apps.rs` | fallback-desktop-name/manual | 164, 285 |
| `mori-core` | `session/cutefish-wayland.desktop` | user-facing-text | 7 |
| `mori-display-manager` | `README.md` | user-facing-text | 36 |
| `mori-documentation` | `README.md` | user-facing-text | 16 |
| `mori-files` | `src/core/config.h` | comment | 15, 18 |
| `mori-framework` | `clients/CMakeLists.txt` | comment | 2, 14 |
| `mori-framework` | `cmake/CutefishFrameworkHelpers.cmake` | comment | 3, 5 |
| `mori-framework` | `README.md` | user-facing-text | 7, 9, 12, 62 |
| `mori-icon-theme` | `src/index.theme` | desktop-or-theme-label | 2 |
| `mori-icon-theme` | `README.md` | user-facing-text | 12, 22 |
| `mori-os` | `scripts/check-docs.sh` | comment | 10 |
| `mori-os` | `README.md` | user-facing-text | 10, 16, 22, 47, 89, 116 |
| `mori-os` | `docs/LICENCES.md` | user-facing-text | 181 |
| `mori-os` | `docs/LOCAL_DEVELOPMENT.md` | user-facing-text | 3, 4, 36, 187, 199 |
| `mori-os` | `docs/PHASE4-BLUEPRINT.md` | user-facing-text | 20, 76, 252 |
| `mori-os` | `docs/README.md` | user-facing-text | 4, 9, 18, 20 |
| `mori-os` | `docs/WEBSITE.md` | user-facing-text | 108 |
| `mori-os` | `docs/translating.md` | user-facing-text | 54 |
| `mori-packaging` | `debian/cutefish-compositor/debian/rules` | packaging-file-text | 9 |
| `mori-packaging` | `debian/cutefish-desktop/debian/control` | packaging-file-text | 34 |
| `mori-packaging` | `debian/cutefish-webkit/debian/rules` | packaging-file-text | 13 |
| `mori-packaging` | `README.md` | user-facing-text | 9, 156 |
| `mori-qt-plugins` | `README.md` | user-facing-text | 30 |
| `mori-settings` | `src/pages/about/aboutinfo.h` | comment | 16 |
| `mori-settings` | `src/pages/about/aboutinfo.cpp` | ui-string | 66 |
| `mori-terminal` | `lib/CMakeLists.txt` | comment | 1 |
| `mori-toolkit` | `cmake/CutefishTranslationsCheck.cmake` | comment | 2 |
| `mori-toolkit` | `cmake/CutefishTranslationsUpdate.cmake` | comment | 2 |
| `mori-toolkit` | `src/ui/file_chooser.h` | comment | 18 |
| `mori-toolkit` | `src/ui/thumbnail_cache.h` | comment | 17 |
| `mori-webkit` | `Source/WTF/wtf/PlatformEnable.h` | comment | 106 |
| `mori-webkit` | `Source/WTF/wtf/PlatformEnableCutefish.h` | comment | 11 |
| `mori-webkit` | `Source/WTF/wtf/PlatformLegacy.h` | comment | 51 |
| `mori-webkit` | `Source/WTF/wtf/Threading.cpp` | comment | 135 |
| `mori-webkit` | `Source/bmalloc/bmalloc/BPlatform.h` | comment | 122 |
| `mori-webkit` | `Source/cmake/OptionsCommon.cmake` | comment | 286 |
| `mori-webkit` | `Source/cmake/OptionsCutefish.cmake` | comment | 88 |
| `mori-webkit` | `Source/cmake/WebKitCommon.cmake` | comment | 101 |
| `mori-webkit` | `README.md` | user-facing-text | 30 |
| `mori-xdg-desktop-portal` | `README.md` | user-facing-text | 45 |

63 rows in 40 file/rule groups across 15 repositories.

Each of the 63 rows is listed below with the reason it stayed, and file by file in the table before this
one. None is text whose only job is to introduce the product; every one is either (i) an explanation of
the upstream relationship, which is the attribution requirement, (ii) a technical identifier another
component looks up, (iii) a factual statement about the machine or about upstream's own repositories, or
(iv) part of the migration that [PACKAGE_IDENTITY_MIGRATION.md](PACKAGE_IDENTITY_MIGRATION.md) schedules
rather than an edit.

| repository | remaining C | why they are not defects |
|---|---:|---|
| `mori-webkit` | 9 | upstream WebKit's own port machinery — `BPLATFORM_CUTEFISH`, `WTF_PLATFORM_CUTEFISH`, `PlatformEnableCutefish.h`, `OptionsCutefish.cmake` and the comments that name the port — plus `README.md`'s literal build invocation. They are the port's ABI inside a fork; renaming one is a port change, not a branding change. |
| `mori-os` | 22 | `README.md` (6) is the attribution prose itself and the acknowledgement that the desktop built from these repositories today is still upstream's; `docs/README.md` (4) indexes **upstream's own documents** by their own titles; `docs/LOCAL_DEVELOPMENT.md` (5) describes the development laptop, which really runs an installed Cutefish OS (`ID=cutefish`) — restating that as Mori would make the document false; `docs/PHASE4-BLUEPRINT.md` (3) is open tasks written as "`cutefish-*` names are wrong here", i.e. the instruction, not the branding; `docs/WEBSITE.md` counts the mentions still to write; `docs/translating.md` tells translators to leave product names alone; `docs/LICENCES.md` lists package names; `scripts/check-docs.sh` is the gate that enforces this rule, and a gate whose own text is exempt from the rule is not a gate. |
| `mori-framework` | 8 | the README "Naming." paragraph and the three CMake package names (`CutefishClients`, `CutefishFiles`, `CutefishPdf`) it explains, plus the four comments that document the installed include path `<cutefish/<module>/…>` — a path every client compiles against. |
| `mori-packaging` | 5 | `-DCUTEFISH_ENABLE_XWAYLAND=ON`, `-DPORT=Cutefish`, the `xdg-desktop-portal-cutefish` dependency in `cutefish-desktop`'s `control`, and the README's two naming paragraphs. All are build- or package-level identifiers whose rename is exactly what the migration plan sequences (§8). |
| `mori-toolkit` | 4 | two comments naming sibling CMake modules (`CutefishTranslations.cmake`) — a file path, not a product claim — and two naming real runtime objects: the `xdg-desktop-portal-cutefish` process and the `fail/cutefish` marker path. |
| `mori-icon-theme` | 3 | the README naming paragraph, its `set … Cutefish` instruction, and `Name=Cutefish` in `src/index.theme`: the theme directory label that every existing user setting and `Inherits=` chain resolves through. |
| `mori-computer-use` | 2 | the `XDG_CURRENT_DESKTOP` fallback value and the `vec!["Cutefish"]` fixture beside it — one coupled set with `DesktopNames=` and `OnlyShowIn=`, see §12. |
| `mori-files` | 2 | the `os-release` compatibility comments in the file that implements it: the code has to name both systems to explain which one it is looking at. |
| `mori-settings` | 2 | the same compatibility switch — one comment, and one `//` line above the About-page string that reports `ID=cutefish`. |
| `mori-core` | 1 | `DesktopNames=Cutefish;` in the Wayland session entry, which is what makes an existing `OnlyShowIn=`/`NotShowIn=` configuration keep working. |
| `mori-display-manager` | 1 | `User=cutefish`: the system account the display manager runs as on every existing install. |
| `mori-documentation` | 1 | a row in a table of **upstream's** repositories (`cutefishos/cutefish`, `cutefishos.github.io`) — a factual record of where the content lives, and the reason this repository is still a placeholder. |
| `mori-qt-plugins` | 1 | the README naming paragraph: `cutefish` is the platform-theme key Qt looks up. |
| `mori-terminal` | 1 | a comment explaining that libghostty-vt is vendored under upstream's own library name. |
| `mori-xdg-desktop-portal` | 1 | the README naming paragraph: `xdg-desktop-portal-cutefish` is the package name and `desktop_names` is a matching key. |

63 rows across 15 repositories. Every repository that speaks to an end user is at **zero**: the
compositor, the installer, the eight apps that still carried stale branding (calculator, calendar,
clock, disk-utility, preview, system-monitor, text-editor, video-player) and `mori-screenshot`, which
holds a README and nothing else. The remaining three of the 14 zeros are `.github`, `mori-boot-theme` and
`mori-wallpapers` — and `.github` is worth naming, because its
CI recipe, issue and pull-request templates and organisation profile were only scanned after the
`/.git`-path bug described in §2 and §12: 30 rows there, A 1 / B 21 / D 8, **none** of them C.

**Gates that were run**

| gate | scope | result |
|---|---|---|
| full organisation re-scan with the same classifier, candidate trees | 29 repositories, 3,808 files holding at least one occurrence | 19,864 rows, 0 unclassified |
| full organisation re-scan with the same classifier, implementation trees | 29 repositories | 18,671 rows, 0 unclassified |
| removed-line accounting | every line deleted by the 22 branches | 1,274 of 1,274 matched an inventory row; **0 unexpected deletions** |
| appeared-line accounting | every line the branches added that names the upstream product | 81 rows, every one traced: 76 in `PHASE35-ACTION-LOG.md`, 4 in `PHASE3-ACTION-LOG.md`, 1 comment in `mori-settings` |
| `msgfmt -c --check` | all 408 `.po`/`.pot` files in the organisation | **0 hard failures** |
| catalogue bug-address audit | all 408 files | 408 point at a `Morii-OS` repository, 0 at upstream |
| stale-`msgid` audit after the resync | installer, settings, core | 0 stale strings in installer and core; 1 in settings, deliberately kept as a B licence notice (§9) |
| `cmake -P CutefishTranslationsUpdate.cmake` twice on a scratch domain | mori-toolkit | header preserved on run 1, no-op on run 2, output matches the committed `.pot` |
| grep for assertions on every changed string | mori-compositor, mori-core, mori-framework, mori-computer-use, mori-terminal | 1 assertion found and moved with its string; the rest of the `"Cutefish-"+name` hits are self-contained fixtures |
| Actions runs on the identity branches | 19 repositories with a workflow, plus this `mori-os` documentation run | see the table below |
| `mori-os/scripts/check-docs.sh` | this repository's documents, links, anchors, first-line identity rule | `ok: 21 documents, links and anchors resolve (5 structural note(s))` |

Five structural notes, not failures: four were already there, and the fifth is this report's own fenced
shell block, whose `# ` comment lines the heading counter reads as level-one headings — the same way it
already reads `DEVELOPMENT_SETUP.md`.

**A green workflow is not the evidence for this pass.** The `Build` workflow compiles and runs the
repositories' own tests; it does not read the identity of the product. The evidence is the two scans
above and the row-level inventory they produce. Conversely, three repositories cannot produce a check at
all on this branch — `mori-packaging` has no `pull_request` trigger, and `mori-computer-use` and
`mori-webkit` have no workflow — so their proof is the diff and the scan, and this report says so instead
of implying a green tick that does not exist.

**CI runs on the identity branches, read from the Actions API and its job logs**

| repository | PR | run on the branch | job conclusion | `ctest` lines counted in the job log |
|---|---:|---|---|---|
| `mori-compositor` | 4 | [`51888137663`](https://github.com/Morii-OS/mori-compositor/actions/runs/51888137663) | build / trixie:success | ran=183 passed=183 failed=0 |
| `mori-toolkit` | 4 | [`51888139846`](https://github.com/Morii-OS/mori-toolkit/actions/runs/51888139846) | build / trixie:success | ran=765 passed=765 failed=0 |
| `mori-framework` | 4 | [`51888142189`](https://github.com/Morii-OS/mori-framework/actions/runs/51888142189) | build / trixie:success | ran=198 passed=197 failed=0 |
| `mori-core` | 4 | [`51888146552`](https://github.com/Morii-OS/mori-core/actions/runs/51888146552) | build / trixie:success | ran=31 passed=30 failed=0 |
| `mori-display-manager` | 3 | [`51888148966`](https://github.com/Morii-OS/mori-display-manager/actions/runs/51888148966) | build / trixie:success | ran=2 passed=2 failed=0 |
| `mori-files` | 4 | [`51888151422`](https://github.com/Morii-OS/mori-files/actions/runs/51888151422) | build / trixie:success | ran=33 passed=33 failed=0 |
| `mori-settings` | 4 | [`51888155714`](https://github.com/Morii-OS/mori-settings/actions/runs/51888155714) | build / trixie:success | ran=178 passed=177 failed=0 |
| `mori-terminal` | 3 | [`51889509611`](https://github.com/Morii-OS/mori-terminal/actions/runs/51889509611) | build / trixie:success | ran=108 passed=107 failed=0 |
| `mori-text-editor` | 3 | [`51888160807`](https://github.com/Morii-OS/mori-text-editor/actions/runs/51888160807) | build / trixie:success | ran=77 passed=77 failed=0 |
| `mori-preview` | 3 | [`51888164816`](https://github.com/Morii-OS/mori-preview/actions/runs/51888164816) | build / trixie:success | ran=66 passed=66 failed=0 |
| `mori-video-player` | 3 | [`51888166805`](https://github.com/Morii-OS/mori-video-player/actions/runs/51888166805) | build / trixie:success | ran=58 passed=58 failed=0 |
| `mori-calendar` | 3 | [`51888169353`](https://github.com/Morii-OS/mori-calendar/actions/runs/51888169353) | build / trixie:success | ran=92 passed=92 failed=0 |
| `mori-calculator` | 3 | [`51888170840`](https://github.com/Morii-OS/mori-calculator/actions/runs/51888170840) | build / trixie:success | ran=43 passed=43 failed=0 |
| `mori-clock` | 3 | [`51888174070`](https://github.com/Morii-OS/mori-clock/actions/runs/51888174070) | build / trixie:failure | ran=218 passed=217 failed=1 |
| `mori-disk-utility` | 3 | [`51888175957`](https://github.com/Morii-OS/mori-disk-utility/actions/runs/51888175957) | build / trixie:success | ran=301 passed=301 failed=0 |
| `mori-system-monitor` | 3 | [`51888177992`](https://github.com/Morii-OS/mori-system-monitor/actions/runs/51888177992) | build / trixie:success | ran=49 passed=48 failed=0 |
| `mori-installer` | 4 | [`51888180782`](https://github.com/Morii-OS/mori-installer/actions/runs/51888180782) | build / trixie:success | ran=43 passed=43 failed=0 |
| `mori-xdg-desktop-portal` | 3 | [`51888183018`](https://github.com/Morii-OS/mori-xdg-desktop-portal/actions/runs/51888183018) | build / trixie:success | ran=1 passed=1 failed=0 |
| `mori-computer-use` | 2 | no run | — | the repository has no workflow at all |
| `mori-webkit` | 2 | no run | — | the repository has no workflow at all |
| `mori-icon-theme` | 3 | [`51888190130`](https://github.com/Morii-OS/mori-icon-theme/actions/runs/51888190130) | build / trixie:success | no test step in this job (asset repository) |
| `mori-packaging` | 8 | no run | — | its `Build packages` workflow triggers on schedule and workflow_dispatch only |
| `mori-screenshot` | — | no run | — | not changed by this pass |
| `mori-documentation` | — | no run | — | not changed by this pass |
| `mori-wallpapers` | — | no run | — | not changed by this pass |
| `mori-boot-theme` | — | no run | — | not changed by this pass |
| `.github` | — | no run | — | not changed by this pass |
| `mori-os` | 9 | [`51897043552`](https://github.com/Morii-OS/mori-os/actions/runs/51897043552) | Documentation / *links, anchors, whose document this is*: success | no `ctest` here: the gate is `scripts/check-docs.sh`, which the job ran and reported `ok: 21 documents`; the branch's first commit had its own green run, [`51892591844`](https://github.com/Morii-OS/mori-os/actions/runs/51892591844) |

`ran` counts the `N/M Test #K:` lines ctest prints; `passed` counts the lines ending `Passed`. Where
`ran` is one above `passed` the difference is a case ctest reported as skipped or as "Compiled, not
tested", not a failure — the job conclusion column is authoritative. Nine repositories have no
`ctest` output at all beyond what is shown, and `mori-icon-theme` is an asset repository whose job
configures and installs without a test step.

Aggregate read off these logs: **19 of the 20 runs that exist are green**, one failed. The nineteen
component jobs contain 2,446 `ctest` result lines of which **2,440 ended `Passed`** and one is the
`mori-clock` failure above; the twentieth run is this repository's documentation gate and has no tests
to count. **No failure on this branch was caused by an identity change**; §12 item 7
gives the measured mechanism of the one that happened, with a control run of the base commit dispatched
at the same wall-clock hour to separate the two explanations.

One extra run was made deliberately for diagnosis: `mori-clock` workflow_dispatch
[51890347169](https://github.com/Morii-OS/mori-clock/actions/runs/51890347169) on the **base** commit
`d44e695`, which failed the same test with the same message, and is the control that separates this
branch from the repository's own time-dependent layout assertion (§12 item 7). No other repository
needed a control run, and no run was re-triggered to turn a result green.


## 12. Unexpected references

Eleven things this pass found that were not in the brief, each with what was done about it.

1. **The earlier branding never reached the translations.** 408 stale `msgid` lines in 72 catalogue
   files, invisible in `src/`, invisible in a README, and the reason a Polish or Japanese user still saw
   the upstream name in the installer (§5). Fixed by resync, with the translations carried across.
2. **A "branding fix" that would have been a regression.** `mori-computer-use/src/apps.rs:164` and
   `:285` must keep the desktop name `"Cutefish"`: `XDG_CURRENT_DESKTOP`, `DesktopNames=` in the session
   entry and `OnlyShowIn=` in the desktop files are matched as one set by `listed_in()`, which is
   case-insensitive but not name-crossing. Renaming the fallback would fail
   `assert!(hidden("NotShowIn=GNOME;Cutefish;"))` and
   `assert!(!hidden("OnlyShowIn=GNOME;cutefish;"))`. A prepared edit was reverted and the two rows are
   now classified C-with-reason instead.
3. **One test asserted a string this pass changed.** `mori-compositor/tests/subsurface_output_protocol_test.cpp:405`
   expects the output name; it moved with `Output::name` (`"Cutefish-1"` → `"Mori-1"`). It is the only
   A-classified row that disappeared. The other `"Cutefish-" + name` occurrences in that repository are
   self-contained fixtures and stayed. Before changing the logind inhibitor who/why strings, the PipeWire
   names and `user@cutefish`, the tree was searched for assertions on them; there are none.
4. **`mori-os` cannot see its own new root documents.** `.gitignore` there is an allow-list (`/*`
   followed by one `!` per tracked file), so this report and the migration plan would have been silently
   untracked — the same trap that hid `docs-deploy.yml` until someone tried to replace it. Two `!/…`
   lines were added in this pull request, and `scripts/check-docs.sh` now counts 21 documents instead of 19.
5. **This pass created exactly one new upstream-named line**: `mori-settings/src/pages/about/aboutinfo.h:16`,
   a comment that has to name both systems to explain which one `os-release` is reporting. It is listed
   rather than hidden, and it is why §1 says 81 rows appeared.
6. **CI cannot attest to three of these repositories.** `mori-packaging` triggers on `schedule` and
   `workflow_dispatch` only, so its `pull_request` run does not exist; `mori-computer-use` and
   `mori-webkit` have no workflows at all. For those three the evidence in this report is the diff, the
   inventory and the scheduled run of the chain tip — explicitly not a green check on the branch.
7. **A pre-existing test that fails by wall-clock, found while verifying — and then proved so.**
   `mori-clock` run 51888174070 failed `Languages/FitTest.EveryPageWithContent/pl`:
   `add city: "Wczoraj, -15:30 GODZ." needs 123x14 in 120 of 290.0,25.0`. `.github/ci/build.sh:125` pins
   the container's timezone to `Asia/Kolkata`, so a UTC−10 city in the Add City results sits 15:30 behind
   it, and which day word the caption carries depends on the hour the job runs. Control run
   [51890347169](https://github.com/Morii-OS/mori-clock/actions/runs/51890347169) dispatched the **base
   commit `d44e695`** — no identity change of any kind — at 03:24 UTC: it failed the same test with the
   byte-identical message at 03:42 UTC, while that same commit had passed the same test at 18:10 UTC
   (run 51826064187). This branch's only changes to that repository are one `setApplicationDescription`
   line and 23 catalogue headers. So `mori-clock` #3 stays red for a reason unrelated to identity, and the
   product defect — a Polish caption that overflows a 120 px slot for one third of the day — is reported
   here rather than quietly patched inside an identity pull request or worked around by re-running until
   the clock is favourable.
8. **Vendored third-party content holds most of the remaining occurrences.** 13,202 A rows, of which
   `mori-compositor` (3,995) and `mori-webkit` (674) are the largest; 12 files over 2 MB — all vendored
   blobs (`pdf.worker.mjs`, ANGLE/Skia/VK-CTS data, `UnicodeData.txt`) — were excluded by the scanner's
   size rule rather than inspected, and are listed by name in `final8-post.json`.
9. **Nine file *names* still carry the upstream word**, which no text search reports:
   `src/apps/scalable/cutefish-{clock,music,overview,preview,voice-memos,application-plate}.svg` and
   `links/apps/scalable/cutefish-{calculator,screenshot,videoplayer}.svg` in `mori-icon-theme`. They are
   D rows, because `Icon=` keys in the desktop entries resolve through them, and renaming them is a
   package migration step, not an edit.
10. **`cutefish-release` owns a `dpkg-divert`.** Its `preinst` runs
    `dpkg-divert --package cutefish-release`, so a naive rename leaves an orphaned divert that survives
    the package that asked for it. Found while auditing packages; written up in
    [PACKAGE_IDENTITY_MIGRATION.md §7](PACKAGE_IDENTITY_MIGRATION.md).

11. **The scanner had a bug that hid 24 repositories' CI directories.** Its path filter skipped anything containing
    `/.git`, and `.github` contains `/.git` — so every repository's CI configuration, its issue and
    pull-request templates and the organisation profile were outside the inventory while the totals
    claimed all 29 repositories. Found by re-deriving the per-repository totals from the row file instead
    of trusting the summary, fixed to exclude only a directory named exactly `.git`, and both passes were
    then re-run from scratch. Those directories hold 69 rows between them — 39 across 22 repositories' `.github`
    directories and 30 in the `.github` repository itself (A 1, B 21, D 8, **C 0**) — the same 69 in both
    trees, so no removal or addition in this report was produced by the blind spot. The
    three classifier rules added in the same round — comments that state provenance are B, an enumerated
    component or binary name is D, a "built on Cutefish" sentence is B — were checked row by row on both
    trees, and they move rows identically on each side, which is why the removed and appeared counts are
    the same before and after the change. A pass that cannot see the CI of the repositories it is auditing
    is not an audit; recorded here rather than quietly corrected. What the re-run did change is the
    candidate side of `mori-os`: the first passes could not check its `cand` out (a local edit was in the
    way) and silently measured the same tree twice, which is why its 80 action-log rows appear as
    additions here and as nothing at all there.


## 13. What is still open, and who has to decide it

Owner-only items, none of which this pass could act on:

- **Mori Bloom artwork is not in any repository.** The organisation avatar and the icon-theme boot
  artwork need the approved files committed; `mori-os/README.md` says so. No branding change in this
  pass swapped artwork, only text.
- **Discussions are disabled organisation-wide**, so the "Feedback" section of `mori-os/README.md`
  still points at issues only.
- **The APT signing key and the distribution secrets do not exist.** `mori-packaging` publishes
  nothing: the `Publish` job of run 51842616029 was skipped with 0 steps and `PUBLISHED`/`BUCKET` are
  empty.
- **No branch protection** on any repository; 0 environments, 0 secrets, 0 webhooks, 0 GitHub Pages.
- **Licence gaps**: `mori-packaging` and `mori-webkit` report no single licence through the API, and
  `mori-wallpapers` image credits are unresolved. Tracked in `docs/LICENCES.md` and
  `UPSTREAM_ATTRIBUTION.md`, deliberately kept separate from the identity work.
- **The website does not exist.** `mori-toolkit`'s About-dialog default link therefore points at the
  organisation page `https://github.com/Morii-OS`, which does exist, rather than at a domain this
  pass would have invented.
- **Version and changelog policy** is undecided, which is the first blocker in the package migration
  plan (§9 of that file).
- **One product defect was found, not fixed, by this pass**: `mori-clock`'s Polish Add-City caption
  overflows its 120 px slot whenever the job runs while a UTC−10 city is a day behind the container's
  pinned `Asia/Kolkata`, which makes that repository's check red for roughly a third of the day
  (§12 item 7). It belongs in its own change with the layout tests, not in an identity pull request.
- **6,668,607,566 bytes of upstream-fed ISO artifacts** are retained by GitHub for seven days; they
  are not Mori releases and nothing in this pass labels them as one.
- **Three access tokens were pasted into the agent conversation** and must be revoked. They were used
  only for pushes and API reads to `Morii-OS/*`, never written to a file, a commit, a workflow, a log
  line or a command argument that survives this session.

## 14. Reproducing the numbers

```shell
# the classifier, and the two scans that produce the before/after tables
python3 identity-inventory.py     # /root/work/id      -> PR bases, an independent 19,825-row scan
bash     scan-pass.sh final8      # /root/work/merged  -> HEAD, then cand, one rule set, 29 repositories
                                  # hold/final8-post.tsv (18,671), hold/final8-cand.tsv (19,864)

# every number in this report comes out of those two files
python3 make-report-tables.py     # tables/{BEFORE,AFTER,CRULES,IMPLEMENTED,RETAINED}.md
python3 fill-report.py            # assembles this file from tables/*.md and the prose skeleton

# catalogue validity: 408 files, expected 0 failures
for po in $(git ls-files 'po/*.po' 'po/*.pot'); do msgfmt -c --check "$po" -o /dev/null; done

# the repository's own documentation gate
mori-os/scripts/check-docs.sh
```

Nothing in this report asserts a build, an install or a release that was not observed in a job log.
Where a job was skipped, restored from a cache, or run without signature verification, this file says
so next to the number.
