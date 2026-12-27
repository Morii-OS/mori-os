# Mori OS — Gate E Security Remediation

Written 2026-12-27 by the Cloud agent working the Gate E remediation brief. Gate E
reported three findings — **S-1** (a disk could be erased without authorisation),
**S-2** (vendored third-party sources fetched with nothing verifying them), **S-3** (a
discarded D-Bus read in `installerservice.cpp`) — and one observation, **O-8** (a
credential exposed in local git configuration).

This document records what was actually wrong, what was changed, what was tested, what
the tests proved, and what is still open. It does **not** claim Gate E passed; §10 says
what is standing in the way of that, and one of those items is an action only the owner
can take.

Nothing here quotes a credential. Where a credential had to be identified, it is
identified by the file that held it, by its length, and by the first 12 hex digits of its
SHA-256 — never by its value. The same rule governs the tests added for O-8: the fixtures
hold fakes that are assembled at run time from pieces, so the tracked files never contain
something shaped like a live token.

## 1. Root causes

### S-1 — `org.cutefish.Installer` erased a disk for any process in the active session

`mori-installer`'s `Install` method partitioned and formatted disks when asked. Two things
made that reachable:

* the polkit action `org.cutefish.installer.install` **authorised an active session
  outright** (`allow_active=yes`), so the authorisation step was a formality for exactly
  the attacker in the threat model — an unprivileged program running in the session the
  owner is sitting at;
* the call that mattered carried nothing but options. The service never asked whether a
  person had been told what would be lost, so any process on the session bus — one the
  person at the keyboard has never heard of — could write partition tables.

The defect was not a missing dialog. It was that the service treated "a request arrived on
the session bus" as "an owner authorised this", and that nothing bound the erasure to a
decision a person had made.

### S-2 — the build executed and compiled bytes that nothing had verified

Enumerated across the organisation, six places fetched third-party material:

| Fetch | Repository | What it pulled | Before |
|---|---|---|---|
| `scripts/fetch-skia.sh` | mori-toolkit | the Skia checkout | pinned object id, tree verified before use |
| `scripts/fetch-skia.sh` → `bin/fetch-gn` | mori-toolkit | a **prebuilt GN binary the build then executes** | **nothing checked** |
| `scripts/fetch-pdfium.sh` | mori-framework | the PDFium tree, two dependency folders, two Chromium headers | one host, no checksums, a download helper that could append to a partial file |
| `debian/build.sh` `fetch_upstream` | mori-packaging | `.orig` tarballs + `.minisig` sidecars | hash checked **after** the file was written to its final name |
| `debian/cutefish-ghostty-vt/fetch-zig.sh` | mori-packaging | the Zig toolchain a build runs | same, plus a pin read that could fail silently |
| `debian/fetch-published.sh` | mori-packaging | published sources and `.deb`s for the archive | same, into the pool layout a publish reads from |

The Skia checkout itself was already pinned by the previous phase; the gap Gate E saw was
that the *last step* of `fetch-skia.sh` was `[[ -x bin/gn ]] || python3 bin/fetch-gn`, and
that helper downloads a binary from a CIPD URL whose path names a revision but whose bytes
are whatever the path serves today. A source build then executes `bin/gn`. One host, no
checksum, no pin, and the result is a compiler-adjacent binary chosen by whoever controls
that path.

For `mori-packaging` the root cause was ordering rather than absence: a SHA-256 was taken,
but the file already had its final name when it was taken, so the window between
`curl` and `sha256sum` — and every failure inside it — left unverified bytes exactly where
`unpack_upstream`, `dpkg-buildpackage` or `publish.sh --add` would next look.

### S-3 — `installerservice.cpp:137` discarded the result of `call.read(map)`

`call.read(map)` returns whether the variant was successfully read out of the message.
The value was thrown away, so a message whose body could not be decoded continued as if it
had decoded. The consequence was not a bypass — Mori's D-Bus layer matches signatures
exactly and `sd_bus` validates the body, so a malformed body could never smuggle options
into `Install` — it was that the service **answered an undecodable call with a complaint
about the caller's options** (`"Incomplete options"`, `"Not a disk …"`), which tells anyone
reading a log that the request was understood when it was not, and hides a protocol bug
behind a user-facing error. The same unchecked-read pattern existed in the sibling methods.

### O-8 — a write-capable credential sat in the git configuration of every clone

Not a code defect. `remote.origin.url` in **30 distinct `.git/config` files** under
`/root/p4` held a credential in the URL's userinfo, because embedding it is the shortest
way to make a push work and `git clone` carries the URL forward into every clone and
worktree made afterwards. 29 of the 30 held the classic PAT (`MoriCL`, push-capable); 1
held the fine-grained read-only token (`MoriFG`). §7 records the cleanup and what is still
true about it.

## 2. What was changed

Nothing was merged, nothing was pushed, no history was rewritten, no package or ISO was
published. Each branch is local, based on `origin/main` measured at the time the branch
was made.

| Repository | Branch | Base (`origin/main`) | Commits |
|---|---|---|---|
| mori-installer | `mori/gate-e-security` | `3acccf306` | `a46e53c`, `a0eb1fb`, `aaffbef` |
| mori-toolkit | `mori/gate-e-security` | `a419a3054` | `e07cdad`, `2872cca` |
| mori-framework | `mori/gate-e-security` | `180721a56` | `ba74a3a`, `52b5cf2` |
| mori-packaging | `mori/gate-e-security` | `16ea48953` | `9018621` |
| mori-os | `mori/gate-e-security` | `e028428` | `be80e96`, `7e483cd`, and the commit holding this file (`git log -1 --format=%h -- GATE-E-SECURITY-REMEDIATION.md`) |

`mori-installer a46e53c` — `daemon/org.cutefish.installer.policy` now defaults the install
action to `auth_admin_keep` with `allow_any` and `allow_inactive` denying; a new
`daemon/60-mori-installer.rules` adds the one narrow exception (an active **local** session
may erase without a password when the installer's own service says this is a live medium,
where there is no administrator password to type) and the detail is set by the process
asking polkit, not by the caller. `daemon/authorization.{h,cpp}` adds
`installer::Destruction` (does this plan destroy data?) and `installer::ConfirmationGate`;
`ConfirmErase` reads the disk and answers with the service's own sentence for what is
lost, and a caller that agrees to that sentence gets a single-use confirmation —
one installation, one connection, `kWindowSeconds = 300`, bound to the plan and to the
disk, at most `kMaximumOutstanding = 8` live at once. `Install` spends the confirmation
before polkit is asked, so an unconfirmed call cannot even raise a dialog, then re-reads
the disk. `CancelConfirmation` gives a confirmation back. `a0eb1fb` makes the UI show those
words and require a ticked box before the red button works — the button is both disabled
and checked server-side — and, for S-3, reads every D-Bus call with its return value
checked, declares the signatures each method reads, and refuses an undecodable body as the
form problem it is instead of answering it as a complaint about the caller. `aaffbef`
(`aaffbefcb36b9a2ea61655ba67934392d92abc52`) changes one test fixture string so this
repository scans clean under the §6 scanner without the scanner being taught to ignore a
case it trips over; the suite was re-run whole after it (§3).

`mori-toolkit 2872cca` — new `scripts/gn-checksums.txt` and `scripts/fetch-gn.sh`;
`scripts/fetch-skia.sh` ends by calling them instead of `bin/fetch-gn`. The pin file records
the revision upstream's own helper names (`b2afae122eeb…`) and, per platform, the SHA-256
and byte size of both the archive and the `gn` member inside it. `fetch-gn.sh` extracts
only that one member, installs it `0755`, writes `third_party/gn.provenance`, and removes
any unverified binary on the way out. It stops rather than installs when the revision
named by `bin/fetch-gn` is not the pinned one, when a pin is missing or malformed, when the
archive's bytes or size differ, when the CIPD redirect names a different object, when the
archive holds no member of the pinned name, or when the member's hash differs.

