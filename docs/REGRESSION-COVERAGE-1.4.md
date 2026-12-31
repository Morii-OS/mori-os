# Mori OS 1.4 — regression coverage for the defects 1.3 shipped with

A bug fix is not finished when the desktop behaves; it is finished when a test fails without
it. 1.4's phases each fixed defects that 1.3 shipped with, and this file is the index of
those defects, what each one actually was, and the named test that now stands in front of it.
It exists because the alternative is a release note that says "fixed" and a repository where
nobody can point at the line that keeps it fixed.

Everything below ran against AMD64. Nothing here is a physical-hardware result: the virtual
runs are QEMU/TCG and containers, and the developer alone decides physical acceptance.

## 1. The defects, and what pins each one

### A password saved in 1.3 was not there in the next session

`org.freedesktop.secrets` had nobody behind it — Mori shipped no Secret Service provider, so
`OpenSession` failed and `SecretStore::openSession` answered *every* failure the same way: an
empty session, which is indistinguishable from a keyring the user left empty. NetworkManager
asked again at the next connect, and the answer was thrown away when the dialog closed. The
display manager already had the line that unlocks the login collection with the password the
user is typing — `-auth optional pam_gnome_keyring.so` — and the leading dash means "say
nothing when the module is missing", so a fresh install never asked for a keyring password
either.

- Fixed: mori-packaging `7fd260d`, mori-compositor `73a115b`.
- Pinned: `mori-compositor/tests/shell/secret_prompts_test.cpp` —
  `SecretPromptsTest.SaysWhenThereIsNowhereToKeepASecret`,
  `SecretPromptsTest.KnowsAProviderThatRefusesIsStillAProvider`;
  `mori-packaging/debian/ci/install-check.sh` § *the credential store* (added in this phase),
  which asks the **installed system** — not the recipe — for the dependency in the published
  index, the activation file, the daemon, and a PAM module beside the stack that names it.

### An unlock took seconds, and sometimes never came back

`setState()` begins a transition by forgetting every presentation it had, and the secure
barrier holds a session in *Unlocking* — input gated, capture refused — until every output has
presented a frame under the new state. The only code that reported outputs which owe no frame
at all was `DisplayRuntime::setPower()`. A panel that was already off, disabled or blanked and
did not change power state during the transition therefore never answered: with the lid closed
the session stayed Unlocking until that panel woke, and the screen saver's `Lock` reply — which
waits for the same barrier — never returned. The animation and PAM were never the cause.

- Fixed: mori-compositor `c4d7417`, with the claim in its test sharpened by `b3b26be`.
- Pinned: `tests/display_runtime_test.cpp` — `QuietDisplaysOweTheSecureBarrierNoFrame`;
  `tests/session_lock_test.cpp` — `AnUnlockIsMeasuredFromTheMomentItWasAskedFor`,
  `ATransitionThatOverstaysNamesTheOutputsItWaitsFor`,
  `ATransitionFinishedMidAnnouncementStillTellsEveryoneInOrder`,
  `TheLoginScreenIsCoveredFromItsFirstFrame`.

### The dock's click did something the window state did not describe

The click invented a state instead of asking the model, so a buried window stayed buried, and
an application with several windows answered one.

- Fixed: mori-compositor `4c9ab3d`.
- Pinned: `tests/shell/dock_test.cpp` — `AClickNeverInventsAWindowState`,
  `AClickOnABuriedWindowBringsItBack`, `AClickOnTheWindowInTheDocumentTakesItAway`,
  `TheClickWalksEveryWindowOfAnApplication`, `FollowsRunningApplications`.

### One dock number was doing four jobs, and a margin nobody chose was one of them

Icon size, container size, edge margin and reserved strip were derived from each other, and a
legacy margin was written into the geometry rather than read from it.

- Fixed: mori-compositor `3ed1302`, `6f13429`, `8b54bc4`; mori-settings `4b4b7c4`, `acee08a`.
- Pinned: `tests/shell/dock_test.cpp` — `TheIconSpacingIsItsOwnNumber`,
  `TheEdgeSpacingIsItsOwnNumber`, `TheFourGeometryControlsDoNotReachIntoEachOther`;
  `tests/shell/shell_components_test.cpp` — `AStoredDockSizePairDrawsBothSizes`,
  `TheIconSpacingReachesTheDrawnRow`; `mori-settings/tests/logic/dock_test.cpp` —
  `DockSizes.TheSpacingFollowsTheShellForEveryIconSize`.

