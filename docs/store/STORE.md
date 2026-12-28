# Store and credits

Credits are earned by training and spent in the store. No real money, no in-app purchases.

## Earn rules

Every number lives in `lib/features/store/domain/credit_rules.dart` (`CreditRules`).

| Rule | Credits | Notes |
|---|---:|---|
| Finish a workout | 20 | At least 6 working sets. The only reward a past-logged or ego-flagged workout gets |
| Cardio from Apple Health | 10 | 20 minutes or more |
| Weekly target | 25 | 3 workouts Monday–Sunday by default (lifting and cardio); target set in How to earn, 1–7 |
| Personal record | 5 each | At most 2 per workout |
| Lift rank up | 2 division / 6 tier | Scaled by tier reached: Iron ×1.0 … Immortal ×3.0 |
| Muscle rank up | 3 / 8 | Same scaling |
| Overall rank up | 10 / 30 | Same scaling |
| Streak milestone | 20 (7 d), 30 (14), 60 (30), 90 (60), 150 (100), 200 (180), 365 (365) | Once per streak run |
| Weekly challenge | 10 / 15 / 25 + 200 / 350 / 600 XP | By difficulty (easy / medium / hard); claimed by hand on Home |
| Achievement | 15–200 | By how hard it is; claimed by hand from the achievement's details on Profile, any time later. Old 25-credit payments top up |
| Comeback | 25 | First workout after 7+ days off |
| Starting grant | 5 per past workout, max 300 | Once, from history, one ledger row |
| Daily task | 2 / 3 / 5 + 25 / 40 / 60 XP | Easy / medium / stretch; done inside a workout, claimed by hand on Home the same day. No all-three bonus |
| Level checkpoint | every 5 levels: credits, boosts, shields, titles | Claimed by hand on Profile ([REWARDS.md](REWARDS.md)) |
| Season chest | 50 / 100 / 175 / 300 + items | By days trained in the season; claimed after it ends ([REWARDS.md](REWARDS.md)) |
| Target streak | 5 × weeks in a row | Weekly target hit 2+ weeks running, on top of the target itself; counts at most 10 weeks (50) |
| Monthly goal | 75 | 12 workouts (lifting and cardio) in a calendar month |
| Cardio week | 30 | 150 minutes of imported cardio Monday–Sunday |
| Spotter's earnings | 1 an hour away | Only with the Tycoon Spotter worn: up to 8 a day, collected when the app opens (a long absence pays up to 7 days) |

- No daily limit: everything achieved in a day pays in full. (A 60-a-day cap was removed in December 2026: it discouraged achieving more on a good day.)
- XP: a workout also earns streak bonus XP, `min(300, 20 + 3 × streak days)` from a 2-day streak, once a day (`xp_events` reason `streak:<day>`), doubled by the Celestial Spotter.
- A workout that moves many ranks pays its best 3 lift/muscle rank-ups (plus the overall rank).
- Never paid: sets, minutes, kilos or volume (no junk-volume incentive), following the coach's suggestions, ego sets (an ego-flagged workout earns the finish reward only).
- Liftoff imports don't earn credits: the starting grant covers the history.

## The ledger

`CreditLedger` (schema v15) is append-only: id, time, amount, kind (earn, spend, grant, reversal, adjust), reason, source event id, session id, reversed row, note. The balance is the sum of the rows; nothing edits or deletes a row.

- **Idempotent per source event.** Each award has a source id (`workout:<id>`, `pr:<session>:<exercise>`, `rank:<scope>:<id>:<tier>:<division|tier>`, `streak:<run start>:<days>`, `week:<monday>`, `cardio:<health id>`, `achievement:<key>`, `challenge:<id>`, `comeback:<id>`, `grant:starting`, `level:<n>`, `weekrun:<monday>`, `month:<yyyy-mm>`, `cardioweek:<monday>`, `tycoon:<away since>`). A partial unique index on (source event, generation) makes a second live payment impossible, even outside the repository. Re-imports, edits, backfills and restarts can evaluate the same event as often as they like.
- **Delete or edit.** Deleting a workout adds one reversal row per paid row. Editing (backfill replace) reverses, then the re-evaluated workout pays once more under the next generation. Net: a workout pays once.
- **Old daily cap.** Rows written before the cap was removed keep their trimmed amount, with the full one in `uncapped` (the wallet shows it). New rows never set it.
- **Debug.** Settings → Credits balance (debug builds only) writes one visible `adjust` row. There is no other way to change the balance.

