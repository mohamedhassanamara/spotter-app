# Review: the app as it is today

Looked at as a stranger would: a fresh install, then the same app with a year of training in it. Pictures are in [before/](before/).

## What this app is about

**Spotter tells you what to lift today, stops you from lifting too much too soon, and shows on your own body how strong you have become.**

It takes several screens to work that out today. It should take one.

## The five things that make it feel like a prototype

1. **It opens on what it doesn't know.** A new user's first Home is a question-mark badge, "Level 1", four sentences about missing Apple Health data, and a recovery list. The one useful thing, *start a workout*, is below the fold. ([e1-home-empty](before/e1-home-empty.jpg))
2. **Every thing has the same weight.** Rank, readiness, a list of muscles, a quest, a shop deal: each is the same dark rounded box with a tiny grey capital label. Nothing says "look here first". One neon green is the button, the link, the switch, the muscle, the mascot and the good news, so it means nothing. ([01-home](before/01-home.jpg))
3. **It speaks its own language.** RR, e1RM, DS, MYO, "Calibration", "Engine", "all sets to failure", "neutral readiness", "13 sets not completed will be dropped". People who built it know what these are.
4. **The logger is a spreadsheet.** To lift one set you see a rest row, a rank row, a target row, a prescription, column titles, three warm-ups, three sets, plates and a mascot bubble. The number you need between two heavy sets is 20 points tall and grey. ([20-logger](before/20-logger.jpg))
5. **It is someone else's app.** The routines are one person's programme, the pictures come from three sources (white photo squares, green vectors, line icons), and the badges look borrowed from a shooter. Rank progress is a screen with one small box on it and 70% nothing. ([34-rank-sequence](before/34-rank-sequence.jpg))

## Cut, merge, hide, simplify

| Today | Decision |
|---|---|
| Five tabs, one of them Cardio full of "Not in Health yet" | Four: **Today, Train, Progress, You**. Cardio lives in Progress and shows up when there is something in it |
| Home: rank, level, readiness, nutrition, recovery, quests, deals, season, ego meter | Today: the workout, one sentence from Spotter, the week, your rank. The rest is one tap away |
| Store, season, inventory, card, credits visible on day one | They arrive after the third finished workout, with a short introduction. The rules behind them are unchanged |
| Ego meter always there | Only while there is something to say |
| Progress: Body / Ranks / Lifts / History, plus three modes, a legend and What-if | The body is the screen. Two ways to look at it (rank, recovery); lifts and history below it |
| Finish: sheet → calculating → summary → rank progress → level → streak → achievements | One finish: the body lights up, then what changed. Rank only if a rank moved. Three screens at most |
| Logger rows for rest, rank, prescription, note on every exercise | One quiet line per exercise that opens on tap |
| "How to log?", labs, debug menu, data-source settings | Out of the beta |
| Bodyweight, Health and streak questions at first launch | Unit, bodyweight, days per week, a plan. Nothing about a streak you had elsewhere |

A new user meets: a plan, a workout, a rank. In that order.

## What is already good, and must survive

- **The suggestions.** They explain themselves, hold back when they should and never invent certainty. This is the reason to use the app.
- **The honesty.** Rank protection, "that was a big jump", no reward for reckless weight.
- **Typing a set.** The keypad, carrying values forward, undo, surviving a killed app.
- **Spotter himself.** People will remember him. He needs a better stage and fewer words.
- **Recovery per muscle**, and the way it feeds the suggestion.
- **Restraint in motion.** Nothing blocks a tap; Reduce Motion is respected everywhere.
- **The foundations**: tested migrations, automatic backups and more than 1,100 tests.