### The bar had two Mori Blooms, and neither was the approved mark

`BarBrand` was drawn from an SVG `mori-compositor` kept for itself, next to an account avatar
in the leading cell, and the light-ink master rasterised **black**: an SVG gradient replaces the
fill of the path it is applied to, and a stop that carries only `stop-opacity` gets SVG's default
stop colour, which is black — so `-light` and `-dark` came out pixel-for-pixel identical, and the
boot splash went black with them.

- Fixed: mori-toolkit `6b5b710` (one identity set the whole desktop resolves), `e879569` (the ink),
  `978ec8b` (provenance); mori-compositor `0260988`; mori-settings `45326ae`; mori-boot-theme `4187c22`.
- Pinned: `mori-toolkit/scripts/check-identity.py` — the gradient-stop rule (`check_folds`), which
  fails any master whose stops do not name the ink its file name promises; `tests/branding_test.cpp`
  — `BrandDirectory.ADirectoryMissingOneInkNeverAnswersWithTheOther`,
  `ResolvesEachVariantForTheGroundItSitsOn`, `APartialDirectoryIsNeverUsedForTheFileItLacks`;
  `mori-boot-theme/artwork/boot-frames-selftest.py` (11 cases) and `ci-boot-sequence.sh`, whose
  MASTER and SHAPE verdicts were measured on a real panel in QEMU/TCG.

### The bar was missing four cells, and what hung from it disagreed with it

No clock, battery, network or notification indicator; a Do-Not-Disturb bell that was inverted; a
bar radius that did not reach the menus hanging from it; and a bar that drew release defaults
before it had read its own file, with nothing saying so.

- Fixed: mori-compositor `bed4650`, `d26d24f`, `cb09dcc`, `f6bcd65`; mori-settings `985b61b`,
  `4b94b10` (the whole bar on one page, through a named model).
- Pinned: `tests/shell/menubar_view_test.cpp` — `TheMenuBarSettingRoundsTheBarAndWhatHangsFromIt`,
  `IndicatorsPickTheIcons`, `ARightClickOnAControlOffersToRemoveIt`,
  `TheDisplayItemIsThereOnlyWhenTheMachineHasABacklight`, `TheBellCountsWhatTheCentreListsAndIsItsDoor`,
  `AKeysLevelPopupHangsFromItsItemAndLightsIt`, `TheRatesAndTheAppearanceAnswerToTheirControls`;
  `tests/shell/menubar_test.cpp` — `ReadsTheBackgroundFromItsFile`, which now asserts that an
  unread file is the release default *and* that a stated choice beats it in both directions;
  `tests/shell/app_menus_test.cpp` — `TheSessionMenuOpensUnderItsPlateAndClosesOnASecondClick`.

### Software Update said "error" when it meant "not now", and asked for room it did not count

Authorisation was checked against an interface polkit does not publish — the real one is
`CheckAuthorization`, five arguments — so the answer depended on a name no policy owned. A
refusal (`updater exit 2`) was reported as an error. An update could start with nowhere to
unpack. And the release channel was a string in a config file rather than a rule anything
checked.

- Fixed: mori-packaging `6de4bbd`, `aaf0994`, `0854773`, `5f84395`; mori-settings `3ab8d99`.
- Pinned: `mori-packaging/debian/ci/test-mori-update.sh` — the channel rule, the refusal, the
  per-filesystem free-space bill with its 32 MiB margin, and a Mori-1.3-shaped call that must
  **fail**; `debian/ci/test-mori-update-dbus.sh` — the same contract over a real session bus
  against a fake polkit that mirrors the published interface; `debian/ci/check-versions.sh`
  (amd64-only, no ARM entry can appear without a test); `debian/ci/test-publish.sh`;
  `mori-settings/tests/scenarios/softwareupdate_test.cpp` — `ExplainsEachState`,
  `SaysWhichChannelThisMachineFollows`, `TheRefusalFitsThePage`, `NamesTheReleaseTheArchiveOffered`,
  `KeepsDescribingTheReleaseThroughCheckingAndError`, `OffersOnlyMorisOwnNotesLink`.

### A wallpaper was two files, and Settings offered both halves

A design's light and dark halves were separate entries, so the picker offered the half the
desktop was not in and a person could set one without the other.

