# Store and credits

Credits are earned by training and spent in the store. No real money, no in-app purchases.

## Earn rules

Every number lives in `lib/features/store/domain/credit_rules.dart` (`CreditRules`).

| Rule | Credits | Notes | Daily cap |
|---|---:|---|---|
| Finish a workout | 20 | At least 6 working sets. The only reward a past-logged or ego-flagged workout gets | counts |
| Cardio from Apple Health | 10 | 20 minutes or more | counts |
| Weekly target | 25 | 3 workouts Monday–Sunday by default (lifting and cardio); target set in How to earn, 1–7 | counts |
| Personal record | 5 each | At most 2 per workout | counts |
| Lift rank up | 2 division / 6 tier | Scaled by tier reached: Iron ×1.0 … Immortal ×3.0 | division counts, tier does not |
| Muscle rank up | 3 / 8 | Same scaling | division counts, tier does not |
| Overall rank up | 10 / 30 | Same scaling | division counts, tier does not |
| Streak milestone | 20 (7 d), 30 (14), 60 (30), 90 (60), 150 (100), 200 (180), 365 (365) | Once per streak run | does not count |
| Weekly challenge | 15 | Each completed | counts |
| Achievement | 25 | Each unlocked | does not count |
| Comeback | 25 | First workout after 7+ days off | counts |
| Starting grant | 5 per past workout, max 300 | Once, from history, one ledger row | — |
| Level up | 15 each, 50 on every 5th level | Every new level, from XP | does not count |
| Target streak | 5 × weeks in a row | Weekly target hit 2+ weeks running, on top of the target itself; counts at most 10 weeks (50) | counts |
| Monthly goal | 75 | 12 workouts (lifting and cardio) in a calendar month | does not count |
| Cardio week | 30 | 150 minutes of imported cardio Monday–Sunday | counts |
| Spotter's earnings | 1 an hour away | Only with the Tycoon Spotter worn: up to 8 a day, collected when the app opens (a long absence pays up to 7 days) | does not count |

- Daily cap: 60 credits a day from the everyday rules. Tier rank-ups, streak milestones and achievements are one-off big events and go through.
- A workout that moves many ranks pays its best 3 lift/muscle rank-ups (plus the overall rank).
- Never paid: sets, minutes, kilos or volume (no junk-volume incentive), following the coach's suggestions, ego sets (an ego-flagged workout earns the finish reward only).
- Liftoff imports don't earn credits: the starting grant covers the history.

## The ledger

`CreditLedger` (schema v15) is append-only: id, time, amount, kind (earn, spend, grant, reversal, adjust), reason, source event id, session id, reversed row, note. The balance is the sum of the rows; nothing edits or deletes a row.

- **Idempotent per source event.** Each award has a source id (`workout:<id>`, `pr:<session>:<exercise>`, `rank:<scope>:<id>:<tier>:<division|tier>`, `streak:<run start>:<days>`, `week:<monday>`, `cardio:<health id>`, `achievement:<key>`, `challenge:<id>`, `comeback:<id>`, `grant:starting`, `level:<n>`, `weekrun:<monday>`, `month:<yyyy-mm>`, `cardioweek:<monday>`, `tycoon:<away since>`). A partial unique index on (source event, generation) makes a second live payment impossible, even outside the repository. Re-imports, edits, backfills and restarts can evaluate the same event as often as they like.
- **Delete or edit.** Deleting a workout adds one reversal row per paid row. Editing (backfill replace) reverses, then the re-evaluated workout pays once more under the next generation. Net: a workout pays once.
- **Capped to 0.** An award trimmed to 0 by the daily cap is still recorded, so the same event never pays later.
- **Debug.** Settings → Credits balance (debug builds only) writes one visible `adjust` row. There is no other way to change the balance.

## Prices

| Item | Price | Weeks (mean) | Weeks (steady state) |
|---|---:|---:|---:|
| Simple theme (Ocean, Ember, Volt, Clean Light) | 250 | 1.1 | 1.6 |
| Premium pack (Neon Arena, Gold Standard, Midnight Iron) | 1,000 | 4.3 | 6.5 |
| Legendary theme (Aurora, Solar Cycle, Inferno, Chroma Shift) | 2,500 | 10.7 | 16.3 |
| Gilded Spotter (Lucky) | 1,800 | 7.7 | 11.8 |
| Cosmic Spotter (Stargazer) | 2,200 | 9.4 | 14.4 |
| Phoenix Spotter (Rebirth) | 2,800 | 12.0 | 18.3 |
| Tycoon Spotter (Tycoon) | 3,500 | 15.0 | 22.9 |
| Classic headband | 150 | 0.7 | 1.1 |
| Gym cap | 200 | 1.0 | 1.4 |
| Sweatbands | 120 | 0.6 | 0.8 |
| Gold chain | 350 | 1.7 | 2.5 |
| Champion cape (overall Diamond+) | 750 | 3.6 | 5.3 |
| Santa hat (December) | 180 | 0.9 | 1.3 |
| Winter beanie (November–February) | 160 | 0.8 | 1.1 |
| ×1.5 XP, next 3 workouts | 100 | 0.5 | 0.7 |
| ×2 XP, 24 hours | 140 | 0.7 | 1.0 |
| Streak shield (hold up to 2) | 175 | 0.8 | 1.2 |
| Starter rewards: Cheat meal (7-day cooldown) / Movie night / New gym shirt (30-day cooldown) | 300 / 250 / 1,000 | | |