`mori-framework ba74a3a` + `52b5cf2` — `scripts/fetch-pdfium.sh` pins one PDFium
revision (`99da130a26ad…`) plus the trees it must present on each host, the two dependency
folders and the two Chromium headers it fetches from a second host, and a record file
`scripts/pdfium-checksums.txt` of 13 SHA-256s with sizes. Nothing is trusted before it is
hashed: files land in a stage directory, `sha256sum --check --strict` runs over the record,
and only a matching set is moved into `pdfium-deps`, with the revision stamp
(`pdfium-deps.revision`) written last, so a half-built tree never carries a stamp.
`pdfium-deps.provenance` says which host and which object id each part came from. A
`.gitignore` entry keeps the fetched trees out of commits. `52b5cf2` adds the
transfer-fragment cleanup case to the suite (§3). Full hash:
`52b5cf2b018fb9fd1cf4cbbd2c9183605c4c6816`.

`mori-packaging 9018621` — `debian/build.sh`, `debian/cutefish-ghostty-vt/fetch-zig.sh` and
`debian/fetch-published.sh` now download under a name nothing reads (`.pending`, or the
archive with its sidecar removed on the way out), verify, and only then move the file into
place. Missing preconditions are refused before a request is made: an unreadable pin file,
a pin with no key, a pin with no hash, a host that does not serve the file, a host that
does not serve the signature, a signature from another key. `read` was replaced by command
substitution in `fetch-zig.sh`, because `read -r url sha256 < <(awk …)` returns 1 when the
awk prints nothing and `set -e` then ended the script **silently** — the machine with no
pinned Zig looked like a successful no-op. `debian/vendored-sources.md` is the provenance
record (§5).

`mori-os be80e96` — `scripts/check-credentials.sh`, the scanner O-8 needed (§6).
`be80e96dec1430750746bec463e1ba290397e150`, mode `0755`.

`mori-os 7e483cd` — `7e483cd26c58e77c3491742d04dd00cfe2441f06`, the mask fix §6 describes,
which the walk over the real trees produced. **It is not a focused commit, and that was my
mistake rather than a decision:** this document and its README row were sitting in the index
when I staged the script, and `git commit` commits the index rather than the file named on
the command line, so `7e483cd` carries the scanner fix, this file and the README row together.
The branch is unpushed, so the owner can have the diff split into two commits before it is
published if that is wanted; nothing here was rewritten to make that untrue, and the record
says so rather than leaving it to be found in `git show`. The commit holding this file is the
last one on the branch, and a commit cannot name its own hash — §2's table says how to read it.

## 3. Tests added, and what they cost to run

No test was disabled, skipped, weakened or deleted anywhere in this work, and no assertion
counts were reduced to make a suite pass.

| Suite | Cases | Result | Log |
|---|---|---|---|
| `mori-installer` ctest, before | 43 | 43 passed, 0 failed, 0 skipped | `/build/installer/installer-ctest-baseline2.log` |
| `mori-installer` ctest, after | 77 | **77 passed, 0 failed, 0 skipped**; all 43 baseline names still present and passing | `/data/mori-p4/logs/ctest-after-gate-e.log` |
| `mori-installer` ctest, after the fixture change (`aaffbef`) | 77 | **77 passed, 0 failed, 0 skipped**, run as `dbus-run-session -- ctest` | `/data/mori-p4/logs/ctest-after-fixture.log` |
| `mori-toolkit` `tests/fetch-verification.sh` | 51 assertions | 0 failures, offline; `ctest -R fetch-verification` → `Test #8 Passed` | chroot `/build/toolkit` |
| `mori-framework` `tests/fetch-verification.sh` | 76 assertions | 76 accepted, 0 refused wrongly; chroot `ctest -R fetch-verification` → `Test #19 Passed 49.48 s`, 100 % of 1 | `/data/mori-p4/logs/framework-suite-76.log` |
| `mori-packaging` `tests/vendored-sources.sh` | 57 assertions | 57 accepted, 0 refused wrongly, exit 0, offline | `/data/mori-p4/logs/packaging-suite-57.log` |
| `mori-os` `scripts/check-credentials.sh --self-test` | 14 planted, 14 clean | **14 of 14 found, 14 reported as a masked line, 0 false hits, 0 leaked, scan exit 1, self-test exit 0** | `/data/mori-p4/logs/scanner-selftest-after-maskfix.log` |

**`mori-installer`'s gate cases need a session bus, and ctest does not say so.** Run as
plain `ctest`, 25 of the 77 cases report `Skipped` — every `InstallGate*`, `InstallGateOn*`
and `ReadShape*` case — and ctest still prints `100% tests passed, 0 tests failed out of
77`, because a skip is not a failure (`/data/mori-p4/logs/ctest-no-session-bus-skips.log`,
measured in this session). That is exactly the shape of a check that stops applying while
reading as a pass, so: every number quoted above for this suite is a
`dbus-run-session -- ctest` run, which is how the suite was originally measured, and it is
the run that has to be reproduced by anyone reviewing the branch. The `0 skipped` in those
rows is the claim that the gate was actually exercised; the tests skip rather than fail
because a machine with no session bus cannot run them at all, and that trade is recorded
here rather than left to be discovered.

**Every new check was shown to fail on a negative control.** For each suite the code under
test was mutated one check at a time and the suite re-run; a mutation the suite does not
report is either a check that was never needed or a case that never runs, and both are
recorded rather than hidden.

| Negative control | Result |
|---|---|
| `mori-installer`: the gate check bypassed in `daemon/installerservice.cpp` | **10 of the 20 `InstallGate*` cases fail** (`/data/mori-p4/logs/negative-control-gate-bypass.log`); restored file, 77/77 again |
| `mori-toolkit`: 15 checks taken out of `fetch-gn.sh` | **15 of 15 noticed** (`/data/mori-p4/logs/toolkit-mutation-15.log`) |
| `mori-framework`: 17 checks taken out of `fetch-pdfium.sh` | **17 of 17 noticed** (`/data/mori-p4/logs/framework-mutation-17.log`) |
| `mori-framework`: 3 cleanup and ordering checks taken out | **3 of 3 noticed** (`/data/mori-p4/logs/framework-mutation-cleanup-3.log`) |
| `mori-packaging`: 24 checks taken out of the three scripts | **24 of 24 noticed** (`/data/mori-p4/logs/packaging-mutation-24.log`) |
| `mori-packaging`: 5 ordering mutants (move before check, cleanup not run) | **5 of 5 noticed** (`/tmp/packmut3.py`, `/data/mori-p4/logs/packaging-mutation-ordering-5.log`) |
| `mori-os`: 33 checks taken out of `check-credentials.sh` | **30 noticed, 3 not** (`/data/mori-p4/logs/credmutation-after-maskfix.log`), the 3 below |
| `mori-os`: this document inside `scripts/check-docs.sh`'s scope | **23 documents checked, exit 0**; a planted dead link makes it exit **1** with `FAIL GATE-E-SECURITY-REMEDIATION.md: NO-SUCH-FILE-9K3.md does not exist`, and removing the link restores exit 0. It reads 23 rather than 22 only because `.gitignore`'s allow-list now names the file — before that `git ls-files` never saw it, and the document was outside its own repository's documentation check |

