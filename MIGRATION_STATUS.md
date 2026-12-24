# Mori OS Migration Status

Record of what was actually done during the phase-one migration, with the evidence behind each
claim. Date of migration and verification: **2026-12-24**.

## 1. What was inspected before anything was changed

| Item | Method | Result |
|---|---|---|
| Token validity and identity | `GET /user` | Authenticated as `mockifylab`; 5,000 requests/hour available |
| Organization role | `GET /user/memberships/orgs/Morii-OS` | `role: admin`, `state: active` |
| Push permission | Test push of the smallest repository | Confirmed before any bulk work |
| All 27 Mori repositories | `GET /orgs/Morii-OS/repos` + `GET /repos/…/git/refs` | All 27 exist, all public, all report `409 Git Repository is empty` — **zero pre-existing content, zero conflicts** |
| Upstream inventory | `GET /orgs/cutefishos/repos` | 29 repositories, none archived |
| Architecture and build docs | cutefish.org/docs, `docs/building.md`, `AGENTS.md` | Component list, build order and dependency chain confirmed |
| Branches, tags, history | `git clone --bare` + `git for-each-ref` | Recorded per repository before pushing |
| Licenses | `GET /repos/…/license` + in-tree `LICENSE*` files | Catalogued in [UPSTREAM_ATTRIBUTION.md](UPSTREAM_ATTRIBUTION.md) |
| Packaging, CI, ISO | Full tree of `packaging`, `build.yml`, `iso.yml`, `pages.yml`, `debian/build.sh`, `publish.sh`, `versions` | Understood; see [ROADMAP.md](ROADMAP.md) |
| Submodules | Checked during clone | No upstream repository uses Git submodules; vendored third-party code is fetched by scripts (`fetch-skia.sh`, `fetch-pdfium.sh`, Zig/libghostty-vt tarballs) and pinned in `packaging` |

## 2. Migration method

For each confirmed pair:

1. `git ls-remote` the Mori destination. **Push only if it reports zero refs.** If any ref existed,
   the migration would have stopped and reported a conflict instead of touching it. None did.
2. `git clone --bare` the upstream repository — this carries the whole history, every branch and
   every tag, with no rewriting of any commit.
3. Record upstream commit, branch and tag counts.
4. Point the bare clone's `origin` at the Mori repository.
5. `git push --mirror origin`. On a repository with no refs this only ever creates refs; there is
   nothing to overwrite or delete.
6. Re-list the destination refs and compare them, name by name and SHA by SHA, against upstream.

No force-push, no branch deletion, no history rewrite, no repository deletion, no release, no
package publish, no ISO build. The original authorship, `LICENSE` files and copyright headers are
untouched because no commit was modified.

## 3. Verification

