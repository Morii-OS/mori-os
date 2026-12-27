# Mori OS documentation

Documentation for the Mori desktop: what it is made of, how to build it, and the
rules it is designed by. Mori is a derivative of the Cutefish OS project, and the
component names below are upstream's, kept because they are the names of the code
that runs.

- [Mori OS Architecture](../ARCHITECTURE.md): Mori's own description of the
  system, and the table of which `cutefish` names are behavioural and must not be
  treated as branding.
- [Architecture](architecture.md): upstream's description of the same system,
  kept because it is the more detailed reference for the code — the processes,
  libraries and protocols, and how a frame and an input event travel through them.
- [Local Development on the Mori OS Laptop](LOCAL_DEVELOPMENT.md): the
  Mori workspace layout, the origin/upstream remote model, and how to
  branch, build and integrate without touching the installed system. This is
  the guide for building Mori itself.
- [Building Cutefish OS from source](building.md): upstream's own build guide,
  kept for the component table and the dependency notes. It clones
  `cutefishos/*` and does not build Mori.
- [Adding a Language](translating.md): translate the desktop into a new
  language or correct an existing translation.
- [Design Rules](design-rules.md): layout rules for insets and scroll
  bars in rounded windows, panels and cards.
- [Licences and assets](LICENCES.md): what every repository and every image is
  distributed under, and the credit records that are still missing.
- [The website and its documentation](WEBSITE.md): where Mori's public prose is
  going to live, what it has to contain, and what must be true before it is published.
- [Phase 4 blueprint](PHASE4-BLUEPRINT.md): the merge order, the rollback procedures,
  the release validation criteria, and the items only the owner can decide or do.
  It is the plan written **before** Phase 4 ran, and it is kept for that reason; what
  actually happened, with the measurements, is the `PHASE4-*.md` set in the repository
  root, starting at `../PHASE4-FINAL-REPORT.md`. Where the two disagree, the root set is
  the one that has been booted.

Outside `docs/`: [the repository map](../REPOSITORY_MAP.md) for which repository
holds what, [CONTRIBUTING.md](../CONTRIBUTING.md) for the design rules a change is
expected to follow, [UPSTREAM_ATTRIBUTION.md](../UPSTREAM_ATTRIBUTION.md) for
what Mori owes the projects it is built on,
[MORI-IDENTITY-INDEPENDENCE-REPORT.md](../MORI-IDENTITY-INDEPENDENCE-REPORT.md)
for every upstream name in the organisation and what was done to each,
[PACKAGE_IDENTITY_MIGRATION.md](../PACKAGE_IDENTITY_MIGRATION.md) for the package
rename those names are waiting on, and
[PHASE4-FINAL-REPORT.md](../PHASE4-FINAL-REPORT.md) for the first image that was
built, installed, and booted again on its own.