## Prices

| Item | Price | Weeks (mean) | Weeks (steady state) |
|---|---:|---:|---:|
| Simple theme (Ocean, Ember, Volt, Clean Light) | 300 | 1.0 | 1.2 |
| Premium pack (Neon Arena, Gold Standard, Midnight Iron) | 1,200 | 3.9 | 5.0 |
| Legendary theme (Aurora, Solar Cycle, Inferno, Chroma Shift) | 2,500 | 8.2 | 10.4 |
| Gilded Spotter (Lucky) | 2,000 | 6.5 | 8.3 |
| Cosmic Spotter (Stargazer) | 2,200 | 7.2 | 9.2 |
| Phoenix Spotter (Rebirth) | 2,800 | 9.2 | 11.7 |
| Tycoon Spotter (Tycoon) | 3,500 | 11.4 | 14.6 |
| Classic headband | 150 | 0.5 | 0.6 |
| Gym cap | 200 | 1.0 | 1.4 |
| Sweatbands | 120 | 0.4 | 0.5 |
| Gold chain | 350 | 1.7 | 2.5 |
| Champion cape (overall Diamond+) | 750 | 3.6 | 5.3 |
| Santa hat (December) | 180 | 0.9 | 1.3 |
| Winter beanie (November–February) | 160 | 0.8 | 1.1 |
| ×1.5 XP, next 3 workouts | 100 | 0.3 | 0.4 |
| ×2 XP, 24 hours | 140 | 0.5 | 0.6 |
| Streak shield (hold up to 2) | 175 | 0.6 | 0.7 |
| Starter rewards: Cheat meal (7-day cooldown) / Movie night / New gym shirt (30-day cooldown) | 300 / 250 / 1,000 | | |

Mint Dark is free. Week figures come from the simulation with the new earn rules ([SIMULATION.md](SIMULATION.md)); Tycoon's own income is left out. A premium pack includes its Spotter tank top. Real-life rewards are created and priced by the user; the starters are suggestions (editable, deletable).

## Simulation