- Fixed: mori-wallpapers `13fc204`, mori-core `6016aa4`, mori-framework `adb967e`,
  mori-settings `46348e0`.
- Pinned: `mori-core/tests/wallpaper/wallpaper_test.cpp` (271 new lines: a concept is one design
  with two halves); `mori-settings/tests/logic/wallpaper_test.cpp` — `OneTilePerDesignInCurrentTone`,
  `ADesignWithOnlyOneHalfInstalledStillShows`, `ADesignNothingWasFoundForIsNotOffered`,
  `WithoutDesignsTheListIsTheScan`.

### The pointer and the text weight did not belong to the session

Each application picked. There was no value the whole desktop agreed on and no control that set
one.

- Fixed: mori-core `e67fac6`, `9163db5`; mori-framework `30b3531`, `3e6cfc5`; mori-settings
  `e6f71f5`, `98a6715`; mori-toolkit `15abf56`; mori-icon-theme `b2132b2f`, `e200ca9f`.
- Pinned: `mori-core/cutefish-services/tests/cursortheme_test.cpp`,
  `mori-core/cutefish-services/tests/fontweight_test.cpp` — both against the shipped
  `org.cutefish.Appearance.xml`, so an interface change without a service change fails;
  `mori-toolkit/tests/theme_token_test.cpp` for the weight reaching every widget;
  `mori-icon-theme`'s render-and-measure check for the cursor set.

### The Control Center reported things the machine cannot do

Switches for services that never answer, a power row that guessed at the charge, a detail page
whose corner did not match the panel it slid over, and a menu move that closed the panel.

- Fixed: mori-compositor `7018392`, `13b7fbd`.
- Pinned: `tests/shell/controlcenter_test.cpp` — `PrivacySwitchesNoServiceAnswersForAreLeftOut`,
  `ThePowerRowTellsTheChargeAndAsksForTheNextMode`, `TheSessionButtonsAskTheSession`,
  `DefaultPanelFollowsDeviceChangesWhileOpen`, `EachSeparateModulesLensFitsItsSize`,
  `ADetailPageTakesTheControlCentersCorner`, `ADetailPageGrowsOutOfItsSeparateModulesGlass`;
  `tests/shell/app_menus_test.cpp` — `TheSessionMenuShowsOnlyWhatTheSeatIsAllowedToAsk`.

### Eleven corner radii, none of them chosen

The Control Center 16, the OSD, capture toolbar and clipboard picker 18, a notification 20, its
artwork 9, the snap preview 12 against a 14 window, the overview's chips 8 and 6. Nothing linked
a surface's corner to what kind of surface it was.