Mint Dark is free. Week figures come from the simulation with the new earn rules ([SIMULATION.md](SIMULATION.md)); Tycoon's own income is left out. A premium pack includes its Spotter tank top. Real-life rewards are created and priced by the user; the starters are suggestions (editable, deletable).

## Simulation

`test/store/economy_simulation_test.dart` replays the real history (127 workouts, April–November 2026) through the same PR, rank, streak and weekly logic the finish screen uses. Full report: [SIMULATION.md](SIMULATION.md).

- Mean: 233 credits a week over all 33 weeks (210 before level-ups, target streaks, monthly goals and cardio weeks); 153 a week over the last 12 (steady state, once the first-months burst of new records and first ranks is over).
- Where they come from: finishing workouts 31%, new tiers 22%, records 14%, weekly target 7%, challenges 6%, divisions 5%, monthly goal 5%, level-ups 4%, streaks 3%, comebacks 1%, target streaks 1%.
- Targets met: a simple theme takes 1.1–1.6 weeks, a premium pack 4.3–6.5 weeks, a legendary theme 10.7–16.3 weeks (3–4 months), a legendary Spotter 7.7–22.9 weeks. The test fails if a price drifts out of those ranges.
- Assumptions: one weekly challenge completed each training week, achievements left out, 80 kg bodyweight for the ranks (the snapshot has no weigh-ins), weekly target 3, no ego flags.
- First version (before tuning) paid 344 a week, a third of it from tier-ups. Records and rank-ups were cut, rank-ups per workout capped at 3, the daily cap lowered from 100 to 60, and prices raised 20–35%.

## Legendary Spotters

Special Spotters are designed for each of the three characters, not recolored, and add an aura drawn behind and in front. One at a time, worn from the store, on the user's own character (Settings → Spotter):

- **Blob**: redrawn for this, a chibi build (a big round head with the face and headband, a small torso with the lanyard, arms from the shoulders, stubby legs and sneakers) so it dresses like the others: Gilded is a king (crown with a clover, red velvet cape, gold tunic with a clover buckle), Cosmic an astronaut (glass helmet, space suit, gloves and boots), Phoenix a hooded bird costume (flame crest, wings, feathered suit), Tycoon a gentleman (top hat, monocle, tuxedo with a gold bow tie). It stays mint underneath.
- **Robo**: new plating with its details: gold with rivets and a ruby antenna; deep space with a ringed planet antenna; fire with ear fins and flame decals; obsidian with gold trim, a coin antenna and a bow tie. Its LEDs change color too.
- **Coach**: new clothes, his skin and hair stay his: a gold tank with a clover, a galaxy tank with a moon, a flame-hemmed tank, a black waistcoat over a white shirt with a gold bow tie. The skin's clothes take the place of a premium pack's tank; hats, chain, sweatbands and cape still go on top.

![](shots/spotter-skins.png)