The verification script compared, for all 25 migrated repositories, every ref that upstream exposes
(excluding GitHub's internal `refs/pull/*`) against the Mori repository:

- refs present upstream but missing on Mori,
- refs whose SHA differs,
- refs present on Mori but not upstream,
- the resulting default branch.

**Outcome: 25 of 25 repositories are ref-for-ref and SHA-for-SHA identical to upstream. No missing
refs, no SHA mismatches, no extra refs introduced. Default branch is `main` everywhere, as upstream.**

| Mori repository | Upstream | Commits (all refs) | Commits (main) | Branches | Tags | `main` HEAD | Refs on Mori | Verdict |
|---|---|---:|---:|---:|---:|---|---:|---|
| mori-compositor | cutefish-compositor | 649 | 649 | 2 | 0 | `0419151` | 3 | IDENTICAL |
| mori-toolkit | cutefish-toolkit | 366 | 366 | 2 | 0 | `ffbc7e7` | 3 | IDENTICAL |
| mori-framework | cutefish-framework | 358 | 322 | 1 | 5 | `9c61873` | 12 | IDENTICAL |
| mori-core | cutefish-core | 612 | 612 | 1 | 7 | `edf144f` | 16 | IDENTICAL |
| mori-display-manager | cutefish-dm | 43 | 43 | 1 | 0 | `4e6adca` | 2 | IDENTICAL |
| mori-files | filemanager | 943 | 710 | 2 | 7 | `1e7ae30` | 17 | IDENTICAL |
| mori-settings | settings | 844 | 844 | 2 | 7 | `2b1163e` | 17 | IDENTICAL |
| mori-terminal | terminal | 346 | 346 | 1 | 3 | `3189cbd` | 8 | IDENTICAL |
| mori-text-editor | text-editor | 61 | 61 | 1 | 0 | `8761b5b` | 2 | IDENTICAL |
| mori-preview | preview | 156 | 156 | 1 | 0 | `80fbd68` | 2 | IDENTICAL |
| mori-video-player | video-player | 74 | 74 | 1 | 0 | `6d8b46a` | 2 | IDENTICAL |
| mori-calendar | calendar | 58 | 58 | 1 | 0 | `8a61133` | 2 | IDENTICAL |
| mori-calculator | calculator | 37 | 25 | 1 | 3 | `64108a8` | 8 | IDENTICAL |
| mori-clock | clock | 132 | 132 | 1 | 0 | `1c19161` | 2 | IDENTICAL |
| mori-disk-utility | disk-utility | 149 | 149 | 1 | 0 | `130a2a8` | 2 | IDENTICAL |
| mori-system-monitor | system-monitor | 76 | 76 | 1 | 0 | `30991b8` | 2 | IDENTICAL |
| mori-installer | cutefish-installer | 26 | 26 | 1 | 0 | `1d27859` | 2 | IDENTICAL |
| mori-xdg-desktop-portal | xdg-desktop-portal-cutefish | 34 | 34 | 1 | 0 | `00b5828` | 2 | IDENTICAL |
| mori-qt-plugins | qt-plugins | 86 | 86 | 1 | 4 | `cd204c6` | 10 | IDENTICAL |
| mori-computer-use | cutefish-computer-use | 10 | 10 | 1 | 0 | `785bf14` | 2 | IDENTICAL |
| mori-webkit | cutefish-webkit | 25 | 25 | 1 | 0 | `81dfa55` | 2 | IDENTICAL |
| mori-icon-theme | icons | 84 | 81 | 1 | 7 | `e8cd78d` | 16 | IDENTICAL |
| mori-wallpapers | wallpapers | 24 | 20 | 1 | 4 | `d0e37fb` | 10 | IDENTICAL |
| mori-packaging | packaging | 132 | 132 | 1 | 0 | `95dba08` | 2 | IDENTICAL |
| mori-os | cutefish | 26 | 26 | 1 | 0 | `3dc3f24` | 2 | IDENTICAL |
| **Total** | 25 repositories | **5,351** | **5,063** | **29** | **47** | | | **25/25 identical** |

"Commits (all refs)" counts unique commits reachable from every preserved ref, so it is larger than
the default-branch count where upstream keeps feature branches (mori-compositor, mori-toolkit,
mori-files, mori-settings, and the `revert-*` branches).

## 4. Git remotes

Every working clone in the build workspace is configured as intended:

```
origin    https://github.com/Morii-OS/<repo>.git    # Mori OS, the repository to push to
upstream  https://github.com/cutefishos/<repo>.git  # the original Cutefish repository
```

Confirmed by `git remote -v` and by a real `git fetch upstream` on all 25 repositories, after which
`origin/main` and `upstream/main` resolved to the same SHA in every one of them.

An example of the verified output:

```
mori-compositor  origin=https://github.com/Morii-OS/mori-compositor.git   upstream=https://github.com/cutefishos/cutefish-compositor.git
mori-packaging   origin=https://github.com/Morii-OS/mori-packaging.git    upstream=https://github.com/cutefishos/packaging.git
mori-os          origin=https://github.com/Morii-OS/mori-os.git           upstream=https://github.com/cutefishos/cutefish.git
```

> A mistake was made and corrected here, and it is worth recording: the first pass at creating the
> working clones ran `git remote rename origin upstream` on a clone taken from the **Mori**
> repository, which left both remotes pointing at Mori. Every `upstream` URL was then rewritten to
> the correct `github.com/cutefishos` project and re-verified by an actual fetch. The published
> repositories were never affected — only local remote configuration.

## 5. Repository metadata applied

- Descriptions naming both the Mori purpose and the upstream origin — 27/27.
- Topics for discoverability — 27/27 (the `PATCH /repos/{repo}` form silently accepted an empty
  topics list; `PUT /repos/{repo}/topics` is the endpoint that works, and it was used).
- Homepage pointing at the organization — 27/27.
- Visibility left exactly as found: all public. Nothing was renamed, archived, transferred or
  deleted.

## 6. Repositories left empty, and why

| Repository | Reason |
|---|---|
| `mori-screenshot` | No upstream equivalent. There is no screenshot application repository in `github.com/cutefishos`; screen capture and recording are implemented inside `cutefish-compositor` (`src/shell/screenshot/`) and exposed over the `org.cutefish.Screenshot` D-Bus interface, with recording handled by `cutefish-core`'s screen recorder. Populating this repository with unrelated code would be worse than leaving it empty. Its desktop entry `cutefish-screenshot.desktop` already ships from the compositor. |
| `mori-documentation` | No upstream *source* equivalent. The documentation source lives in the `cutefish` repository (`docs/`), which maps to `mori-os`. `cutefishos.github.io` is the built site, pushed automatically on deploy, and is not a source to migrate. |

## 7. What this migration deliberately did not do

- Nothing was installed, configured or changed on the owner's laptop or any other real machine.
  This work happened entirely in a cloud workspace with its own filesystem. **The installed
  operating system is untouched.** [DEVELOPMENT_SETUP.md](DEVELOPMENT_SETUP.md) contains the exact,
  reversible commands to run there.
- No package was built, published or signed. No APT repository was created.
- No ISO was built or uploaded.
- No GitHub release was published.
- No repository was deleted, renamed, archived or made private.
- No upstream commit was modified, squashed, rebased or dropped.

## 8. Open items that need the owner's decision

1. Create a repository for the boot splash (`mori-boot-theme`): `plymouth-theme` has no Mori
   destination, and the full-colour Mori Bloom belongs there.
2. Decide the home for `looks` and the organization `.github` community-health files.
3. Add the approved Mori Bloom artwork — it is not present in any Mori repository, so every change
   that swaps *artwork* rather than text is blocked until it is supplied.
4. Review the licensing gaps in [UPSTREAM_ATTRIBUTION.md](UPSTREAM_ATTRIBUTION.md): `mori-webkit`
   and `mori-packaging` ship no `LICENSE` file at all, and `mori-wallpapers` is third-party
   photography that may not be freely redistributable in an ISO.
