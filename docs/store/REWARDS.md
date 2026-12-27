# Rewards to claim, the inventory, seasons and My Card

Rewards that used to pay by themselves at the end of a workout are now claimed by hand: daily tasks, weekly challenges, achievements and level checkpoints, plus the new season chests. Nothing expires once reached (except a daily task, claimed the same day), so someone who used the app before credits existed can claim everything they earned.

Rules: `lib/features/store/domain/rewards.dart` and `seasons.dart`. Storage: `lib/features/store/data/claims_repository.dart`. Screens: `progression_screens.dart`, `my_card_screen.dart`, `reward_widgets.dart`.

## Claiming

- `reward_claims` (schema v16): one row per claimed key, written in the same transaction as what it pays. A second claim is refused.
- A claim pays XP (an `xp_events` row, reason `claim:<key>`), credits (a ledger row, source the key), items into the inventory and unlocks into owned items.
- Keys: `daily:<day>:<task>`, `quest:<id>`, `achievement:<key>`, `level:<n>`, `season:<yyyy-q>:<chest>`.
- Paid the old way: a daily task, challenge (`challenge:<id>`) or achievement already in the ledger reads as claimed. An achievement paid the old flat 25 and a level paid by the old level-up rule top up to the new amount under `<key>:topup`.
- Profile's Rewards tile shows a badge with how many rewards wait; the Inventory tile only notes how many items are held (no badge: they are not a to-do).

## Daily tasks and weekly challenges

| | Reward |
|---|---|
| Daily task: easy / medium / stretch | 25 XP · 2 / 40 XP · 3 / 60 XP · 5 |
| Weekly challenge: easy / medium / hard | 200 XP · 10 / 350 XP · 15 / 600 XP · 25 |

A challenge's difficulty comes from its kind and target (`questDifficulty`). Home shows the difficulty, the reward and the days left; done shows a Claim button. No more all-three bonus.

## Achievements

Tap an achievement on Profile: its details show rarity, the credits and a Claim button. Credits depend on how hard it is: bronze / silver / gold steps 25 / 60 / 150, a lift tier 10 + 15 × tier, the overall tier 25 + 30 × tier, regions 40 / 80, muscles ranked 50 / 120, a big day 50, VO2 gains 50 / 120, hybrid athlete 200, the firsts 15.

## Level checkpoints

Every 5 levels to 100, claimed on Profile (Level rewards, or all at once). They differ:

| Checkpoint | Reward |
|---|---|
| 5, 20, 35, … | Credits, `25 + 2 × level` |
| 10, 40, 55, … | A ×2 XP boost (×3 from level 60) |
| 15, 30, 45, … | Credits `10 + level` and a ×1.5 boost (and a shield from 30) |
| Every 25 | Credits `100 + 2 × level`, a ×2 boost from 50, a shield every 50, a title at 25, 50, 75 and 100 |
| Every 5 after 100 | The same big one each time: 400 credits, a ×3 XP boost and a streak shield |

The sheet shows the whole track to 100 (and the repeat after it); past 100 it runs to four checkpoints ahead.

## Streak bonus XP

A live workout with 6+ working sets on a 2+ day streak adds `min(300, 20 + 3 × streak days)` XP, once a day (the first such workout). The summary's XP line shows it. The Celestial Spotter doubles it.

## The inventory

Profile → Inventory. On top the lifter's Spotter with everything it has on, before the equipped cover, and what the outfit gives. Below, one category at a time, with how much is owned: Boosts (boosts and shields from rewards, rarest first; tap to use), Spotters, Gear, Themes, Titles, Covers, Borders. It opens at the first one with something in it; an empty one leads to its part of the store. A boost starts when used (one at a time); a shield joins the held ones (at most 2). The ×3 XP boost is a reward only, never sold.

## Seasons