Drawn in `lib/features/companion/rig/mascot_skins.dart` (`RigLook` holds each skin's materials). `test/companion/skin_sheet_render_test.dart` writes the sheet above: `SKIN_SHEET=$PWD/docs/store/shots/spotter-skins.png flutter test test/companion/skin_sheet_render_test.dart`.

| Spotter | Look | Perk |
|---|---|---|
| Gilded | Solid gold, trailing sparkles | Lucky: a 1 in 4 chance per workout of +25% to +100% bonus XP |
| Cosmic | Deep-space violet, twinkling stars | Stargazer: +10% XP on every workout |
| Phoenix | Wreathed in flame, embers rising | Rebirth: streak milestones and comebacks pay 50% more credits |
| Tycoon | Obsidian and gold, coins in orbit | Tycoon: 1 credit an hour away, up to 8 a day |

- XP perks apply to live workouts with 6+ working sets, are seeded by the session (the same workout always rolls the same), show on the summary and are stored as their own XP row (`perk:<name>`). XP only: never ranks, credits or streaks.
- Tycoon: the app records when it goes to the background and pays on the next launch or resume. It was capped at 8 a day so resting never pays more than training (24 a day would have been up to 168 a week against about 150 from training).

## Level borders

The level ring on Home and Profile sits in a border that changes with the level, like a game's rank frame: Rookie (1), Bronze (5), Iron (10), Silver (15), Gold (20), Jade (25), Platinum (30), Ruby (35), Sapphire (40), Amethyst (45), Diamond (50), Master (60), Grandmaster (75), Legend (100). Each adds ornaments (rivets, crest, laurel, gems, wings, spikes, crown), and the higher ones are animated (shimmer, flames, prism, orbit; still with Reduce Motion). Tap the ring on Profile for every border, locked or unlocked. Defined in `lib/features/gamification/domain/level_borders.dart`.

## Boosts and shields

- **XP boosts** multiply XP only (level). Ranks, credits and streaks never read XP. One at a time; the store and Profile show what's left ("2 workouts left", "5 h 20 min left"). A workout-count boost uses one workout per workout with 6+ working sets. Live workouts only (not past-logged).
- **Streak shields.** The day streak allows 2 rest days in a row. A held shield covers the day that would end it, and a second one the day after. Shields are spent automatically at launch, on resume and at midnight, and only when that saves the streak (never on a streak that's already lost, never for a day that ended before the shield was bought). Home shows a notice naming the day covered until dismissed. Hold at most 2.

## Store UI

- Entry: the credits chip on Home (top right) and the Store card on Profile. No sixth tab.
- Store: balance (counts up), How to earn, Wallet; Featured (legendary items first); Themes (tap opens the live preview); Legendary Spotters (perk on each card); Spotter (tap to buy, or to put on/take off owned pieces; the cape is locked below overall Diamond); Boosts and shields; My rewards.
- Purchase: confirm sheet (price, balance, after) → coins fly into the item, the theme's celebration plays → Equip now / Wear it now / Later (or "Enjoy it!" for a reward).
- Theme preview: for a legendary theme, a slider walks its gradient (first set → last set, midnight → midnight, day 1 → 60 days). The real Home (with the theme's tab bar) and the real logger on a demo workout in an in-memory database, drawn in the theme. Leaving gives the equipped theme back.
- After a workout that earned credits: a credits step last, the total counting up, then each line (struck-through amounts where the daily cap trimmed).
- Wallet: every ledger row, filter All / Earned / Spent / Reversed.
- Settings → Appearance: owned themes, tap to switch.

## Backup and migration

- Schema v15 adds `credit_ledger`, `owned_items`, `xp_boosts`, `streak_shields`, `real_rewards`, `reward_redemptions`. The automatic pre-migration backup is written before the upgrade (`v15-from-vN`). Covered by `test/data/migration_test.dart` (v14 → v15 and v1 → v15).
- The JSON export has a `store` section: balance, ledger, owned items, equipped theme and cosmetics, weekly target, boosts, shields, rewards, redemptions.

## Screenshots

In [shots/](shots/), taken on the iPhone 17 Pro simulator by `integration_test/store_tour_test.dart` and `integration_test/legendary_tour_test.dart`. See [THEMES.md](THEMES.md) for every theme.

| | |
|---|---|
| Store | ![](shots/store-1-top.png) ![](shots/store-2-themes.png) ![](shots/store-3-spotter.png) ![](shots/store-5-rewards.png) |
| How to earn, preview | ![](shots/store-how-to-earn.png) ![](shots/preview-home.png) ![](shots/preview-logger.png) |
| Purchase | ![](shots/purchase-1-confirm.png) ![](shots/purchase-2-coins.png) ![](shots/purchase-3-unlocked.png) ![](shots/purchase-4-worn.png) |
| Real-life rewards | ![](shots/reward-1-confirm.png) ![](shots/reward-2-enjoy.png) ![](shots/reward-3-editor.png) ![](shots/reward-4-history.png) |
| Wallet, credits step | ![](shots/wallet-1-all.png) ![](shots/wallet-2-spent.png) ![](shots/after-credits.png) |
| Level borders | ![](shots/legendary-1-home-border.png) ![](shots/legendary-2-profile-border.png) ![](shots/legendary-3-borders-sheet.png) ![](shots/legendary-4-borders-sheet-end.png) |
| Legendary themes and Spotters | ![](shots/legendary-6-store-legendary-themes.png) ![](shots/legendary-7-store-spotters.png) ![](shots/legendary-8-store-spotters-2.png) |
| Legendary preview | ![](shots/legendary-9-preview-aurora-start.png) ![](shots/legendary-10-preview-aurora-end.png) |
| Buying a Spotter | ![](shots/legendary-11-buy-phoenix.png) ![](shots/legendary-12-phoenix-unlocked.png) ![](shots/legendary-13-phoenix-worn.png) |
| Aurora during a workout | ![](shots/legendary-14-home-aurora-phoenix.png) ![](shots/legendary-15-logger-aurora-start.png) ![](shots/legendary-16-logger-aurora-later.png) |
| Entries | ![](shots/home-credits-chip.png) ![](shots/profile-store-entry.png) ![](shots/settings-appearance.png) |
