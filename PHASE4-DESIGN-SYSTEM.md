# Phase 4 — Design system

Milestone M3. Mori's visual identity is four colours, a metric scale, and a rule about what a
colour is allowed to carry. This document records the values, how each was checked, and one
defect the check found in the code that was supposed to already implement them.

## 1. Identity, and what it is not

Mori OS is **Mori**, tagline **"Bloom into your world."**, mark: a four-petal bloom in muted
sage and teal, with soft lavender and warm cream as the supporting colours.

Two things this deliberately is not. It is not a re-skin of the desktop it descends from — the
colour decisions below change the surfaces, the accent and the metric scale, not just a wallpaper
and a logo. And it is not a copy of another desktop's look: the layout vocabulary (menu bar,
dock, overview) is inherited from the compositor's own design, and where a decision was forced by
matching a competitor's, that is noted rather than silently done.

## 2. The tokens

`mori-toolkit/src/ui/theme.h` and `Theme::light()` / `Theme::dark()` in `src/ui/theme.cpp`:

| role | light | dark |
| --- | --- | --- |
| background | `0xF6F4EF` (cream) | `0x141817` |
| secondBackground | `0xFCFBF8` | `0x1C211F` |
| alternateBackground | `0xEAE7DF` | `0x262D2A` |
| text | `0x24332F` | `0xEAF0EC` |
| disabledText | `0x57655F` | `0x93A29C` |
| highlight | `accent::sage` = `0x1F7A6C` | `0x4FB39D` (teal, lightened for dark surfaces) |
| highlightedText | chosen by `readableTextOn()` | chosen by `readableTextOn()` |

Accents, in the order `Appearance/AccentColor` indexes them — `accent::all`, nine entries:

```
sage 0x1F7A6C · blue 0x1A76FF · red 0xFF5C6D · green 0x35BF56 · lavender 0x8C7BD6
purple 0x8266FF · pink 0xCA64AC · orange 0xFEA042 · grey 0x4F596B
```

Metrics are shared by both themes (`LightAndDarkShareMetrics` asserts it): radii
8 / 10 / 12 / 14, window radius 14, spacing 6 / 9 / 12, font 9 pt, where `fontSize()` converts
points to logical pixels at 96 dpi as `pt * 4 / 3`.

## 3. What the checks measure, and what they found

`tests/theme_token_test.cpp` does not assert that a colour is "nice"; it computes WCAG 2.1
relative luminance from the sRGB components and reports ratios. The eight text pairs a person is
meant to read, in both themes, with the floor each is held to:

| pair | light | dark | floor |
| --- | --- | --- | --- |
| text / background | 12.02 | 15.50 | 4.5 |
| text / secondBackground | 12.77 | 14.12 | 4.5 |
| text / alternateBackground | 10.69 | 12.19 | 4.5 |
| disabledText / background | 5.57 | 6.73 | 4.5 |
| disabledText / secondBackground | 5.91 | 6.13 | 4.5 |
| disabledText / alternateBackground | 4.95 | 5.29 | 4.5 |
| highlightedText / highlight | 5.17 | 7.49 | 4.5 |
| highlight / alternateBackground | 4.19 | 5.54 | 3.0 |

`disabledText` is exempt from AA in WCAG terms; it is held to 4.5 here anyway, because a greyed
out label that nobody can read is not a disabled label, it is a lost one. `highlight` against a
surface is graphical contrast (1.4.11), so its floor is 3.0.

The numbers above were recomputed independently in Python from the hex values at the time this
document was written, and matched the test's own output; a test that prints a ratio is worth more
than a test that prints a boolean.

`readableTextOn()` exists because white is not a label colour: white on the dark-theme accent
measures **2.54**, which fails AA outright. Four of the nine accents are too light for white
(green 2.4, orange 2.0 among them). Rather than forbid those accents, the toolkit compares white
`0xFFFFFF` and ink `0x101010` against the accent and takes whichever wins, so choosing an accent
never costs a person legible button text. `EveryAccentCarriesReadableLabelText` asserts ≥ 4.5 for
all nine, and `EveryAccentIsVisibleOnBothBackgrounds` asserts ≥ 1.5 against both backgrounds.