Three of the scanner's 33 mutants are *detectors* whose removal is invisible on its own —
nothing else is wrong, so a detector has nothing to report. Each is shown load-bearing by a
partner mutation instead: `the URL mask, the withheld-line guard and the masked-line
assertion together` exits 2 with `LEAKED` in the report (so the leak check is what noticed),
and `a credential written into the scanner's own source` exits 2 with `FALSE HIT` (so the
self-scan is what noticed). Conversely, `the false-hit loop removed along with the
placeholder test` exits 0, which is what proves the first of those was the loop noticing and
not something else.

The two mutants of the mask fix itself are in the same log and both were noticed: putting the
old marker-blind comparison back exits 2 with
`NOT MASKED ./subsumed/auth.cfg was reported without a masked line`
(`/data/mori-p4/logs/scanner-selftest-mutant-marker-blind.log`), and deleting the withheld-line
branch altogether exits 2 with `NOT GUARDED` and `LEAKED`, which is what shows the rewritten
unmaskable fixture holds that rule up rather than being a fixture nothing consults
(`/data/mori-p4/logs/scanner-selftest-mutant-guard-removed.log`).


## 4. Evidence that each original vulnerability is prevented

**S-1.** The behaviour that was possible before is now a named case that has to fail:
`tests/installgate_test.cpp` (1,126 added lines) and `tests/authorization_test.cpp` (233)
add 34 cases over a real session bus — 7 `Gate.*`, 2 `Destruction.*`, 2 `Policy.*`,
18 `InstallGate.*`, 1 `InstallGateOnLiveMedium.*`, 1 `InstallGateOnUnshapedAuthority.*`,
3 `ReadShape.*`, which with the 43 baseline names is the 77 in §3. They contain
`nothingIsErasedWithoutAConfirmation`, `aConfirmationIsNotGivenToACallerThatHasNotBeenTold`,
`aTokenCannotBeGuessedIntoExistence`, `aConfirmationIsWorthNothingToAnotherConnection`,
`aConfirmationIsWorthNothingForAnotherDisk`, `aDenialFromPolkitStopsTheInstallation`,
`aCancelledConfirmationIsWorthNothing`, `aTokenIsSpentByTheInstallationItWasGivenFor`,
`aDiskThatChangedBeforeItWasInstalledIsCaughtAtTheGate`, `anEncryptedEraseIsSaidInWordsBeforeItIsConfirmed`.
`Policy.*` asserts the action's defaults. `InstallGateOnLiveMedium.*` and
`InstallGateOnUnshapedAuthority.*` cover the live-medium exception and an authority that
answers in the wrong shape. With the gate check mutated away, 10 of the 20 `InstallGate*`
cases fail — so the tests hold the door and not the fixture. Whether **an unprivileged
active session can silently erase a disk**: on the live medium, no password is available by
definition, so the answer is the confirmation instead — the person is shown the service's
own words about that disk, has to tick agreement, and the erasure is refused without a
confirmation bound to that disk, that connection and that plan. Off a live medium, the
action requires `auth_admin_keep`, which the session cannot satisfy for itself. The
authorisation was not weakened for any test: no case in the suite grants itself an
authority, and the fake polkit authorities in the tests are the ones that answer *deny*.

**S-2.** Each fetch now fails closed, and the refusal is a named test rather than a claim:
a pin that does not match, bytes that do not match, a redirect naming another object, an
archive holding a different member, a missing pin, a malformed record, a tree an object id
was not measured for. `mori-toolkit` was proved against the **live** CIPD host —
`bash scripts/fetch-gn.sh /tmp/gnreal/skia` exit 0, the installed binary reports
`2175 (b2afae122eeb)`, and the `bin/gn` already in the tree hashes to the pinned
`8fa12442…`, so the pin describes what is here, not what we hope to get. `mori-framework`
was proved against **live** `chromium.googlesource.com`: the 13-entry record was built by
hashing files the *old* script had fetched (`sha256sum --check --strict` → 13 OK), the new
script fetched them again into `/tmp/pdreal` and reported them complete, a second run made
no request at all, and flipping one byte of `build/build_config.h` produced `not what the
record measured` and a refusal, repaired by a re-fetch. `mori-packaging` was proved against
**live** `ziglang.org` and `release.files.ghostty.org` (§5).

**S-3.** The exact line Gate E named is gone: every read in `daemon/installerservice.cpp`
is checked, and `ReadShape.*` plus the `aDenialFromPolkit…`/`anAuthorityThatAnswersInTheWrongShape`
cases compare checked against unchecked reads on the same call, so a body that cannot be
decoded is refused, named in the log, and never answered as a complaint about options.

## 5. What S-2 actually establishes, and what it borrows

The brief said not to invent hashes, signatures or upstream trust claims. So, precisely:

* **GN (mori-toolkit).** CIPD publishes no SHA-256 to check against. The hashes in
  `scripts/gn-checksums.txt` were **measured by this project** from the CIPD host on
  2026-12-26. What is borrowed from upstream is the *content address*: a CIPD instance
  resolves to a redirect naming the object `store/SHA256/<hash>`, so the pinned hash is the
  name the download itself carries, and `fetch-gn.sh` refuses a redirect whose name
  disagrees with the pin. That is stable across fetches (measured twice) but it is not an
  upstream signature, and it is not described as one. `windows-arm64` is deliberately
  unpinned in the file because that URL answers 404 today; the script refuses rather than
  fetching something unpinned.
* **PDFium (mori-framework).** Gitiles `+archive/<rev>/<path>.tar.gz` is not
  byte-deterministic, so the tarballs are not pinned; the **extracted file contents** are,
  by SHA-256 and size. The `?format=TEXT` hashes are of decoded content and were
  cross-checked against git blob ids. GNU tar's own refusal of `..` members is not relied
  on — the script's own member scan is the layer that is tested.
* **Zig and libghostty-vt (mori-packaging).** Measured 2026-12-27: `https://ziglang.org/download/`
  answers 200, names 0.17.1, prints the pinned minisign key, and contains **no 64-character
  hex string at all** — so the SHA-256s in `debian/cutefish-ghostty-vt/zig` are our own
  measurements, not upstream checksums, and `debian/vendored-sources.md` says so. The four
  `.minisig` URLs answer 200. The key ids inside the signatures, read from the decoded
  bytes at offset 2..10, match the pinned keys: `863aad8d55e700d9` for Zig, `25023242db7d78f5`
  for libghostty-vt, on both platforms and both ghostty sidecars. This is the one class of
  vendored download here that is **signed by upstream and verifiably so**.
* **Published suite (mori-packaging).** `debian/fetch-published.sh` checks each file against
  the SHA-256 in the suite's own indexes. Those indexes are **unsigned**. Trust therefore
  rests on TLS to `download.cutefish.org` — a third-party host — plus a self-consistent
  hash. That is documented in `debian/vendored-sources.md` as an unresolved risk and it is
  in §8 as an owner decision. It is not something this change can close.

Immutable revisions are pinned everywhere a revision is chosen: Skia and GN by object id,
PDFium, dragonbox and fast_float by object id plus the tree each host must present, the
upstream tarballs by release name and hash, the published files by index hash. Upstream
attribution, licensing and provenance are untouched: `third_party/skia`, `pdfium`,
`LICENSE`, `debian/copyright` and the attribution tables in mori-os were not edited, and no
validated `cutefish-*` / `org.cutefish.*` identifier was renamed.

## 6. O-8 — the scanner

`scripts/check-credentials.sh` reports credentials without repeating them. A finding is
`path:line: class: sha256:<12 hex>: <masked line>`; if the credential could not be removed
from the line, the line is not shown at all. `--fix` rewrites only `remote.*.url` and
`submodule.*.url` values in a git config — it never deletes a credential file, because a
tool that removes someone's login is worse than the finding it fixed — and it prints a
reminder that taking a credential out of a file does not un-issue it.

