# Celebration art: audit

What each animation looked like before this pass, from its code and its recording (contact sheets, frame by frame). Nothing here used a shader, Lottie or
Rive. Recordings are in [`videos/before/`](videos/before).

| # | Animation | Recording | What looks cheap | What should replace it |
|---|---|---|---|---|
| 1 | Streak fire, big | [art-streak](videos/before/art-streak.mp4) | Five smooth teardrops that sway. Hard edges, no light on anything around it. Never ignites: it is already burning when the page opens. Repeats every second with a visible seam, sparks teleport. The number changes on its own, the fire does not react | One of the three flames in the Animation lab: ignites, flares on the frame the number ticks, no repeat, lights the week card. Grows at 7, 30, 100, 200 and 365 days |
| 2 | Streak fire, small (Home) | [home-scroll](videos/before/home-scroll.mp4) | A still Material icon | The same flame at 32 pt |
| 3 | Calendar stamp | [art-streak](videos/before/art-streak.mp4) | Good timing (lands at 975 ms) but no weight: no squash, dust or push on the card | Squash on impact, a puff from the particle pool, the card gives way 2 pt, haptic on the same frame |
| 4 | Rank-up | [art-rank-up](videos/before/art-rank-up.mp4) | Flash, one thin ring, short rays and equal white dots without gravity. Same strength for a division and a tier. The burst has a fixed center that can miss the badge. After 1.2 s nothing moves | Shader shockwave and energy behind the unchanged badge, sparks in the tier's colors, badge shine; full screen only for a new tier |
| 5 | Level-up | [art-level-up-pr-achievement](videos/before/art-level-up-pr-achievement.mp4) | Only a pill in the summary, no haptic, appears while the XP is still counting | The XP bar fills to the end, breaks into sparks, the level number turns over |
| 6 | Personal record | [art-after-workout](videos/before/art-after-workout.mp4) | A tile with a shine sweep; in the logger the same burst as any set | Medium level: medal, flash and sparks from the set itself |
| 7 | Confetti | [art-after-workout](videos/before/art-after-workout.mp4) | 600 ms, an even fan, everything dies at once, almost no gravity | The pooled particles: mixed sizes, tumbling, drag, slow fall. Already in the lab |
| 8 | Credits after a workout | [art-credits](videos/before/art-credits.mp4) | The burst comes before the count ends and is centered on the text instead of the coin; the rest is a still black page | Coins fly into the balance and the number rolls with each one |
| 9 | Purchase | [art-purchase](videos/before/art-purchase.mp4) | Nine identical flat coins fall from the top, thin ring; the haptic fires before the dialog is there; buttons wait 1.5 s | Coins leave your balance and hit the item, the item takes the light, haptic on the hit |
| 10 | Task and weekly claim | [art-claim](videos/before/art-claim.mp4), [art-claims](videos/before/art-claims.mp4) | A generic sheet; the burst plays while the sheet is still rising, so most of it is lost | The reward jumps from the button to the credits chip; a chest that opens for the big ones |
| 11 | Achievements | [art-after-workout](videos/before/art-after-workout.mp4) | Appear together, still | One after the other, struck like a medal, shine once |
| 12 | Engine orb | [art-engine-orb](videos/before/art-engine-orb.mp4) | Flame and Blaze are flat teardrops that hardly move; Inferno and Nova jump at the end of the 4 s loop | Shader orb: flowing noise, bright core, no seam |
| 13 | Engine rank-up | [art-engine-rank-up](videos/before/art-engine-rank-up.mp4) | A dot on black for a full second, then a ring; no particles; haptic 336 ms before the burst; cannot be skipped until 3.6 s | Under 3 s, skippable: the old orb collapses into the new one with a shockwave, haptic on the frame |
| 14 | Mascot | [art-mascot](videos/before/art-mascot.mp4) | The best art here. Its confetti and Zzz jump at the loop, hops have no squash | Keep the character. Fix the loops, squash and stretch |
| 15 | Loaders | seen in all clips | Shimmers out of step; "Calculating your results" is a spinner for 1.8 s | One shared shimmer; go straight to the result |
| 16 | Empty states | from the code | Gray icon chips, three different implementations | One piece, with Spotter |

Rank badge designs stay as they are.

## Techniques now in the app

- **Fragment shader** `shaders/flame.frag`: flames A and B. Shape, heat, glow and flat tones come from one distance field that flowing noise bends. Time never wraps, so there is no loop to notice.
- **Lottie**: flame C. The file repeats every 1.1 s; the app varies its pace and lean, but the shapes themselves do come back. Source and licence: [LICENSES.md](../../LICENSES.md).
- **Particles** `lib/core/ui/particles.dart`: one pool, drawn in a single call, with size, spin, gravity, drag, turbulence and fade. Embers, sparks and confetti all use it.

See them in Settings → Debug → Animation lab (in a profile build: Settings → Animation lab).
