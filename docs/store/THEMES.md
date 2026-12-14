# Themes

A theme is a data file in `assets/themes/` (listed in `index.json`): every color token, plus style flags for premium packs. `ThemePack` reads it; `AppColors`, `SpotterTokens` and the shared components (cards, tab bar, progress bars, rank hero, celebrations) draw from the active pack. Screens don't read the pack: `test/lint/no_hardcoded_colors_test.dart` fails if a screen does, or if a theme file isn't listed and bundled. Layouts are the same in every theme. Tier colors (Iron … Immortal) stay the same everywhere. Tier-colored text gets darkened just enough to read on light surfaces, keeping its hue.

Checked for every theme by `test/store/theme_test.dart`: text (primary, secondary) and accent text (primary, warning, danger, streak, XP, green, hold) at 4.5:1 or more on background, surface and raised surface; button labels at 4.5:1 on primary; tier ink at 4.5:1 on surface within 12° of its hue; Mint Dark's file equals the built-in default.

| Theme | Tier | Look |
|---|---|---|
| Mint Dark | free (default) | The original: calm, flat, mint |
| Ocean | simple | Deep navy, sea-glass cyan |
| Ember | simple | Charcoal and a hot orange glow |
| Volt | simple | Black and electric lime |
| Clean Light | simple | Bright paper, crisp ink (the one light theme) |
| Neon Arena | premium | Glass cards with a glow, neon outlined tab bar, neon rank hero, glowing bars, pink/cyan/lime sparks, Spotter's neon tank |
| Gold Standard | premium | Sheen cards, brushed-metal tab bar, foil rank hero, rounded bars, gold coins, Spotter's gold tank |
| Midnight Iron | premium | Square bold-edged plates, block tab bar, engraved rank hero, segmented bars, rising embers, Spotter's iron tank |

## Home and the logger in each theme

| Theme | Home | Logger |
|---|---|---|
| Mint Dark | ![](shots/theme-mint_dark-home.png) | ![](shots/theme-mint_dark-logger.png) |
| Ocean | ![](shots/theme-ocean-home.png) | ![](shots/theme-ocean-logger.png) |
| Ember | ![](shots/theme-ember-home.png) | ![](shots/theme-ember-logger.png) |
| Volt | ![](shots/theme-volt-home.png) | ![](shots/theme-volt-logger.png) |
| Clean Light | ![](shots/theme-clean_light-home.png) | ![](shots/theme-clean_light-logger.png) |
| Neon Arena | ![](shots/theme-neon_arena-home.png) | ![](shots/theme-neon_arena-logger.png) |
| Gold Standard | ![](shots/theme-gold_standard-home.png) | ![](shots/theme-gold_standard-logger.png) |
| Midnight Iron | ![](shots/theme-midnight_iron-home.png) | ![](shots/theme-midnight_iron-logger.png) |