Its `--self-test` plants 14 fakes (a credential in a URL with and without a login name, an
unquoted config secret, a quoted all-letter secret, GitHub classic and fine-grained shapes,
AWS, Google, Slack, Hugging Face, a JWT, a private key block, a `.netrc` line, and a
credential spelled the same as the mask's own marker) and 14 files that must **not** be
reported, taken from what the first real run produced: an
interpolated clone URL in a document, a `${VAR}` assignment, `REDACTED`/`…`/`changeme`
values, a checksum record, and the shapes Skia's `DEPS` and a C++ session object are
written in (`"https://host/x.git@<revision>"`, `token = activationToken;`, a name followed
by an argument list). Every fake must be found, none of the clean files may appear, no
credential may appear in the report, and the scan must exit 1.

Running it over the real trees found a defect in the scanner itself, which is now fixed by
`7e483cd`. The rule "if the credential could not be removed from the line, do not show the
line" was implemented as `[[ "$masked" == *"$secret"* ]]`, and the marker the mask writes is
the word `<secret>` — so a credential whose own text is `secret` is a substring of the thing
that replaces it, and the scanner reported `the replacement did not take` for lines it had in
fact cleaned. One line in `mori-video-player`'s URL test was withheld that way (§7). The
comparison now strips the marker first, so the guard asks whether the credential survived
rather than whether the word `secret` appears. Nothing about that loosens the refusal: where a
value genuinely does survive, the line is still withheld, and the fixture for that case was
rewritten to be a real mask failure — the same value twice on one line, once in URL userinfo
where the rule reaches and once in an argument where it does not — rather than the marker
collision that was being mistaken for one. Two negative controls are in §3.

The first run over the real trees produced 65 findings, of which 64 were not credentials:
50 lines of `third_party/skia/DEPS`, 4 of `MODULE.bazel.lock` (both `@<revision>` after a
path), and 10 assignments in `.cpp`/`.h` files. The precision rules now encoded in the
scanner and tested by those fixtures are what make the difference between a scanner that
gets used and one that gets switched off. The **residual gap is stated rather than hidden**:
an unquoted, all-letter, non-vendor-shaped secret in a config is not reported by the
assignment class, and a credential in a shell variable name or a binary blob is out of scope
for a text scanner.

## 7. O-8 — investigation and cleanup status

Measured, without using any credential and without printing one:

* **30 distinct `.git/config` files** under `/root/p4` held a credential-bearing
  `remote.origin.url`. 29 held the classic PAT (`MoriCL`, 40 characters, SHA-256 prefix
  `ca73bd764c9b`, **push-capable**); 1 held the fine-grained read-only token (`MoriFG`, 93
  characters, prefix `6b38695b58fb`, the same value as `GH_TOKEN`). All resolve to
  `mockifylab`.
* Scanned and found free of **both tokens**: every tracked file in every clone, every
  workflow in the organisation, the build and test logs of this phase, the VM session
  transcripts, the commit messages and diffs, and the remediation reports. That is a
  different claim from "nothing was reported", and §7.1 gives the numbers: the walk over
  tracked files reports 55 credential-shaped lines, none of which is either token. Exposure
  of the tokens themselves was limited to the local git configuration of the working clones.
* **All 30 configs were rewritten** to the clean form
  `https://github.com/Morii-OS/<repo>.git`. Re-measured after the change with
  `scripts/check-credentials.sh` plus a direct read of every config: **0 of the 33 configs
  now under `/root/p4` hold a credential-bearing URL.** No credential was printed, copied or
  committed at any point in this work; the token was only ever passed through
  `sed -E 's#https://[^@]*@#https://TOKEN@#g'`.
* **The five branches that would be pushed scan clean**: `scripts/check-credentials.sh
  mori-installer framework-gateE toolkit-gateE packaging-gateE morios-gateE` over
  `/root/p4/edit` reports `no credential found` and exits **0**. It did not until `aaffbef`
  (§2), which retired the one true-shaped-but-fake value in them; putting that literal back in
  a copy of the file and rescanning gives exit 1 with the same `sha256:622493693890`, so the
  clean result is the fixture and not a blind scanner.
* **Rotation has not been confirmed, and this agent cannot confirm it.** No authenticated
  Git operation was run against these tokens after the finding, deliberately: an operation
  that succeeds would not prove the credential is safe, and any test would have been made
  with a credential that is still live. **The owner must revoke or rotate both tokens before
  anything else is pushed with them.** Until that is confirmed, the credential must be
  assumed valid, and the five branches above stay local: **nothing has been pushed and no
  pull request has been opened for Gate E.** `mori-os` pull request #19 was verified without
  a credential — HTTP 200, `state: open`, `merged: false`, base `e0284282a`, head `e48eee23a`
  — and it was not merged, commented on, closed or otherwise touched.
  *Update later the same day: the revocation half of this condition is now verified, and the
  branches are still unpushed for a different reason — §7.4.*

### 7.1 Every tracked file of every repository under `/root/p4`

`/data/mori-p4/logs/o8-tracked-scan.txt`, measured 2026-12-27: for each git repository found
under `/root/p4/{repos,edit,ws,ws2}`, `git ls-files` was piped through
`scripts/check-credentials.sh` in batches of 400 paths, so this is tracked content only, and
`.git` was not walked at all (the config check above is what covers `.git`).

| | |
|---|---|
| repositories scanned | **31** |
| tracked files scanned | **41,858** |
| repositories reporting anything | **6** |
| reported lines | **55** |
| reported lines that are either exposed token | **0** |

The last row is not a judgement call. The scanner reports the first 12 hex digits of
`sha256` of the credential it found, so the two tokens' prefixes — `ca73bd764c9b` and
`6b38695b58fb` — were compared against the 18 distinct prefixes in those 55 lines:
**no overlap.** `GH_TOKEN` in `/root/.mori-env` is a shell reference to `MoriFG` rather than a
third value, so those two prefixes are the whole set. This was done without printing either
token, and without any authenticated Git operation.

| Repository | Tracked files | Lines | What they are |
|---|---|---|---|
| `mori-webkit` | 34,722 | 43 | upstream WebKit's own import |
| `mori-core` | 309 | 6 | proxy unit tests |
| `mori-files` | 223 | 2 | remote-URL unit tests |
| `mori-terminal` | 96 | 2 | proxy unit tests |
| `mori-settings` | 347 | 1 | a VPN unit test |
| `mori-video-player` | 108 | 1 | a URL-redaction unit test |

### 7.2 Triage of those 55 lines

* **`mori-video-player/tests/backend_test.cpp:386`**, `b50b723` (2026-10-16, reionwong): a
  `user:secret@example.com` literal inside the test that asserts `urls::displayString` hides
  it. The value is the word `secret`; nothing in the tree uses it. This is also the line the
  §6 mask defect withheld, and the reason that defect was chased down.
* **`mori-settings/tests/logic/network_vpn_test.cpp:84`**, `cef2424` (2026-11-19, reionwong):
  `secrets.privateKey` assigned a 44-character base64 constant that decodes to exactly 32
  bytes, i.e. a syntactically valid Curve25519 private key. It is a unit-test fixture for VPN
  secret parsing, but **this agent cannot prove nobody ever generated that string for real**,
  and that is the whole reason O-8 exists, so it is listed here as a decision rather than as a
  dismissed false positive: replace it with a published, documented test vector.
* **`mori-files/tests/remoteurl_test.cpp:17,37`**, `bca1b73` (2026-10-16, reionwong), and
  **`mori-core/common/tests/common_test.cpp`** lines 134–163, `f33bc03` (2026-10-17, Reion
  Wong), and **`mori-terminal/tests/logic/proxy_test.cpp:25,26`**, `051d477` (2026-11-20,
  reionwong): short (`9`–`23` character) login-and-password pairs in `http://…@proxy…` URLs
  inside tests that assert the credential is either forwarded or hidden. Not tokens; not
  accounts.
* **`mori-webkit`**, 43 lines, arriving with the upstream import at `7084f50a` (2026-11-05):
  39 are WebKit's own parsing test data under `Tools/TestWebKitAPI/Tests/` (`URLParser.cpp`
  24, `URL.cpp` 11, `TestWebKitWebExtensionMatchPattern.cpp` 3, `PrivateClickMeasurement.cpp`
  1 — `user:pass@webkit.org` and `foo:bar@example.com` shapes, which is what a URL test suite
  is made of); 3 are statements the shape rule cannot tell from a config (2 ×
  `token.type = TokNumberInt32;` in `LiteralParser.cpp`, where the name says `token` and the
  value happens to hold digits, and `android:authorities="com.android.angle"` in an ANGLE
  manifest, where the name rule matches `auth`); and 1 is
  `Tools/TestWebKitAPI/Resources/glib/test-key.pem`, a genuine Ed25519 key block that is an
  upstream test resource. **None of them is ours to rotate, and none was introduced by this
  phase's work.** Touching vendored upstream content to satisfy a scanner would be the wrong
  fix; the right fix, if any, is an ignore list for `repos/mori-webkit`, which is an owner
  decision (§8).
  12 of the 43 are reported as `the replacement did not take`, and those are the guard working
  rather than the §6 defect: `URLParser.cpp:247` gives the same short value twice on one line,
  once as the URL's userinfo where the mask reaches and once in the expected-fields list where
  it does not, so masking leaves the credential in the line and the line cannot be shown. The
  value is `p`-`a`-`s`-`s`, and this document deliberately does not spell out the URL around
  it: the scanner reads the repository it lives in, and a record that its own tool reports is
  a record that gets the tool switched off.

