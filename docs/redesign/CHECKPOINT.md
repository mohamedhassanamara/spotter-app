# Redesign: checkpoint 1 (Phase 0 + Phase 1)

Open `docs/redesign/checkpoint/index.html` for Home next to `docs/design/home_reference.webp`, the navigation and the component gallery.

## What was built
**Phase 0.** `INVENTORY.md` (every screen, sheet, dialog) and 49 "before" screenshots of the old app in `before/`, taken by
`integration_test/redesign_shots_test.dart` on seeded data (the same script will produce `after/`).

**Phase 1.**
- **Tokens:** `lib/core/theme/tokens.dart` (`SpotterTokens` ThemeExtension: colors, spacing, radii, shadows, type, motion; `context.tokens`).
  `AppColors` / `AppType` now hold Mint Dark and the SF Pro type scale, so screens not yet redesigned already pick up the palette, flat cards, new type and
  buttons (they look consistent but are not yet redesigned: they stay in the inventory as `[ ]`).
- **Components** (`lib/core/ui/`): `Pressable`, `SCard`, `StatCard`, `ListCard`/`ListRow`, `IconChip`, `SLabel`/`SectionTitle`, `SProgressBar`, `SRing`, `SButton`
  (primary/secondary/text/destructive), `SIconButton`, `Pill`, `SSegmented`, `showAppSheet`/`AppSheet`, `showAppDialog`/`AppDialog`, `showAppSnack`,
  `SkeletonBox`/`SkeletonCard`, `SEmptyState`, `Entrance` (stagger), `CountUpText`, `AnimatedFill`, `FloatingTabBar`, `TabIcon` (5 custom line icons),
  plus `RankHeroCard` (tier-colored) and, in `lib/shell/`, `AppShell` and `LiveWorkoutBar`.
- **Navigation:** floating pill tab bar (64 pt, inset 16, spring-sliding mint pill, light haptic), live workout bar above it (lifting and cardio),
  fade-through tab switch, shared-axis push, spring sheets, container transform demo (`OpenContainer`, in the gallery).
- **Home** rebuilt: header, rank hero, workout card, readiness + streak stat cards, cardio/recovery list card, weekly challenges. The readiness details
  (reason, baselines, warnings, Health sync, nutrition line) moved into a sheet opened from the readiness card.
- **Debug gallery:** Settings → Debug → Component gallery (`/settings/debug/gallery`).

## Motion tokens
| token | value | use |
|---|---|---|
| `Motion.fast` | 150 ms | press scale (0.97), small state changes |
| `Motion.medium` | 250 ms | entrances, tab fade-through, dialogs, sheet exit |
| `Motion.slow` | 400 ms | sheet entrance, bar/ring fills, count-ups |
| `Motion.stagger` | 40 ms | per item, items 0 to 9 only |
| `Motion.enter / exit / standard` | easeOutCubic / easeInCubic / easeInOutCubic | |
| `Motion.spring` | m 1, k 520, c 34 (~0.35 s, slight overshoot) | tab pill, segmented thumb |
| `Motion.springSoft` | m 1, k 300, c 26 | success moments |
| `Motion.springSheet` | m 1, k 400, c 40 (critically damped) | sheets |

Reduce Motion: entrances, scale, count-up, fills, tab switch, page transitions and sheets are static (`reduceMotion(context)` / `motion()`).

## Verification
- `flutter analyze`: clean (one info in the shots test). Unit/widget/golden: 713 pass.
- Integration: all 59 flows on the iPhone 17 Pro simulator pass. Fixed on the way: week dots overflowed the half-width streak card; the body-map callout overflowed
  by 0.8 px with the new font; the muscle tile of the exercise page is now below the fold (test scrolls it into view).
- Tests changed because structure changed (nothing weakened): tabs found by key (`tab-home` ...), harness `goTab`; Home "Start Lower"/"Resume ..." text replaced by key
  `home-primary-action`; Home streak number read from key `day-streak`; nutrition line is now inside the readiness sheet; "Weekly challenges" label casing;
  `motion_test` tab switch is now fade-through.
- Golden tests so far: component gallery, tab bar (all 5 states) in `test/golden/`. Home / logger / exercise page / Cardio / Progress → Body goldens come with those screens
  (they need provider fixtures).
- Contrast tests: Mint Dark text ≥ 4.5:1; dark text on every tier's hero gradient ≥ 4.5:1 (primary and secondary).

## Deviations from the reference, and why
- Label says "OVERALL RANK", not "STRENGTH RANK" (the app's own name; many tests find it).
- The avatar is a Settings button (the app has no profile photo; Settings was in that corner).
- Push transition on iOS is the Cupertino slide plus a fade (shared-axis look) instead of the animations package's `SharedAxisTransition`, because the latter has no edge swipe-back.
- Workout duration "~40 min" is an estimate computed for display (sets x (45 s + rest)).
- The old streak card's long hint text is kept (`Longest N days · today counts when ...`), the rest day and workout dots are the old ones, shrunk to fit.
- Readiness: "—" and a grey chip when there is no Health data (the old card was a one-line notice).
- Content scrolls behind the floating bar through a transparent bottom bar and `extendBody`; the 5 tabs add `MediaQuery.padding.bottom` to their lists.

## Open points
1. **Cardio live session:** the bar returns to the session, but that screen has no "minimize" button (the system back swipe does it). Adding a minimize button is a small
   behavior change: say if you want it, or I leave the swipe.
2. Performance profiling (frame times) happens in the final pass, on device.
3. The Live Activity (Swift) restyle is in the last phase.