### The two failures, and what each turned out to be

CI run for `mori-toolkit` PR #7 failed, and reading the log rather than guessing produced two
genuine defects:

1. **The test did not compile.** `EXPECT_GE` was called with one argument twice, because the
   test read `pair.required` and the struct member is `pair.floor`. A macro used before it is
   declared is also reported as "not declared in this scope", which is why the log showed three
   errors for two calls. Fixed in `b2626a7`.
2. **`MetricScaleIsMonotonic` was wrong about the design.** It asserted
   `hugeRadius < windowRadius`; both are `14`, intentionally — the scale stops growing at the
   top, and window corners use the largest value. The assertion became
   `EXPECT_GE(windowRadius, hugeRadius)`, which still catches a scale that decreases, and no
   longer fails on a scale that correctly stops.

That distinction matters for the phase. A failing test is either a broken product or a broken
test, and the only way to tell is to read the value it printed and decide which of the two the
design document says is right.

## 4. The accent drift, which the tokens exposed

While wiring the tokens into Settings, `accent::all` turned out to be the third copy of the
accent order in the tree:

| where | list |
| --- | --- |
| `theme.h` `accent::all` | 9 colours, index 0 = sage |
| `mori-toolkit/src/ui/appearance.cpp` | a private `kAccents[]`, also 9 — with a comment claiming Settings used `accent::all` |
| `mori-settings/.../appearancepage.cpp` | 7 colours, index 0 = **blue** |

The user-visible defect: the appearance picker drew seven swatches and sent the swatch's position
as the setting index, while the toolkit resolved that index against a different list. Clicking
the first swatch asked for sage and applied blue; the selection never matched the swatch until a
second click, and Mori's own accent and one of its three identity colours were not offered at
all.

Both copies are gone (`32649e2` in mori-toolkit, `6eb905d` in mori-settings): `theme.h` is the
single list, the watcher indexes it, and Settings draws its swatches from it and writes indices
into it. The bounds check now uses `accent::count` instead of `std::size()` on a second array.

This is why "single source of truth" is a milestone rather than a slogan: the three lists held the
same seven colour names in different positions and disagreed about whether sage and lavender
existed at all. Nothing failed loudly, because an index is a valid index in every list.

## 5. What is deliberately not restyled yet

- `Theme::iconTheme` still defaults to `"Cutefish"`, because `/usr/share/icons/Cutefish` is still
  the installed icon theme directory — confirmed against the delivered image's file list, not from the
  source tree. Renaming it touches five repositories and every path reference. The condition written
  here originally ("it waits until after the first successful VM boot") has been met, and the reason has
  changed with it: the boot happened, so a rename now alters an artifact that has been installed and
  booted rather than one that was never validated. It belongs with the package-identity waves in
  `PHASE4-PACKAGING-INDEPENDENCE.md`. See `PHASE4-DESKTOP-INTEGRATION.md`.
- D-Bus service and interface names (`org.cutefish.Services`, `org.cutefish.*`) are unchanged.
  They are a protocol, not branding, and renaming them would break every client that is not
  rebuilt in lockstep, including third-party portal consumers.
- Qt plugin and platform-theme identifiers (`QT_QPA_PLATFORMTHEME=cutefish`) are unchanged for the
  same reason: the value is a lookup key that other software already writes into its own settings.

## 6. Evidence

- mori-toolkit CI run 11 (`b2626a7`) and run 12 (`32649e2`): both completed **success**, including
  `tests/theme_token_test.cpp` in the suite.
- mori-toolkit PR #7 merged to `main` at `a419a30`, which is what unblocked mori-settings: CI run 11
  had failed with `'count' is not a member of 'cutefish::ui::accent'` — the honest consequence of a
  dependency built from another repository's `main` — and passed after the merge.
- mori-settings CI run 11 (`6eb905d`): **success** after the toolkit merge.