A partial walk of *untracked* content was also run before it was stopped
(`/data/mori-p4/logs/o8-rescan-full.txt`, 15 lines, no exit record): the same fixtures plus
`tmp/ghostty-src/README.md:221`, which holds a client-side Sentry ingest DSN from ghostty's
own upstream README — public by design in that project, and outside every repository here.
Build trees under `/root/p4` were not walked to completion; the tracked-file pass above is the
authoritative one, because tracked content is what could ever be published.

One disclosure about method: during triage a `head -2 | cut -c1-40` of that upstream
`test-key.pem` was run, so the first 40 characters of its base64 body appeared in a command's
output in this session's transcript. It is an upstream WebKit test resource and not an account
credential, so nothing was invalidated, but it was a needless print and is recorded here
rather than left out. No value from `/root/.mori-env` was ever printed, copied or committed.

### 7.3 Mapping the two local credentials onto the owner's token list

The owner opened GitHub's token settings and listed the visible entries — classic: `moriweb`,
`T`, `Website`, `Mori os (never used)`, `Mori os (used within the last week)`; fine-grained:
`mori (used within the last week)`, `Mori os (used within the last week)` — and asked which entry
to revoke. The answer has two halves: the category can be proven from this machine, the **name
cannot**.

A PAT value carries a type marker and entropy, nothing else. GitHub does not embed the token's
`note` — the string the settings page shows — anywhere in the value, so the name is not derivable
from the credential. And this machine never recorded it:

- `grep -rliE 'moriweb'` over `/root`, `/data`, `/mnt` → **0 files**; the strings `hashed_token`
  and `/authorizations` appear nowhere under `/root` or `/data`.
- `/root/.bash_history` (28,810 B): **0** lines embedding either credential, 0 timestamped
  entries, no `gh auth` or token command at all. No `~/.git-credentials`, no `~/.netrc`.
  `/root/.config/gh/` is **empty** — no `hosts.yml`, because every call passed the token in the
  environment, so `gh` never stored a name for it.
- `/root/.cache/gh`: 7 files — 5 Actions run-log zips and 2 GraphQL introspection blobs
  (`PullRequest`/`WorkflowRun` field sets). None concerns authorizations.
- 470 reflog-style files across `/root/p4`, `/root/work2`, `/root/work3`, `/root/work4`: **not one
  contains either credential value**. That is itself a finding — the clones were made with clean
  URLs and the credential was written into `remote.origin.url` afterwards, so there is no
  `clone: ...` line from which first use could be dated. ext4 exposes no birth times for the 113
  `.git/config` files (0 of 113), and the O-8 rewrite above already reset their mtimes.

What remains are four discriminators that are local and sound — prefix, length, alphabet,
capability — and they narrow the list without naming anything:

| | observed | therefore |
| --- | --- | --- |
| write-capable credential | `ghp_`, 40 chars, 31 letters / 8 digits, no `_` | **classic**: one of `moriweb`, `T`, `Website`, `Mori os` |
| | it performed every push, pull request and merge of phases 1–4 | it is a *used* token, so classic `Mori os (never used)` is excluded |
| read credential | `github_pat_`, 93 chars, 77 letters / 13 digits, contains `_` | **fine-grained**: one of `mori`, `Mori os` |
| | write probe → HTTP 403 `Resource not accessible by personal access token` | read-only; both fine-grained entries claim recent use, and nothing local separates them |

So: **4 classic candidates for the writable credential, 2 fine-grained candidates for the read-only
one, and no evidence on this machine that resolves either set to one entry.** Both remaining
labels are uninformative: `mori` and `Mori os` are equally plausible names for the read-only
token, and `Mori os` appears in both categories. Guessing from naming style would be inference
about how the owner types, not about which credential was exposed, and a wrong guess costs the
owner either a broken deployment or a live credential. The honest answer to the question as asked
is that the name cannot be reliably identified locally.

The identification *is* reliable from the owner's side, and needs no exposed credential. GitHub's
`GET /authorizations` returns, per classic token, `hashed_token` (documented as the SHA-256 of the
token), `note`, `scopes`, `created_at` and `expires_at`, and it does not accept fine-grained
tokens. Any classic token the owner still trusts — one that was never pasted into a chat, e.g.
`moriweb`, `T` or `Website` if that is what they are — will therefore list the affected entry by
name. Compare `hashed_token` against the two fingerprints below, in both forms, because the
documentation does not state whether the hash covers the prefixed string:

- writable (classic): `sha256(full) = ca73bd764c9b`, `sha256(prefix-stripped) = 9ac2d2fec13b`
- read-only (fine-grained): `sha256(full) = 6b38695b58fb`, `sha256(prefix-stripped) = 99f4d03560b4`

Fingerprints only; no value, and nothing here requires a token to appear in a shell history or a
`ps` listing. The fine-grained token has no equivalent self-describing field reachable from here,
so identify it the other way: the entry whose repository permissions are **Contents: read-only**
and whose repository list covers the `mori-os` / `mori-installer` set is the read credential.

*Correction, measured later the same day:* that `hashed_token` route was tried with a classic token
that carries the `repo` scope and it is **not available on github.com** — `GET /authorizations`
answers **HTTP 404**, not a list. The `hashed_token` field is documented for the REST API, but the
documentation page reachable here was the Enterprise Server variant, and github.com has retired the
endpoint for this purpose. So the practical owner-side oracle is not a hash comparison: it is the
settings page itself — `Last used` dates, `scopes`, and for fine-grained tokens the permission and
repository tables. Everything above stands as an argument for *why* local evidence cannot name the
entry; it should not be read as a working recipe for one.

