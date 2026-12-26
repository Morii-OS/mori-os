# Mori OS — Project Vision

*Bloom into your world.*

## What Mori OS is

Mori OS is a personal Linux operating system, initially for one laptop and later for one PC, built on
the [Cutefish](https://github.com/cutefishos) desktop. It exists so that the whole stack — compositor,
toolkit, applications, packaging and identity — can be shaped deliberately into one coherent thing,
instead of being assembled from other projects' defaults.

The reference point for feel is a modern macOS-class desktop: calm, cohesive, quick to use, and
consistent from the boot splash to the smallest dialog. The reference point for the code is Cutefish:
a desktop written from scratch in C++ and Skia, with no KDE or GNOME underneath it, which makes it a
foundation Mori can genuinely own rather than merely configure.

## What "owning it" means here

Not a rename. A rename is a day of work and produces nothing but a different word on the same
screens. Owning it means, in this order:

1. **Own the source.** Every component lives in a Mori repository, with its real history — not a
   squashed copy — so Mori can be built, bisected and blamed from Mori's own infrastructure.
   Done in phase one; see [MIGRATION_STATUS.md](MIGRATION_STATUS.md).
2. **Own the identity.** The system says Mori where a person looks: `os-release`, the About page, the
   session entry, the installer, the boot splash, the wallpapers, the icons, the wordmark.
   Started in phase two; artwork is blocked on the approved assets.
3. **Own the interfaces.** Eventually the D-Bus names, Wayland protocols, namespaces and package
   names become Mori's too. This is deliberately last, because it is the part that can break the
   desktop, and it needs a designed compatibility migration rather than a search and replace.
   See [ARCHITECTURE.md](ARCHITECTURE.md#branding-versus-technical-identifiers).
4. **Own the distribution.** A Mori APT repository, Mori packages, a Mori signing key, a Mori ISO,
   and a release process. None of this exists yet, and none of it should exist before the desktop
   beneath it has been customized and tested.
5. **Own the design.** Not just new colours on old screens: a design language of one's own, then the
   animations and interactions that express it. The toolkit and the compositor are where this happens.
6. **Own new capabilities.** Applications and features that do not exist upstream at all — a Mori
   screenshot tool being the obvious placeholder in the repository set.

## Design direction

Visually, Mori is calm rather than loud:

- a minimal, symmetrical four-petal flower as the single symbol;
- muted sage and teal as the primary tones, soft lavender and warm cream as backgrounds;
- light backgrounds carry a dark monochrome flower, dark backgrounds a white one;
- the menu bar carries only a small monochrome flower, never text;
- the boot splash is the one place the flower appears in full colour;
- the application icon is the rounded-square form.

Interaction-wise, the goal is a desktop that feels continuous: motion that connects a window to where
it came from, transitions that do not interrupt, and controls that behave the same way everywhere.

The foundation's own design rules are preserved in [docs/design-rules.md](docs/design-rules.md) and
remain the working baseline until Mori's design language supersedes them deliberately.

## Principles

- **Respect the foundation.** Original authorship, copyright notices, licenses and third-party
  acknowledgements stay. Upstream stays named as the origin of the code it wrote, and stays
  re-syncable. Mori is a derivative project, not a rival one.
- **Nothing irreversible without approval.** No force-push, no deletion, no history rewrite, no
  published release or package, no ISO, no change to the installed operating system without an
  explicit yes.
- **Verifiable over impressive.** A claim in these documents is backed by a command that was actually
  run. A build that was not run is not reported as passing.
- **Correct today, not only correct after the rename.** Compatibility identifiers are preserved while
  the brand changes, so every intermediate state is a working desktop.
- **Personal first.** This is built for one person's daily use. Public usability is a consequence, not
  the target.

## What Mori OS explicitly is not — yet

- Not a public commercial distribution. The source repositories are public; there is no distribution
  to the public and no support commitment.
- Not a Debian fork or a GNU/Linux "distro" in the community sense. It is a personal system that
  happens to build on Debian trixie, as its foundation does.
- Not a systemd-free, Wayland-optional, or multi-compositor desktop. The foundation's constraint that
  Mori's own code is a single compositor and a single toolkit is inherited.
- Not finished. There is no Mori ISO, no Mori APT repository and no Mori release. The
  [roadmap](ROADMAP.md) is the honest order in which those will appear.

## Definition of done for the foundation phase

The phase this repository opens with is complete when:

- [x] every Mori repository has been inspected and its actual state recorded;
- [x] every confirmed upstream component is present in Mori with full history, branches and tags;
- [x] `origin` is Mori and `upstream` is Cutefish in every working clone, verified by fetching;
- [x] the upstream-to-Mori mapping, including the gaps, is documented;
- [x] licenses and attribution are catalogued, including the ones that are missing upstream;
- [x] user-facing branding reads Mori OS where that is safe, and technical identifiers do not;
- [ ] the developer laptop is pointed at Mori as its source of truth — prepared, not executed;
- [ ] a Mori APT repository and ISO exist — deliberately out of scope for this phase.