- Fixed: mori-toolkit `20c5924`, mori-compositor `6742d97`, mori-settings `13b3ac8`.
- Pinned: `mori-toolkit/scripts/check-design-tokens.py` (the scale itself, monotonic, honest about
  which steps are spare), `mori-compositor/tests/design-token-drift.py` and
  `mori-settings/tests/design-token-drift.py` (which surface takes which token, no new numeric
  corner at a definition or a paint call, and — when the toolkit is checked out next door, as
  Mori's component build does — the scale named here being the scale the toolkit defines).
  Each guard's exceptions carry a reason and **fail the run when they stop matching anything**, so
  the list shrinks instead of describing drift that is no longer there.

## 2. How each suite is run

| suite | command | needs |
|---|---|---|
| component C++/Qt tests | pushed branch → the repository's `Build` workflow | nothing local; there is deliberately no host Qt build |
| design-token guards | `python3 scripts/check-design-tokens.py`, `python3 tests/design-token-drift.py` | stdlib Python only |
| identity gate | `python3 scripts/check-identity.py` (mori-toolkit), `check-assets.py` (mori-boot-theme) | stdlib; the geometry check runs without PIL since `770915fb` |
| updater contract | `TMPDIR=/dev/shm bash debian/ci/test-mori-update.sh` | none |
| updater over D-Bus | `TMPDIR=/dev/shm MORI_DBUS_BASE=… MORI_DBUS_PYTHON=… bash debian/ci/test-mori-update-dbus.sh` | a private bus |
| versions / architectures | `bash debian/ci/check-versions.sh` | none |
| publish | `bash debian/ci/test-publish.sh` | `apt-key`, `dpkg-scanpackages` |
| archive publish | `bash debian/ci/test-publish-archive.sh` | the archive key in a scratch `GNUPGHOME`, `gpg`, `sha256sum`, `git`; the remote is a bare repository in the scratch tree, never the real one |
| served archive | `bash debian/ci/archive-live-check.sh [URL] [SUITE]` | the published URL, read as an installed machine reads it; no arguments means the URI the keyring ships and the suite `mori-update` is configured for |
| shipped security configuration | `bash debian/ci/security-config-check.sh` | none; it reads the polkit policy, D-Bus policy, service units and `etc/mori-update/config.json` as they ship |
| release gates | `bash debian/ci/release-gates.sh --ci` | the built packages for `settings-page` |
| install into a scratch archive | `bash debian/ci/scratch-repository.sh` then `bash debian/ci/install-check.sh` | the `.deb` files one build produced; **no signing key**, which is the point of the scratch tree |
| key custody | `GNUPGHOME=<dir> bash debian/ci/key-custody-check.sh` | the real key directory; the production keyring is only ever read |
| migration | `MORI_UPGRADE_SEED=… MORI_EXPECT_VERSION_ID=… RUNNER=<debian 13> bash debian/ci/migration-test.sh OLD-DEBS NEW-DEBS` | the previous release's packages beside this one's, in a throwaway Debian 13; rename parity only when a rename is still pending, otherwise the same-name upgrade |
| workflow artifact names | `bash debian/ci/workflow-artifact-names.sh` | none; it reads the workflow files and injects its own negative test |
| boot sequence | `mori-boot-theme/artwork/ci-boot-sequence.sh` | a panel harness; `boot-vm-prepare.sh` for the guest |
| identity asset gate | `python3 scripts/check-assets.py` (Mori-Web) | stdlib Python only |

## 3. Known 1.3 limitations that are *not* regression-tested

These are recorded so a reviewer does not read the table above as complete in a way it is not.
Each needs an owner's decision or a class of machine Mori does not have, not a test.

- **Every package changes bytes on a 1.3 → 1.4 upgrade.** The version string embeds the CI build
  stamp, so files move even when the source commit did not change. Fixing it means a version
  scheme change; it is a release-policy decision, not a bug.
- **The dock's length still follows its contents.** Its thickness, radius, edge margins and
  reserved strip are independent; the row's length is not, and that trade is written up in the
  1.3 notes and in PR #10 rather than hidden.
- **Builds are not bit-for-bit reproducible**, which is why `cutefish-webkit` is carried as a file.
- **Signing happens on an engineering host, not in CI**, until an owner settles key custody. The
  `Repository` job therefore stays red on purpose, and `key-custody-check.sh` is the gate that
  binds the published key to the one clients trust.
- **A whole-name `strings` search is not a presence test.** LLD tail-merges constants, so names
  appear only as prefixes. The authoritative evidence stays the Settings test suite plus the
  installed asset, which is what §1 points at.
- **Hardware paths are untested.** No GPU-specific code, no suspend/resume on real firmware, no
  AMD hardware beyond building for amd64, and the developer's laptop was never touched.
- **`mori-framework` has no test harness of its own.** Its three 1.4 appearance additions are
  proven from the consumer side — `mori-core` against the shipped `org.cutefish.Appearance.xml`,
  the Settings pages, and the shell tests — rather than by unit tests in that repository.
  Giving it one is its own phase of work; pretending otherwise would be a claim, not a test.
- **The website describes 1.3.0, not 1.4.** That is a stage of the release rather than a defect:
  `releases.json` is generated from the published GitHub releases by
  `Mori-Web/scripts/build-release-manifest.sh`, so a candidate that has not been published cannot
  appear in it, and the showcase section is required by `verify-site.sh` to hold a *real capture*
  per feature group it describes — which means a booted 1.4 session, not a mock-up. What the
  defect was is closed: the logo copies named here (`assets/logo/mori-bloom-splash.svg`,
  `mori-dock-icon.svg`, `assets/og.svg`, `assets/favicon.svg`) no longer carry stop-opacity-only
  gradients, the placeholder comment that shipped in the favicon is gone, and
  `Mori-Web/scripts/check-assets.py` now refuses a `<stop>` that names no colour, a raster, a
  geometry change against the approved mark, or an unnamed SVG. It is self-tested: a deleted
  `stop-color` and a single changed arc digit each fail the run.