Two caveats on the owner's own evidence. First, `last used` cannot settle it: this agent made
authenticated *reads* with the fine-grained credential on 2026-12-27 while gathering the facts
above, which refreshed GitHub's last-used record for it, and both categories were in use on
2026-12-25 and 2026-12-26 during the phase 3.5 merges. No further authenticated call was made with
either credential after that, precisely so the owner's usage record stops being polluted. Second,
the phase records disagree about how many credentials were leaked: `DEVELOPMENT_SETUP.md:280` and
`PHASE2-ACTION-LOG.md:485-491` describe the phase 1/2 exposure as a single **classic** PAT (the
same token flagged twice, with the revoke path "`(the ghp_… token) → Delete`" written down), while
`MORI-IDENTITY-INDEPENDENCE-REPORT.md:788` and `docs/PHASE4-BLUEPRINT.md:324` say **three** access
tokens were pasted into chat, and `PHASE35-FINAL-EXECUTION-REPORT.md:398-412` records that both
credentials were still live when the owner believed them revoked. If three is right, an entry
outside the four candidates above was also exposed, so the older classic entries should be
reconciled rather than assumed clean.

Worth recording from the same page: phase 2's own recommendation was that the replacement be a
*fine-grained* token scoped to Morii-OS with Contents read/write. The write path is still a
classic `ghp_` token, so that recommendation was never implemented — which is also why
`DEVELOPMENT_SETUP.md:280` ("a fine-grained GitHub token with Contents write permission") does not
describe the credential that actually pushed. That documentation defect is on the list for the
commit that follows rotation.

### 7.4 Rotation verified; the replacement credential cannot write (measured 2026-12-27)

The owner then revoked every previous token and supplied one replacement, pasted into the
conversation. Two things were measured about that, in this order.

**Revocation was tested, not taken on report.** Phase 3.5 had already caught the owner believing
credentials were revoked when `PHASE35-FINAL-EXECUTION-REPORT.md:398-412` found both live, so the
claim was checked: `GET /user` with the classic credential (`sha256:ca73bd764c9b`) → **HTTP 401
`Bad credentials`**, and the same with the fine-grained one (`sha256:6b38695b58fb`) → **HTTP 401**.
O-8's "the exposed credential is still live" condition is therefore retired. Note that the
identification question in §7.3 became moot at the same moment: the owner deleted everything rather
than mapping names, which is the right call when the cost of a wrong name is a live credential.

**The replacement is stored once.** `/root/.mori-env`, mode 600, and a walk of **244,529** files
under `/root`, `/data` and `/mnt` finds the value in exactly **1** file — that one. No `.git/config`,
no reflog, no build log, no transcript copy. That is deliberate: the credential was passed to git as
an explicit URL argument and never through `git remote set-url`, which is the precise pattern that
created O-8. The five failed pushes below left nothing behind.

**It cannot write, and the reason is the token's own grant.** The replacement is fine-grained
(`github_pat_`, 93 characters, `sha256(full)=13c1bf41ea70`), authenticates as `mockifylab`
(id 223012302), and `GET /authorizations` answers 404 for it, consistent with that type. Then:

| probe | result | reading |
| --- | --- | --- |
| `git push` to each of the five repositories | HTTP 403, all five | denied |
| `GET …/info/refs?service=git-upload-pack`, Basic | **200** | credential accepted, reads work |
| `GET …/info/refs?service=git-receive-pack`, Basic | **403** `Permission to Morii-OS/…git denied to mockifylab.` | repository write denied to this token |
| same URL, no credential | **401** `No anonymous write access.` | GitHub's permission layer is answering, not a proxy |
| `PUT /repos/…/contents/<path>` (no body) | 403 `Resource not accessible by personal access token` | no Contents **write** |
| `POST /repos/…/pulls` (no body) | 403, same message | no Pull-requests **write** |
| `PATCH /repos/…/mori-os` (`name` set to its current value) | 403, same message | no Administration |

The middle rows matter: because `git-upload-pack` returns 200 with the same credential that
`git-receive-pack` rejects with 403 — and unauthenticated receive-pack gets a *different* code — the
403 is not a malformed credential, not an expired token and not sandbox egress. It is the token's
permission set. Contents read is granted (the `contents/README.md` probe returns 200), Contents
write is not.

**One trap worth recording, because it would have hidden this.** For this same read-only token,
`GET /repos/Morii-OS/mori-os` reported `.permissions = {admin: true, push: true, …}` and GraphQL
`repository.viewerPermission` reported **`ADMIN`**. Both fields describe the *account's* permission
on the repository, not the *token's* granted permission, so a credential that cannot push
self-reports as an administrator. Any capability decision here has to come from a write probe; a
report built on `permissions` or `viewerPermission` would have said "all access granted" and then
failed every push. The write oracles above were chosen so that the useful answer arrives on failure
— a 403 is the finding, an invalid body is a 400/422 — and so that nothing changes if one of them
succeeds.

**Consequence for Gate E:** still blocked, but on a narrower ask. What is needed is
**Contents: Read and write** on the five repositories, plus **Pull requests: Read and write** to
open the pull requests. Verified after the failed pushes, unauthenticated: `mori/gate-e-security` is
absent from all five remotes, main tips are unchanged (`e0284282a`, `3acccf306`, `180721a56`,
`a419a3054`, `16ea48953`), and `mori-os#19` remains `state=open`, `merged=false`, base `e0284282a`,
head `e48eee23a`.

A method note, since this document is the one that scolded the previous credential for arriving in
a chat window: the replacement also arrived in a chat window. Nothing about the new token is safer
because it is fine-grained — same channel, same transcript, same exposure surface. It should carry a
short expiry and be rotated once these five branches have landed, and the durable answer is a
repository secret or a short-lived token minted per task rather than a long-lived personal one.

### 7.5 What a second replacement changed, and what was delivered (measured 2026-12-27)

A second credential was supplied after the read-only one could not push: a **classic** PAT
(`ghp_`, 40 characters, `sha256(full)=87283fcdf85b`), authenticating as `mockifylab`. Its scope list
came back as `admin:enterprise, admin:org, admin:repo_hook, admin:ssh_signing_key, codespace,
copilot, delete_repo, gist, notifications, project, repo, user, workflow, write:discussion,
write:packages` — that is, **every** permission, including `delete_repo`. §7.3's whole argument was
that phase 2's recommendation (move the write path to a scoped fine-grained token) had never been
implemented; it is still not implemented, and the credential now in use is broader than the one it
replaced. Recorded as an open risk in §8, not as a delivery blocker.

Capability was re-measured before anything was pushed, using the same oracles as §7.4, and the
result is the opposite: `git-receive-pack` returns **200** on all five repositories, where the
previous token returned 403 with `Permission to Morii-OS/…git denied to mockifylab.`

Delivered, each branch named `mori/gate-e-security`:

