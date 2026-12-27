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
| mori-os | `mori/gate-e-security` | `e028428` | `be80e96`, this commit |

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
`be80e96dec1430750746bec463e1ba290397e150`, mode `0755`. The next commit — this document and
its README row — is the last one on the branch; a commit cannot name its own hash.

## 3. Tests added, and what they cost to run

No test was disabled, skipped, weakened or deleted anywhere in this work, and no assertion
counts were reduced to make a suite pass.

| Suite | Cases | Result | Log |
|---|---|---|---|
| `mori-installer` ctest, before | 43 | 43 passed, 0 failed, 0 skipped | `/build/installer/installer-ctest-baseline2.log` |
| `mori-installer` ctest, after | 77 | **77 passed, 0 failed, 0 skipped**; all 43 baseline names still present and passing | `/data/mori-p4/logs/ctest-after-gate-e.log` |
| `mori-installer` ctest, after the fixture change (`aaffbef`) | 77 | **77 passed, 0 failed, 0 skipped**, run as `dbus-run-session -- ctest` | `/data/mori-p4/logs/ctest-after-fixture.log` |
| `mori-toolkit` `tests/fetch-verification.sh` | 51 assertions | 0 failures, offline; `ctest -R fetch-verification` → `Test #8 Passed` | chroot `/build/toolkit` |
| `mori-framework` `tests/fetch-verification.sh` | 76 assertions | 76 accepted, 0 refused wrongly; chroot `ctest -R fetch-verification` → `Test #19 Passed 49.48 s`, 100 % of 1 | `/tmp/p4-framework-suite-2.log` |
| `mori-packaging` `tests/vendored-sources.sh` | 57 assertions | 57 accepted, 0 refused wrongly, exit 0, offline | `/tmp/packaging-suite-final.log` |
| `mori-os` `scripts/check-credentials.sh --self-test` | 13 planted, 14 clean | 13 of 13 found, 0 false hits, 0 leaked, scan exit 1, self-test exit 0 | this session |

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
| `mori-toolkit`: 15 checks taken out of `fetch-gn.sh` | **15 of 15 noticed** (`/tmp/gnmutate3.log`) |
| `mori-framework`: 17 checks taken out of `fetch-pdfium.sh` | **17 of 17 noticed** (`/tmp/pdmutate.log`) |
| `mori-framework`: 3 cleanup and ordering checks taken out | **3 of 3 noticed** (`/tmp/pdmutate2.log`) |
| `mori-packaging`: 24 checks taken out of the three scripts | **24 of 24 noticed** (`/tmp/packmutate.log`) |
| `mori-packaging`: 5 ordering mutants (move before check, cleanup not run) | **5 of 5 noticed** (`/tmp/packmut3.py`, `/tmp/packmutate.out`) |
| `mori-os`: 32 checks taken out of `check-credentials.sh` | recorded in `/tmp/credmutate.log` |

Three of the scanner's 32 mutants are *detectors* whose removal is invisible on its own —
nothing else is wrong, so a detector has nothing to report. Each is shown load-bearing by a
partner mutation instead: `the URL mask, the withheld-line guard and the masked-line
assertion together` exits 2 with `LEAKED` in the report (so the leak check is what noticed),
and `a credential written into the scanner's own source` exits 2 with `FALSE HIT` (so the
self-scan is what noticed). Conversely, `the false-hit loop removed along with the
placeholder test` exits 0, which is what proves the first of those was the loop noticing and
not something else.

## 4. Evidence that each original vulnerability is prevented

**S-1.** The behaviour that was possible before is now a named case that has to fail:
`tests/installgate_test.cpp` (1,126 added lines, 34 cases over a real session bus) contains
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

Its `--self-test` plants 13 fakes (a credential in a URL with and without a login name, an
unquoted config secret, a quoted all-letter secret, GitHub classic and fine-grained shapes,
AWS, Google, Slack, Hugging Face, a JWT, a private key block, a `.netrc` line) and 14
files that must **not** be reported, taken from what the first real run produced: an
interpolated clone URL in a document, a `${VAR}` assignment, `REDACTED`/`…`/`changeme`
values, a checksum record, and the shapes Skia's `DEPS` and a C++ session object are
written in (`"https://host/x.git@<revision>"`, `token = activationToken;`, a name followed
by an argument list). Every fake must be found, none of the clean files may appear, no
credential may appear in the report, and the scan must exit 1.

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
* Scanned and found clean: every tracked file in every clone, every workflow in the
  organisation, the build and test logs of this phase, the VM session transcripts, the
  commit messages and diffs, and the remediation reports. **Neither credential appears in
  any repository, workflow, log or commit.** Exposure was limited to the local git
  configuration of the working clones.
* **All 30 configs were rewritten** to the clean form
  `https://github.com/Morii-OS/<repo>.git`. Re-measured after the change with
  `scripts/check-credentials.sh` plus a direct read of every config: **0 of the 33 configs
  now under `/root/p4` hold a credential-bearing URL.** No credential was printed, copied or
  committed at any point in this work; the token was only ever passed through
  `sed -E 's#https://[^@]*@#https://TOKEN@#g'`.
* **Rotation has not been confirmed, and this agent cannot confirm it.** No authenticated
  Git operation was run against these tokens after the finding, deliberately: an operation
  that succeeds would not prove the credential is safe, and any test would have been made
  with a credential that is still live. **The owner must revoke or rotate both tokens before
  anything else is pushed with them.** Until that is confirmed, the credential must be
  assumed valid, and the five branches above stay local: **nothing has been pushed and no
  pull request has been opened for Gate E.** `mori-os` pull request #19 was verified without
  a credential — HTTP 200, `state: open`, `merged: false`, base `e0284282a`, head `e48eee23a`
  — and it was not merged, commented on, closed or otherwise touched.

## 8. Remaining risks, and the decisions they belong to

1. **The exposed write credential is still live until the owner says otherwise** (§7). This
   blocks push and PR creation for all five branches. It is not a code problem and this
   agent cannot retire it.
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

## 9. Not verified, and why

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

## 10. Gate E status

**Gate E is not marked passed.** S-1, S-2 and S-3 are fixed with tests that fail on the old
behaviour, and those tests pass. Two things prevent the gate closing:

* O-8's credential has not been confirmed revoked or rotated, which is an owner action, and
  until it is done the finding cannot be called closed; and
* consequently none of the five branches has been pushed and no pull request has been
  opened, so no fix has been reviewed or landed on `main`.

Nothing in this document should be read as saying otherwise.