`test/store/economy_simulation_test.dart` replays the real history (127 workouts, April–November 2026) through the same PR, rank, streak and weekly logic the finish screen uses, and adds what is claimed by hand (every done daily task, level checkpoint and finished season's chests). Full report: [SIMULATION.md](SIMULATION.md).

- Mean: 306 credits a week over all 33 weeks; 240 a week over the last 12 (steady state).
- Where they come from: finishing workouts 24%, new tiers 17%, records 11%, season chests 9%, target streaks 9%, daily tasks 8%, weekly target 6%, challenges 4%, divisions 4%, monthly goal 4%, streaks 2%, comebacks and level checkpoints 1% each. Finishing workouts stays the biggest source (the test checks it).
- Season chests started at 100 / 200 / 350 / 600 (19% of all credits): halved.
- Targets: a simple theme in 0.75–2 weeks, a premium pack in 3.5–9, a legendary theme in 8–26, a legendary Spotter in 6–30, a mythic Spotter in 18–60, a mythic theme in 18–50 (6,000: raised from 5,000 to stay the top). The test fails if a price drifts out of those ranges.
- Before claiming: daily tasks were 3/5/8 with a 5 all-three bonus, level-ups paid 15 (50 every 5th) and achievements a flat 25, all at the finish.
- Assumptions: one weekly challenge completed each training week, achievements left out, level from set and record XP only, 80 kg bodyweight for the ranks, weekly target 3, no ego flags.

## Daily tasks

Three tasks a day on Home ("Today's tasks"), each done inside a workout: an easy one, a medium one and a stretch. The same day always gives the same three (`lib/features/store/domain/daily_tasks.dart`). A done task shows a Claim button; claiming pays a little XP and a few credits (`dailyTaskReward` in `rewards.dart`).

| Task | Tier | Reward |
|---|---|---:|
| Warm up before your lifts | easy | 25 XP · 2 |
| Train 2 different body regions | easy | 25 XP · 2 |
| Finish a workout in 75 minutes or less | easy | 25 XP · 2 |
| Log your effort on every working set | medium | 40 XP · 3 |
| Hit the top of your rep range on a lift | medium | 40 XP · 3 |
| Take a set to failure | medium | 40 XP · 3 |
| Set a personal record (the stretch half the days, else a second medium task) | stretch | 60 XP · 5 |

- Measured at the finish of a live workout with 6+ working sets; a past-logged or ego-flagged workout ticks none. Done tasks are kept in settings (`daily_tasks_done`, two weeks) and claimed the same day.
- Each claims once a day (claim key and ledger source `daily:<day>:<task>`, the same id the old automatic payment used, so a task paid before claiming shows as claimed).

## Deal of the day

One item off its price until midnight, at the top of the store (`lib/features/store/domain/deal_of_day.dart`).

- What: a theme, a Spotter piece or a special Spotter that isn't owned and is on sale today (no boosts, shields, bundled tops, rank-locked or out-of-season items).
- How much: 10% to 50% in steps of 5%, big discounts rare. Odds: 10% 27, 15% 21, 20% 16, 25% 12, 30% 9, 35% 6, 40% 4.5, 45% 3, 50% 1.5 (in percent: 50% off about one day in 70). The price is rounded to 5 credits.
- Drawn on the first look each day and kept in settings (`store_deal_of_day`), so buying something else doesn't move it; once bought it shows "Bought today" until the next draw. Never something owned.
- Shown large on the deal card (percent off, time left, the struck-through price), and with its badge, on the item's own card, in the purchase sheet and in a theme's preview. Buying at a deal price checks it is still today's deal (past midnight: "That deal has ended"). The ledger note says "deal of the day, N% off".

## Legendary Spotters

Special Spotters are designed for each of the three characters, not recolored, and add an aura drawn behind and in front. One at a time, worn from the store, on the user's own character (Settings → Spotter):

- **Blob**: redrawn for this, a chibi build (a big round head with the face and headband, a small torso with the lanyard, arms from the shoulders, stubby legs and sneakers) so it dresses like the others: Gilded is a king (crown with a clover, red velvet cape, gold tunic with a clover buckle), Cosmic an astronaut (glass helmet, space suit, gloves and boots), Phoenix a hooded bird costume (flame crest, wings, feathered suit), Tycoon a gentleman (top hat, monocle, tuxedo with a gold bow tie). It stays mint underneath.
- **Robo**: new plating with its details: gold with rivets and a ruby antenna; deep space with a ringed planet antenna; fire with ear fins and flame decals; obsidian with gold trim, a coin antenna and a bow tie. Its LEDs change color too.
- **Coach**: new clothes, his skin and hair stay his: a gold tank with a clover, a galaxy tank with a moon, a flame-hemmed tank, a black waistcoat over a white shirt with a gold bow tie. The skin's clothes take the place of a premium pack's tank; hats, chain, sweatbands and cape still go on top.

![](shots/spotter-skins.png)

Drawn in `lib/features/companion/rig/mascot_skins.dart` (`RigLook` holds each skin's materials). `test/companion/skin_sheet_render_test.dart` writes the sheet above: `SKIN_SHEET=$PWD/docs/store/shots/spotter-skins.png flutter test test/companion/skin_sheet_render_test.dart`.

| Spotter | Look | Perk |
|---|---|---|
| Gilded | Solid gold, trailing sparkles | Lucky: one workout in four finds +10 to +40 credits |
| Cosmic | Deep-space violet, twinkling stars | Stargazer: +10% XP on every workout |
| Phoenix | Wreathed in flame, embers rising | Rebirth: a free streak shield every week while fewer than 2 are held |
| Tycoon | Obsidian and gold, coins in orbit | Tycoon: 1 credit an hour away, up to 8 a day |
| Titan (3,000, only from level 40 and overall Platinum) | Battle-worn armor, dust kicked up | Valor: records and rank-ups pay 50% more credits, +40 XP a record |
| Dragon (mythic, 6,000, level 50 and overall Diamond) | Scales, horns and wings, fire around it | Dragonfire: +20% XP, and the finish reward pays double |
| Celestial (mythic, 7,500, level 75 and overall Champion) | Robes, a halo and divine light | Blessing: +15% XP, double streak bonus XP, daily tasks and challenges +50% XP and credits |

- XP perks apply to live workouts with 6+ working sets, are seeded by the session (the same workout always rolls the same), show on the summary and are stored as their own XP row (`perk:<name>`). XP only: never ranks, credits or streaks.
- The perks pull different levers (credits, XP, streaks) and climb with the price: the gated Titan beats the cheaper ones, the mythic two do the most. Lucky and Valor's credits and Dragonfire's double finish are applied to the workout's ledger rows (`applyPerkCredits`); Phoenix's shield is given on launch or resume (`store_phoenix_week`).
- Tycoon: the app records when it goes to the background and pays on the next launch or resume. It was capped at 8 a day so resting never pays more than training (24 a day would have been up to 168 a week against about 150 from training).

## Level borders

The level ring on Home and Profile sits in a border that changes with the level, like a game's rank frame: Rookie (1), Bronze (5), Iron (10), Silver (15), Gold (20), Jade (25), Platinum (30), Ruby (35), Sapphire (40), Amethyst (45), Diamond (50), Master (60), Grandmaster (75), Legend (100). Each adds ornaments (rivets, crest, laurel, gems, wings, spikes, crown), and the higher ones are animated (shimmer, flames, prism, orbit; still with Reduce Motion). Tap the ring on Profile for every border, locked or unlocked. Defined in `lib/features/gamification/domain/level_borders.dart`.

## Boosts and shields

- **XP boosts** multiply XP only (level). Ranks, credits and streaks never read XP. One at a time; the store and Profile show what's left ("2 workouts left", "5 h 20 min left"). A workout-count boost uses one workout per workout with 6+ working sets. Live workouts only (not past-logged).
- **Streak shields.** The day streak allows 2 rest days in a row. A held shield covers the day that would end it, and a second one the day after. Shields are spent automatically at launch, on resume and at midnight, and only when that saves the streak (never on a streak that's already lost, never for a day that ended before the shield was bought). Home shows a notice naming the day covered until dismissed. Hold at most 2.

## Store UI

- Entry: the credits chip on Home (top right) and the Store card on Profile. No sixth tab.
- Store: one category at a time from the drawn tiles on top, which scroll away with the page (For you, Spotters, Gear, Themes, App icon, Profile, Boosts, My rewards; `Routes.storeAt` opens one). For you: balance (counts up), How to earn, Wallet, the deal of the day, what the balance is enough for now, and the big ones to save for. Elsewhere the balance is in the app bar. A price's button fills up as the balance gets near it; gear is shown close up where it is worn; themes open the live preview; covers and borders stand still in lists, each drawn once and kept as a picture (`_StillPainter` in `cosmetic_art.dart`: their glows redrawn every frame made the page stutter), and move where one is seen on its own; the inventory uses the same cards (`item_cards.dart`).
- Purchase: confirm sheet (price, balance, after) → coins fly into the item, the theme's celebration plays → Equip now / Wear it now / Later (or "Enjoy it!" for a reward).
- Theme preview: for a legendary theme, a slider walks its gradient (first set → last set, midnight → midnight, day 1 → 60 days). The real Home (with the theme's tab bar) and the real logger on a demo workout in an in-memory database, drawn in the theme. Leaving gives the equipped theme back.
- After a workout that earned credits: a credits step last, the total counting up, then each line.
- Wallet: every ledger row, filter All / Earned / Spent / Reversed.
- Settings → Appearance: owned themes, tap to switch.
- Locked items show what they need ("Lv 40 · Platinum"); a free unlock shows FREE UNLOCK and a Claim button once met. Mythic items wear a mythic badge and sheen.
- App icon section of the store: four choices for the icon on the phone's Home Screen (`StoreCatalog.appIcons`, `app_icon.dart`): **Rank plate** (free, the default), **Your bar** (1200), **Rank dumbbell** (1600) and **Spotter** (free, no rank, never changes). The first three follow the overall rank. See [DECISIONS.md](../DECISIONS.md#the-app-icon-follows-the-rank).
- Profile section of the store: titles, profile covers and special borders (some free at a level and rank, the mythic ones the priciest), worn from My Card. See [REWARDS.md](REWARDS.md).

## Backup and migration

- Schema v15 adds `credit_ledger`, `owned_items`, `xp_boosts`, `streak_shields`, `real_rewards`, `reward_redemptions`. The automatic pre-migration backup is written before the upgrade (`v15-from-vN`). Covered by `test/data/migration_test.dart` (v14 → v15 and v1 → v15).
- Schema v16 adds `reward_claims` and `inventory_items` (empty; rewards paid before claiming existed read as claimed from the ledger). Covered by the v15 → v16 migration test.
- The JSON export has a `store` section: balance, ledger, owned items, equipped theme and cosmetics, weekly target, boosts, shields, rewards, redemptions, reward claims, inventory, the profile look and the done daily tasks.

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
| Daily tasks: Home, the credits step, ticked off | ![](shots/daily-1-home-tasks.png) ![](shots/daily-2-credits-step.png) ![](shots/daily-3-home-ticked.png) |
| Deal of the day: store card, preview, purchase, bought | ![](shots/deal-1-store.png) ![](shots/deal-2-preview.png) ![](shots/deal-3-confirm.png) ![](shots/deal-4-bought.png) |
| Legendary themes and Spotters | ![](shots/legendary-6-store-legendary-themes.png) ![](shots/legendary-7-store-spotters.png) ![](shots/legendary-8-store-spotters-2.png) |
| Legendary preview | ![](shots/legendary-9-preview-aurora-start.png) ![](shots/legendary-10-preview-aurora-end.png) |
| Buying a Spotter | ![](shots/legendary-11-buy-phoenix.png) ![](shots/legendary-12-phoenix-unlocked.png) ![](shots/legendary-13-phoenix-worn.png) |
| Aurora during a workout | ![](shots/legendary-14-home-aurora-phoenix.png) ![](shots/legendary-15-logger-aurora-start.png) ![](shots/legendary-16-logger-aurora-later.png) |
| Entries | ![](shots/home-credits-chip.png) ![](shots/profile-store-entry.png) ![](shots/settings-appearance.png) |

## Spotter gear (pieces)

Gear is gym and health kit. **Every piece has a body spot of its own**: head, ears, neck, shoulder, wrists, left hand,
right hand, waist, knees, feet. No piece covers another, so you can wear all of them at once. Each one is drawn for
Blob, Robo and Coach separately (`MascotPainter._wear`, `_wearOnArms`), and store previews show your picked character.
Store cards show each piece on its own.

**With a special Spotter on**, gear and pack tops stay worn but are not drawn, so the skin's design is never covered. Gear
bonuses still count.

Each piece gives a small bonus (`StoreCatalog.gear`). Together they are capped at **+6% XP and +6 credits a workout**
(`GearBonus`), well under any special Spotter's perk. They pay on the same terms as perks: live workouts with enough sets.

| Piece | Spot | Bonus | How to get it |
|---|---|---|---|
| Classic headband (white terry) | head | +1% XP | 150 |
| Earbuds | ears | +1 credit | 220 |
| Gold medal | neck | +2% XP | free unlock: level 25 + overall Gold |
| Gym towel | shoulder | +1% XP | 140 |
| Sweatbands | wrists | +1% XP | 120 |
| Protein shaker | left hand | +2 credits | 200 |
| **Golden dumbbell** (mythic, glowing) | right hand | +3% XP, +2 credits | 3000, level 50 + overall Diamond |
| Lifting belt | waist | +2 credits | 350 |
| Knee sleeves | knees | +1% XP | 260 |
| Running shoes | feet | +1 credit | 300 |
| Pack tanks | top | +1% XP or +1 credit | with their theme |

**Retired pieces**: the cap, Santa hat, beanie, gold chain, champion cape and storm crown covered each other and the
skins. Owners get their price back once, as a "Refund" in the wallet (`StoreRepository.refundRetiredGear`).

Tap Spotter on Home to open its sheet. It has the character, the special Spotter and the gear (owned ones, one tap to
switch), what they add, and the Spotter settings.

## Olympian Spotter

Free, and the hardest to earn: **level 60 with an overall Olympian rank**. Its store card says FREE UNLOCK until it is claimed. It wears a laurel, a white chiton and a royal-blue
cape, with lightning around it. Its perk, **Thunder**, gives +15% XP, and records and rank-ups pay 50% more credits.

## Gated, sold for credits

| Item | Price | Needs |
|---|---|---|
| Inferno theme | 2500 | level 10 + overall Silver |
| Chroma Shift theme | 2500 | level 20 + overall Gold |
| Heavy Hitter title | 1200 | level 20 + overall Gold |
| Solaris border | 1500 | level 25 + overall Gold |
| Galaxy cover | 1600 | level 30 + overall Platinum |

Gated items never come up as the deal of the day. The deal is drawn once a day, seeded by the date, from unowned themes,
pieces and special Spotters that are for sale today.