| repository | commits | pull request | diff |
| --- | --- | --- | --- |
| `mori-installer` | 3 | [!9](https://github.com/Morii-OS/mori-installer/pull/9) | 18 files, +2331 / −75 |
| `mori-toolkit` | 2 | [!8](https://github.com/Morii-OS/mori-toolkit/pull/8) | 6 files, +795 / −10 |
| `mori-framework` | 2 | [!7](https://github.com/Morii-OS/mori-framework/pull/7) | 6 files, +1026 / −35 |
| `mori-packaging` | 1 | [!12](https://github.com/Morii-OS/mori-packaging/pull/12) | 5 files, +879 / −15 |
| `mori-os` | — | [!21](https://github.com/Morii-OS/mori-os/pull/21) | documentation only. No commit count is given for this row on purpose: the commit that records the count is itself one of them, and it moved twice before that was obvious. The other four rows are fixed. |

Each pull request is against `main` at the tip recorded in §7 — `3acccf306`, `a419a3054`,
`180721a56`, `16ea48953`, `e0284282a` — and every one was re-read after creation: `state=open`,
`merged=false`, head matching the local tip. **Nothing was merged, and `mori-os#19` was not touched**:
still `open`, `merged=false`, head `e48eee23a`, `updated_at` unchanged at `2026-12-27T01:31:24Z`.
No push or pull request was made to `cutefishos/*`, no repository was renamed, archived or deleted,
no history was rewritten, and no ISO or package was published.

Hygiene after the pushes, measured rather than asserted: the credential was passed to git as a URL
argument and never through `git remote set-url`, so no `.git/config` captured it; a pattern walk over
`/root/p4` and `/data` finds one credential-shaped value in the logs,
`sha256:f338a5a7691d`, which is the scanner's own planted self-test fixture at
`credmutation-after-maskfix.log:205`, matched by fingerprint against all four real credentials and
confirmed **absent from every pushed tree**. `scripts/check-credentials.sh` over the worktree still
exits 0.

**What the runners said, on the pushed branches.** The first round of results was:

| repository | check | first result |
| --- | --- | --- |
| `mori-installer` | `build / trixie` | **completed / success** |
| `mori-framework` | `build / trixie` | **completed / success** |
| `mori-os` | `links, anchors, whose document this is` | **completed / success** |
| `mori-toolkit` | `build / trixie` | **completed / failure** |
| `mori-packaging` | — | **no checks configured**, by design (§8) |

The toolkit failure was real, was mine, and was found by the project rather than by this phase.
774 of 775 tests passed; the one that failed was `isolation-check`, reporting
`runs outside the launcher: fetch-verification` — the test this branch adds was registered with
`add_test(NAME fetch-verification COMMAND …/fetch-verification.sh)`, and `add_test()` does not
prepend `CMAKE_TEST_LAUNCHER` to a script command the way it does to the gtest-discovered binaries.
The repository's own script test, `cmake/CutefishTranslations.cmake:91`, prefixes the launcher by
hand; mine did not. `tests/isolate.py` is the gate that keeps every test inside its own session bus,
runtime directory and home, and an unwrapped test walks past it. Fixed in `0aae88f`, and the re-run
is **completed / success** (`build / trixie`, run 52121533637). Final state of all five:

| repository | head | commits | build check | pull request |
| --- | --- | --- | --- | --- |
| `mori-installer` | `aaffbefcb36b` | 3 | success | !9 |
| `mori-toolkit` | `0aae88f0110f` | 3 | success after the fix | !8 |
| `mori-framework` | `52b5cf2b018f` | 2 | success | !7 |
| `mori-packaging` | `901862165734` | 1 | none configured | !12 |
| `mori-os` | docs only | — | documentation check success | !21 |

Two things about that failure matter more than the fix.

**It could not have been caught here.** In this sandbox `isolate.py` refuses to run at all —
`cannot make namespaces for the test ([Errno 1] Operation not permitted); unprivileged user
namespaces are needed` — and the chroot toolkit build registers **10** tests where CI registers
**775**, because the gtest binaries are not built here. So after correcting the registration, the
local run showed `isolation-check` passing while `fetch-verification` and `translations` both failed
to launch: a **hollow pass**, which is precisely the failure mode §3 warns about, arriving from the
opposite direction. With the registration wrong, `isolation-check` passes locally for the same
reason — nothing was left for it to audit. The only non-hollow evidence in this table is CI's.

**The phase's own claim was over-read.** §3 says the toolkit suite was measured as 51 assertions and
15 of 15 mutants; both are true, and both were obtained by running the test script directly and by
`ctest -R fetch-verification`, never the full suite, because the full suite cannot run here. A
project-level gate that was never executed reads, in this document, like a gate that was executed and
passed. §9 now records it as such.

### 7.6 The credential now in use is scoped, and one older one is unverified (measured 2026-12-27)

A third credential was supplied after §7.5 had already landed the five pull requests, so it changed
nothing about delivery — it changed the authentication story, which is the part O-8 is actually
about. Measured: fine-grained (`github_pat_`, 93 characters, `sha256(full)=06cb16810414`),
authenticates as `mockifylab`, no `X-OAuth-Scopes` header and `GET /authorizations` → 404, both
consistent with the type and with §7.3. Its capability, using the oracles from §7.4:

| probe | result | granted |
| --- | --- | --- |
| `git-receive-pack` on all five repositories | **200** ×5 | Contents write |
| `POST /repos/…/pulls` (empty body) | **422** `Invalid request … nil is not an object` | yes — authorization passed, the body was rejected |
| `PUT /repos/…/contents/…` (no body) | **400** `Body should be a JSON object` | yes, on the same ordering argument |
| `PATCH /repos/…/mori-os` (`name` unchanged) | **403** `Resource not accessible by personal access token` | no Administration |

Contents read/write and Pull-requests read/write, and nothing more. That is the narrowest credential
this phase has used, and it is the first time the write path has been what phase 2 asked for — a
fine-grained token scoped to these repositories instead of a classic `ghp_` with the world in it
(§7.3). It is still a token pasted into a chat window, so the exposure argument in §7.3 is untouched;
what improved is the blast radius, not the secrecy.

**The superseded classic PAT is not confirmed dead.** `sha256:87283fcdf85b` — the full-scope token
that actually pushed §7.5 — was overwritten in the local store the moment the new one arrived, so
this machine no longer holds a value to test with, and re-typing one to prove it is invalid would put
a live credential back into a transcript to check a negative. It has to be deleted in the settings
page. `PHASE35-FINAL-EXECUTION-REPORT.md:398-412` is the reason that is stated as an outstanding
action rather than an assumption: there, credentials the owner believed revoked were both live.

Nothing in §7.5 needed re-doing. The state was re-read before anything was written with the new
credential: five branches present at `aaffbefcb36b`, `0aae88f0110f`, `52b5cf2b018f`, `901862165734`,
`8068239a4350`; five pull requests `open` and unmerged; `mori-os#19` untouched. The only thing this
credential has carried is the commit that records it.

## 8. Remaining risks, and the decisions they belong to

1. **One superseded credential is still unverified, and all three arrived through a chat window**
   (§7.6). The credential in use now is the narrowest of the phase — fine-grained, Contents and
   Pull-requests read/write, no administration — so the write path finally matches what phase 2 asked
   for. What is still open: the full-scope classic PAT that actually pushed §7.5
   (`sha256:87283fcdf85b`, `repo`, `workflow`, `admin:org`, `delete_repo`) cannot be confirmed dead
   from here, because its value was deliberately deleted rather than kept to test with, and every one
   of the three credentials this phase ran on was pasted into a conversation. Outstanding owner
   actions: delete that classic token in the settings page, give the live one an expiry measured in
   days rather than none, and for the next phase hand the credential over as a repository secret or a
   per-task token instead of a message. The scanner in `scripts/check-credentials.sh` notices a
   credential that reaches a tree; it cannot notice one that reaches a transcript.
2. **`debian/fetch-published.sh` trusts unsigned indexes** from a third-party host. Options:
   publish the suite with `in-toto`/`debsig-verify` or at least a `Release.gpg` the script
   requires, or stop fetching from `download.cutefish.org` and rebuild everything from
   pinned sources. Documented in `debian/vendored-sources.md`; deliberately left open.
3. **The pinned hashes are this project's measurements, not upstream attestations** (§5).
   An attacker who can commit to the repository can change a pin; the review that protects
   against that is the pull request, so these files should be `CODEOWNERS`-protected once
   the organisation has branch protection.
4. **GitHub Actions are pinned to major tags, not commit SHAs** (`actions/checkout@v7`,
   `cache@v6`, `upload-artifact@v7`, `download-artifact@v8`, `attest-build-provenance@v4`).
   Moving to full SHAs is mechanical but touches every workflow; not done here, so that this
   change stays reviewable as a security fix rather than a sweep.
5. **The Skia checkout itself is still fetched from a host this organisation does not
   control**, and only its tree hash is verified against the pin, which is the normal
   Chromium roll model. `fetch-skia.sh` no longer *runs* upstream's `bin/fetch-gn`: it
   reads that file for the revision name, hands off to `scripts/fetch-gn.sh`, and stops when
   the name is not the pinned one. Closing what is left — fetching the roll from a host this
   organisation does not control — means mirroring it, which is an infrastructure decision,
   not a script change.
6. **mori-packaging's new suite is not wired into CI.** Adding a step to
   `.github/workflows/build.yml` was left out because this agent cannot run GitHub Actions
   from here and would be changing a shared pipeline untested. The command is
   `bash tests/vendored-sources.sh` and it needs `minisign`, `curl`, `xz`, `python3`.
7. **The installer's live-medium exception is a deliberate hole.** A person at a live medium
   can erase a disk with a tick and no password, because there is no password to ask for.
   The confirmation is what closes the "silently" part of it, not the "without a password"
   part. If the owner prefers a passphrase prompt on live media too, that is a product
   decision the code can implement.
9. **Whatever runs `mori-installer`'s tests has to start a session bus**, or the 25 gate
   cases skip and the run is green without testing the gate (§3). A CI step of
   `dbus-run-session -- ctest --output-on-failure` is the fix; it belongs to whoever owns
   that repository's workflow file, and it is why this row is a risk rather than a change.
10. **The VPN unit test holds a well-formed Curve25519 key** (§7.2). Replacing it with a
   published test vector is a one-line change in `mori-settings`, and this agent did not make
   it, because deleting someone's key without being able to say whether it was ever live is
   the kind of change the owner decides.
11. **The scanner has no ignore list**, so a vendored tree is reported every time: 43 of the
   55 lines in §7.1 are upstream WebKit content that no one in this organisation wrote.
   `--exclude PATH…` or a `.credentialignore` is the answer, and it is a design decision
   rather than a bug, because an ignore list is where a scanner goes to be quietly turned off.

## 9. Not verified, and why

* **The full `mori-toolkit` test suite, on this machine.** CI runs 775 tests; the chroot here
  registers 10, because the gtest binaries are not built in it, and `tests/isolate.py` — the launcher
  that gives each test its own mount, PID and user namespace — cannot start here at all
  (`Operation not permitted`, unprivileged user namespaces disabled). So the toolkit suite was
  verified as 51 assertions plus 15 of 15 mutants through `ctest -R fetch-verification` and direct
  runs of the script, and its project-level gate went unexercised until CI ran it. CI then failed the
  branch on `isolation-check` and this phase had no local signal to contradict it (§7.5). The fixed
  registration is green in CI and **still unverified locally** — it cannot be, in this environment.
* **What polkitd actually answers for the shipped policy and rule.** `pkcheck` against a
  real `polkitd` could not be completed in `/data/mori-p4/chroot/trixie`: `polkitd` drops to
  its user and then reports `Error getting system bus: The connection is closed` for a
  private bus created in the chroot, and the chroot has no `org.freedesktop.login1`, which
  is what decides `subject.local` and `subject.active` — the two conditions the shipped rule
  turns on. Measured before that: with `60-mori-installer.rules` installed polkitd logs
  `Finished loading, compiling and executing 8 rules`, with it removed 7, and no error names
  the file. **The rule parses; its answer is unverified.** This needs a real session, which
  is a QEMU/ISO run the owner has to authorise.
* **Well-formedness of `daemon/org.cutefish.installer.policy` as XML** — no Qt and no XML
  validator were available in the project's toolchain for that file, so it is verified by
  the code that reads it (the tests) rather than by a parser check.
* **A GUI pass in a real Mori session.** `mori-installer`'s AGENTS rule — a GUI change is
  not ready until it has run in a real Mori OS session — has not been satisfied. The
  `SummaryPage` change was rendered and captured (`5-summary-agreed`, unticked and ticked
  states) but not driven on hardware or in a booted image.
* **No ISO was built or booted for this work, and nothing was published.** No installation
  of a Gate E branch onto a real disk was attempted, so the end-to-end behaviour of the
  confirmation gate on actual partition tables is untested.
* **The live-host fetch proofs are point-in-time.** The GN, PDFium, Zig and ghostty
  measurements were taken 2026-12-26/27 against the real hosts; if upstream rotates a
  release binary the scripts will refuse it, which is the intended behaviour, and the
  renewal is a maintenance task, not a code change.
* **`sha256sum --check --strict`'s `--strict` flag** in `fetch-pdfium.sh` is
  defence-in-depth: no case in the suite can distinguish it from the flag being absent,
  because every malformed record is already refused by the reader. It is left in and named
  here rather than claimed as a tested check.
* **Untracked and ignored content was not walked to completion.** The authoritative pass
  (§7.1) is over `git ls-files`, which is what could ever be published. A broader pass over
  all of `/root/p4` — build trees, downloaded upstream sources — was stopped part way
  (`/data/mori-p4/logs/o8-rescan-full.txt`, 15 lines, no exit record), so it is quoted as
  partial and nothing in this document claims the whole workspace is clean. What is claimed
  is narrower and measured: 0 of the 33 `.git/config` files hold a credential (§7), and the
  five branches scan clean (§7).

## 10. Gate E status

**Gate E is not marked passed.** S-1, S-2 and S-3 are fixed with tests that fail on the old
behaviour, and those tests pass. The credential blocker is gone: both exposed tokens were re-tested
and answer **HTTP 401** (§7.4), a working credential replaced them, and all five branches are pushed
and open for review (§7.5) — `mori-installer!9`, `mori-toolkit!8`, `mori-framework!7`,
`mori-packaging!12`, `mori-os!21`, each `state=open`, `merged=false`. The runners are green on every
branch that has one, after CI caught one genuine regression this phase introduced and missed
locally — `mori-toolkit` registered its new test outside the isolation launcher, failed
`isolation-check`, and was fixed in `0aae88f` (§7.5, §9).

What still keeps the gate open, in the order it will be resolved:

* **No fix has landed.** Five pull requests are open and unreviewed; nothing was merged, and
  `mori-os#19` was deliberately left alone. Acceptance needs a reviewer, not another push.
* **The remaining review still has a high-severity finding, narrowed but not closed.** Two of the
  three credentials are verified dead; the third — the full-scope classic PAT that pushed these
  branches — is superseded but **not confirmed revoked**, and no live credential is kept on this
  machine to test it with (§7.6). The credential in use is scoped correctly, but all three reached
  this machine the same way: pasted into a chat. Deleting the classic token is an owner action.
* **Nothing enforces any of this yet.** Branch protection was measured absent — HTTP 404
  `Branch not protected` for all 29 repositories (`PHASE35-FINAL-EXECUTION-REPORT.md:398-412`) — so
  the pinned hashes in S-2 are protected only by review, and review is not yet required. The live
  token cannot change that either: `PATCH /repos/…` answers 403, so it carries no Administration
  permission, which is the correct scope for a build credential and means protection has to be
  switched on in the settings page.
* **Environments not tested** (§9): no booted GUI session, no installed target disk, polkitd's actual
  `pkcheck` answer unverified, no ISO built or flashed, and `mori-settings/tests/logic/network_vpn_test.cpp:84`
  still holds a well-formed Curve25519 test key awaiting an owner decision.

A check that silently stops applying reads like a passing check, and a phase that pushes because its
credential happens to work again reads like a closed finding. Neither is true here, and this document
should be read as saying so.