The year has four seasons: Frost (January–March), Bloom (April–June), Blaze (July–September), Harvest (October–December). Progress is the days trained in the season (lifting or imported cardio, each day once). Each season has its colours and emblem (Frost's snowflake, Bloom's flower, Blaze's sun, Harvest's leaf; `season_palette.dart`). Profile's card shows the dates, days left and the chest track with a thumb at the days trained. Profile → Season: a ring of days against the 50, days left and when chests open, the track, each chest drawn in its metal (bronze, silver, gold, diamond) with its rewards and how far there is to go, each month's training days, and past seasons since the first workout. A chest ready to open glows and bobs.

| Chest | Days | Reward |
|---|---:|---|
| Bronze | 12 | 50 credits · ×1.5 boost |
| Silver | 25 | 100 credits · ×2 boost |
| Gold | 38 | 175 credits · a shield · ×2 boost |
| Diamond | 50 | 300 credits · ×3 boost · the season's title ("Frost 2026 Champion") |

Chests open when the season ends ("Claim in N days") and can be claimed any time after.

## Free and mythic unlocks

Some store items need a level and an overall rank. Free ones are claimed for nothing once met; mythic ones are the priciest and need both too.

| Item | Needs | Price |
|---|---|---:|
| Steel Champion theme | Level 30 · Platinum | free |
| Apex theme | Level 50 · Diamond | free |
| Eclipse theme (mythic) | Level 40 · Platinum | 6,000 |
| Celestial theme (mythic) | Level 60 · Diamond | 6,000 |
| Titan Spotter | Level 40 · Platinum | 3,000 |
| Dragon Spotter (mythic) | Level 50 · Diamond | 6,000 |
| Celestial Spotter (mythic) | Level 75 · Champion | 7,500 |
| Diamond Will title | Level 30 · Diamond | free |
| Titan of Iron title (mythic) | Level 40 · Champion | 4,000 |
| Olympus cover | Level 50 · Diamond | free |
| Eclipse cover (mythic) | Level 40 · Platinum | 4,000 |
| Laurel border | Level 30 · Gold | free |
| Champion border | Level 60 · Champion | free |
| Void border (mythic) | Level 50 · Diamond | 4,500 |

Paid titles 100–1,500, covers 250–1,600, borders 700–2,500. Locked items never show as the deal of the day.

## Mythic themes

A mythic theme has a living effect drawn over the whole app (`lib/core/ui/mythic_effects.dart`, about 30 frames a second, still under Reduce Motion, touches pass through), shown in miniature on its store card and named in its preview:

- **Eclipse**: a corona of light turning around the screen's edge, a diamond-ring flare running along it, embers rising.
- **Celestial**: a twinkling starfield with glints, shooting stars, gold rays and aura from above, a gold edge breathing.

## My Card

Profile header → My Card: a card with a cover, the photo (picked from the gallery, copied into the app's documents) in the chosen border, the name, the title, and the streak, level and rank. Pick the title, border and cover from what is owned; Share saves it as an image.

## The ladder

Tap the rank on Home to open the overall ladder.

## Screenshots

From `integration_test/rewards_v2_shots_test.dart` (iPhone 17 Pro simulator):

| | |
|---|---|
| Profile | ![](shots/v2-profile-hub.png) ![](shots/v2-profile-season-card.png) |
| Season | ![](shots/v2-season-1-top.png) ![](shots/v2-season-2-chests.png) ![](shots/v2-season-3-calendar.png) |
| Level track | ![](shots/v2-level-track-start.png) ![](shots/v2-level-track-end.png) |
| Mythic themes | ![](shots/v2-store-mythic-themes.png) ![](shots/v2-preview-eclipse.png) ![](shots/v2-preview-celestial.png) |
| Mythic effect, worn | ![](shots/v2-worn-eclipse-home.png) ![](shots/v2-worn-eclipse-profile.png) ![](shots/v2-worn-celestial-home.png) ![](shots/v2-worn-celestial-profile.png) |
| Store, My Card | ![](shots/v2-store-spotters.png) ![](shots/v2-store-spotters-2.png) ![](shots/v2-my-card-title-picker.png) |
