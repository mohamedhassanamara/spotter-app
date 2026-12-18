import Motion from "@/components/Motion";
import HeroStage from "@/components/HeroStage";
import { RankBadge } from "@/components/RankBadge";
import PhoneStory from "@/components/PhoneStory";
import EgoMeter from "@/components/EgoMeter";
import ThemeRing from "@/components/ThemeRing";
import SpotterPicker from "@/components/SpotterPicker";
import { AndroidLogo, AppleLogo, Lines, StoreBadges } from "@/components/ui";
import { TIERS } from "@/lib/tiers";
import { asset, shot } from "@/lib/asset";

const MARQUEE = [
  "Suggested sets",
  "Ego Meter",
  "9 rank tiers",
  "Muscle body map",
  "Engine rank",
  "Daily tasks",
  "Seasons & chests",
  "Plate math",
  "Your own Spotter",
  "15 themes",
  "Gear & perks",
  "iPhone & Android",
];

const FAQ = [
  {
    q: "Which phones will Spotter run on?",
    a: "iPhone and Android. Spotter is built with Flutter, so both get the same coach, ranks, Ego Meter, Spotter and store. Apple Watch and Live Activities are extras on iPhone.",
  },
  {
    q: "Does it cost money? Are there in-app purchases?",
    a: "Nothing in the store is sold for real money. Every theme, Spotter, gear piece and boost is bought with credits you earn by training.",
  },
  {
    q: "Do I need an account?",
    a: "No. Your workouts, history and health data live on your phone. You can export everything as JSON or CSV whenever you like.",
  },
  {
    q: "Can I import my old workouts?",
    a: "Yes. Import your history from a Liftoff CSV export, and cardio sessions from your phone's health app. Past workouts also give you a starting grant of credits.",
  },
  {
    q: "What happens if I lift with my ego?",
    a: "Going heavier than suggested and missing your rep range by more than one rep is an ego set. Ego sets fill the Ego Meter: less XP, no deal of the day, locked looks. Clean workouts drain it. Going heavier and still hitting your range? That's real gains: bonus XP.",
  },
  {
    q: "When does it launch?",
    a: "Soon. We're putting the last plates on the bar for the App Store and Google Play.",
  },
];

export default function Home() {
  return (
    <>
      <Motion />
      <div className="bg" aria-hidden>
        <div className="orb a" />
        <div className="orb b" />
        <div className="orb c" />
      </div>

      <nav className="nav">
        <a className="brand" href="#top">
          <img src={asset("/icon.png")} alt="" />
          Spotter
        </a>
        <div className="links">
          <a href="#coach">Coach</a>
          <a href="#ego">Ego Meter</a>
          <a href="#ranks">Ranks</a>
          <a href="#spotter">Your Spotter</a>
          <a href="#store">Store</a>
          <a href="#faq">FAQ</a>
        </div>
        <a className="pill" href="#soon">
          <span className="dot" />
          iOS &amp; Android · Soon
        </a>
      </nav>

      {/* HERO */}
      <header className="hero" id="top">
        <div className="wrap">
          <div>
            <span className="eyebrow" data-reveal>
              Strength training, gamified
            </span>
            <Lines as="h1" lines={["Lift honest.", <span className="grad" key="g">Rank up.</span>]} />
            <p className="lead" data-reveal>
              Spotter is the training partner that tells you exactly what to lift today, punishes ego lifting, and turns every honest rep into ranks,
              XP, streaks and credits for a store full of looks.
            </p>
            <div data-reveal>
              <StoreBadges />
            </div>
            <div className="platforms" data-reveal>
              <span>
                <AppleLogo />
                iPhone
              </span>
              <span>
                <AndroidLogo />
                Android
              </span>
              <span>
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                  <rect x="4" y="11" width="16" height="10" rx="2" />
                  <path d="M8 11V7a4 4 0 0 1 8 0v4" />
                </svg>
                On-device, no account
              </span>
            </div>
          </div>
          <div className="hero-canvas">
            <HeroStage />
            <div className="chip c1">
              <span className="ic">✦</span>
              <span>
                <b>+110 XP</b> workout done
              </span>
            </div>
            <div className="chip c2">
              <span className="ic">🔥</span>
              <span>
                <b>177-day</b> streak
              </span>
            </div>
            <div className="chip c3">
              <span className="ic">⚑</span>
              <span>Ego set flagged</span>
            </div>
            <div className="chip c4">
              <span className="ic">
                <RankBadge tier={4} division={1} uid="chip" />
              </span>
              <span>
                <b>Platinum 1</b> reached
              </span>
            </div>
          </div>
        </div>
        <div className="scroll-cue" aria-hidden>
          <i />
          Scroll
        </div>
        <div className="marquee" aria-hidden>
          <div className="track">
            {[...MARQUEE, ...MARQUEE].map((m, i) => (
              <span key={i}>{m}</span>
            ))}
          </div>
        </div>
      </header>

      {/* COACH — pinned phone story */}
      <PhoneStory />

      {/* EGO */}
      <section className="ego" id="ego">
        <div className="wrap split">
          <div>
            <span className="eyebrow" style={{ color: "var(--red)" }} data-reveal>
              Anti-ego lifting
            </span>
            <Lines lines={["A spotter that", <span key="r">says <span className="grad-red">no.</span></span>]} />
            <p className="lead" data-reveal>
              Went heavier than suggested and fell more than a rep short of your range? That&apos;s an ego set. Ego sets fill the Ego Meter, and the
              penalties climb. Clean workouts drain it back down.
            </p>
            <EgoMeter />
            <div className="tags" data-reveal>
              <span className="tag g">✓ Clean workout: −1 on the meter</span>
              <span className="tag p">↑ Heavier and in range: bonus XP</span>
              <span className="tag r">⚑ Ego sets never rank</span>
            </div>
          </div>
          <div className="ego-phones">
            <div className="phone sm p2" data-parallax="40">
              <img decoding="async" src={shot("ego-rules")} alt="Ego Meter rules sheet" loading="lazy" />
            </div>
            <div className="phone p1" data-reveal>
              <img decoding="async" src={shot("ego-home")} alt="Home showing the Ego Meter at Marked" loading="lazy" />
            </div>
            <div className="phone sm p3" data-parallax="80">
              <img decoding="async" src={shot("ego-summary")} alt="Summary showing ego sets and clean workouts" loading="lazy" />
            </div>
          </div>
        </div>
      </section>

      {/* RANKS */}
      <section className="ranks" id="ranks">
        <div className="wrap">
          <div className="head center">
            <span className="eyebrow" data-reveal>
              Ranks
            </span>
            <Lines lines={[<span key="a">From Iron to <span className="grad">Immortal.</span></span>]} />
            <p className="lead" data-reveal>
              Every lift, every muscle and your overall strength carry a rank. Nine tiers, three divisions each, rank rating that moves with every
              honest set, and a rank-up worth chasing.
            </p>
          </div>
        </div>
        <div className="wrap">
          <ol className="ladder">
            {TIERS.map((t, i) => (
              <li key={t.name} data-reveal style={{ ["--i" as string]: i }}>
                <div className="lb">
                  <RankBadge tier={i} division={i === 8 ? 0 : 3} uid={`l${i}`} title={`${t.name} badge`} />
                </div>
                <b style={{ color: t.a }}>{t.name}</b>
                <span>{i === 8 ? "Apex" : "I · II · III"}</span>
              </li>
            ))}
          </ol>
          <div className="divs-demo" data-reveal>
            <div className="divs-copy">
              <h3>Climb the divisions</h3>
              <p>Each tier has three divisions. The badge grows with you: an inlay and studs at II, a glowing edge and crest at III.</p>
            </div>
            <div className="divs-row">
              {[1, 2, 3].map((d) => (
                <figure key={d}>
                  <RankBadge tier={3} division={d} uid={`d${d}`} title={`Gold ${"I".repeat(d)} badge`} />
                  <figcaption>Gold {"I".repeat(d)}</figcaption>
                </figure>
              ))}
            </div>
          </div>
          <div className="bento" style={{ marginTop: 90 }}>
            <div className="card span2 crop" data-reveal>
              <h3>Rank up, in four beats</h3>
              <p>Charge, flash, landing, shine. With haptics you can feel.</p>
              <div className="shot">
                <img decoding="async" src={shot("rankup")} alt="Rank up to Platinum 1" loading="lazy" />
              </div>
            </div>
            <div className="card span2 crop" data-reveal>
              <h3>Your rank, over time</h3>
              <p>A glowing line that takes the color of every tier it crosses.</p>
              <div className="shot">
                <img decoding="async" src={shot("ranks")} alt="Overall rank and rank evolution chart" loading="lazy" />
              </div>
            </div>
            <div className="card span2 crop" data-reveal>
              <h3>Per lift, per muscle</h3>
              <p>See every lift&apos;s rank and what it takes to reach the next.</p>
              <div className="shot">
                <img decoding="async" src={shot("ex-rank")} alt="Exercise rank tab" loading="lazy" />
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* PROGRESS */}
      <section id="progress">
        <div className="wrap">
          <div className="head">
            <span className="eyebrow" style={{ color: "var(--sky)" }} data-reveal>
              Progress
            </span>
            <Lines lines={["See yourself", "getting stronger."]} />
          </div>
          <div className="bento">
            <div className="card span3 crop" data-reveal>
              <h3>Your body, ranked</h3>
              <p>A muscle map that lights up by rank, recovery or weekly volume. Find the weak spot in one look.</p>
              <div className="shot">
                <img decoding="async" src={shot("body")} alt="Body map colored by muscle rank" loading="lazy" />
              </div>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>Volume vs. your normal</h3>
              <p>Under-trained, on track or above: last 7 days against your 4-week average.</p>
              <div className="shot">
                <img decoding="async" src={shot("volume")} alt="Body map colored by weekly volume" loading="lazy" />
              </div>
            </div>
            <div className="card span2" data-reveal>
              <div className="k" style={{ color: "var(--mint)" }} data-count="2355">
                2,355
              </div>
              <h3 style={{ marginTop: 14 }}>Exercises</h3>
              <p>A searchable library with muscles, equipment and demos. Routines and programs on top.</p>
            </div>
            <div className="card span2" data-reveal>
              <div className="k" style={{ color: "var(--xp)" }} data-count="14" data-suffix="-day">
                14-day
              </div>
              <h3 style={{ marginTop: 14 }}>Readiness baseline</h3>
              <p>HRV, resting heart rate and sleep set today&apos;s readiness, and today&apos;s suggestions follow it.</p>
            </div>
            <div className="card span2" data-reveal>
              <div className="k" style={{ color: "var(--gold)" }}>
                e1RM
              </div>
              <h3 style={{ marginTop: 14 }}>Every lift, charted</h3>
              <p>Estimated 1-rep max, records and history per exercise, with sparklines that draw themselves.</p>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>Train, your way</h3>
              <p>Routines, programs, an empty workout, or log one you forgot to track.</p>
              <div className="shot">
                <img decoding="async" src={shot("train")} alt="Train tab with routines" loading="lazy" />
              </div>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>Lifts that keep climbing</h3>
              <p>Every exercise with its e1RM trend, sessions and last time trained.</p>
              <div className="shot">
                <img decoding="async" src={shot("lifts")} alt="Lifts list with e1RM trends" loading="lazy" />
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* ENGINE */}
      <section className="engine" id="engine">
        <div className="wrap split">
          <div className="media duo">
            <div className="phone sm" data-parallax="50">
              <img decoding="async" src={shot("engine-forms")} alt="Engine forms gallery" loading="lazy" />
            </div>
            <div className="phone sm" style={{ marginTop: 80, ["--glow" as string]: "rgba(255,93,60,.45)" }} data-parallax="-30">
              <img decoding="async" src={shot("engine-rankup")} alt="Engine rank-up to Inferno III" loading="lazy" />
            </div>
          </div>
          <div>
            <span className="eyebrow" style={{ color: "var(--orange)" }} data-reveal>
              Cardio · Engine rank
            </span>
            <Lines lines={["Your heart", <span key="e" className="grad-gold">has a rank too.</span>]} />
            <p className="lead" data-reveal>
              Your VO2 max becomes your Engine: seven forms from Spark to Supernova, by percentile for your age and sex. Import cardio from your
              health app and every session gets zones, drift, recovery and a score.
            </p>
            <div className="forms" data-reveal>
              {[
                ["Spark", "#fff4d0", "#c9b88a"],
                ["Ember", "#ffd0a0", "#d0502a"],
                ["Flame", "#ffe0a0", "#e08a20"],
                ["Blaze", "#fff0b0", "#f0a020"],
                ["Inferno", "#ffb0a0", "#e0302a"],
                ["Nova", "#e0f4ff", "#3a9aff"],
                ["Supernova", "#f4e8ff", "#9a5aff"],
              ].map(([n, c1, c2], i) => (
                <div className="form" key={n} style={{ ["--c1" as string]: c1, ["--c2" as string]: c2, ["--i" as string]: i }}>
                  <i />
                  <b>{n}</b>
                </div>
              ))}
            </div>
            <div className="tags" data-reveal>
              <span className="tag y">Heart-rate zones</span>
              <span className="tag g">Zone 2 hours</span>
              <span className="tag p">Hybrid Athlete</span>
            </div>
          </div>
        </div>
      </section>

      {/* SPOTTER */}
      <section className="spotter" id="spotter">
        <div className="wrap">
          <div className="split" style={{ alignItems: "end" }}>
            <div>
              <span className="eyebrow" style={{ color: "var(--gold)" }} data-reveal>
                Your Spotter
              </span>
              <Lines lines={["A buddy with", "a wardrobe."]} />
              <p className="lead" data-reveal>
                Pick Blob, Robo or Coach. It lives on your home screen and in the logger, reacts to every set and cheers your PRs. Dress it in special
                Spotters with real perks. Hover a card to hype it up.
              </p>
            </div>
            <div data-reveal>
              <div className="bubble">&ldquo;Streak: 177. You&apos;re on fire. Literally, look at it.&rdquo;</div>
              <div className="moods">
                <span className="tag g">Quiet</span>
                <span className="tag p">Normal</span>
                <span className="tag y">Chatty</span>
                <span className="tag g">🎧 Speaks in your headphones</span>
              </div>
            </div>
          </div>
          <SpotterPicker />
          <div className="bento" style={{ marginTop: 22 }}>
            <div className="card span4" data-reveal>
              <h3>Mythic Spotters, earned not bought</h3>
              <p>
                Titan (level 40, Platinum), Olympian (level 60, Olympian, never sold), Dragon (+20% XP, double finish reward) and Celestial (+15% XP,
                double streak XP). The rarest need a level and an overall rank.
              </p>
              <div className="tags">
                <span className="tag y">Titan · 3,000</span>
                <span className="tag g">Olympian · earned</span>
                <span className="tag r">Dragon · 6,000</span>
                <span className="tag p">Celestial · 7,500</span>
              </div>
            </div>
            <div className="card span2" data-reveal>
              <h3>Gear for every spot</h3>
              <p>Wear it all at once, each piece a small bonus (up to +6% XP and +6 credits a workout).</p>
              <div className="gear">
                {["🎽 Headband", "🎧 Earbuds", "🏅 Gold medal", "🧺 Towel", "💪 Sweatbands", "🥤 Shaker", "🥋 Belt", "🦵 Knee sleeves", "👟 Shoes"].map((g) => (
                  <span key={g}>{g}</span>
                ))}
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* THEMES — pinned 3D ring */}
      <ThemeRing />

      {/* STORE */}
      <section id="store">
        <div className="wrap">
          <div className="split">
            <div>
              <span className="eyebrow" style={{ color: "var(--gold)" }} data-reveal>
                The store
              </span>
              <Lines lines={["Paid for", <span className="grad-gold" key="s">in sweat.</span>]} />
              <p className="lead" data-reveal>
                Credits come from training: finishing workouts, records, rank-ups, streaks, tasks and seasons. Never from sets or kilos, so junk volume
                earns nothing. No real money, ever.
              </p>
              <ul className="list" data-reveal>
                <li>
                  <span>Finish a workout</span>
                  <span>
                    <span className="coin">C</span>20
                  </span>
                </li>
                <li>
                  <span>Weekly target hit</span>
                  <span>
                    <span className="coin">C</span>25
                  </span>
                </li>
                <li>
                  <span>Overall tier rank-up</span>
                  <span>
                    <span className="coin">C</span>up to 90
                  </span>
                </li>
                <li>
                  <span>Streak milestones</span>
                  <span>
                    <span className="coin">C</span>20 → 365
                  </span>
                </li>
              </ul>
            </div>
            <div className="media duo">
              <div className="halo" style={{ background: "var(--gold)", opacity: 0.18 }} />
              <div className="phone sm" data-parallax="40" style={{ marginTop: 60 }}>
                <img decoding="async" src={shot("deal")} alt="Store with the deal of the day" loading="lazy" />
              </div>
              <div className="phone sm" data-parallax="-40" style={{ ["--glow" as string]: "rgba(255,193,69,.4)" }}>
                <img decoding="async" src={shot("store")} alt="Store with credits balance" loading="lazy" />
              </div>
            </div>
          </div>
          <div className="bento" style={{ marginTop: 100 }}>
            <div className="card span2" data-reveal>
              <div className="ic">🏷️</div>
              <h3>Deal of the day</h3>
              <p>One item off its price until midnight, 10% to 50%. The big ones are rare.</p>
            </div>
            <div className="card span2" data-reveal>
              <div className="ic">⚡</div>
              <h3>Boosts by the workout</h3>
              <p>×1.5 XP for your next 3 workouts, ×2 for the next 2. Tied to training, never the clock.</p>
            </div>
            <div className="card span2" data-reveal>
              <div className="ic">🛡️</div>
              <h3>Streak shields</h3>
              <p>Hold up to two. Each covers one missed day so a busy week doesn&apos;t break your run.</p>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>Treat yourself, for real</h3>
              <p>Create your own rewards (a cheat meal, a movie night, a new shirt) and price them in credits. Buying one is a promise to enjoy it.</p>
              <div className="shot">
                <img decoding="async" src={shot("boosts")} alt="Boosts and real-life rewards in the store" loading="lazy" />
              </div>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>A wallet you can trust</h3>
              <p>Every credit in and out is in an append-only ledger. A workout pays once, even if you edit it.</p>
              <div className="shot">
                <img decoding="async" src={shot("how-to-earn")} alt="How to earn credits" loading="lazy" />
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* REWARDS */}
      <section id="rewards">
        <div className="wrap">
          <div className="head center">
            <span className="eyebrow" style={{ color: "var(--xp)" }} data-reveal>
              Rewards
            </span>
            <Lines lines={["Always something", <span key="n" className="grad">to claim.</span>]} />
            <p className="lead" data-reveal>
              Daily tasks, weekly challenges, achievements, level checkpoints and season chests. Rewards wait for you: claim them when you&apos;re ready.
            </p>
          </div>
          <div className="bento">
            <div className="card span2 crop" data-reveal>
              <h3>Today&apos;s tasks</h3>
              <p>Three a day: easy, medium and a stretch. Done inside a workout, claimed on Home.</p>
              <div className="shot">
                <img decoding="async" src={shot("home-tasks")} alt="Today's tasks and weekly challenges on Home" loading="lazy" />
              </div>
            </div>
            <div className="card span4" data-reveal>
              <h3>Four seasons a year</h3>
              <p>Train days in the season to open chests when it ends. Diamond gets the season&apos;s title.</p>
              <div className="seasons">
                <div className="season">
                  <i>❄️</i>Frost
                </div>
                <div className="season">
                  <i>🌸</i>Bloom
                </div>
                <div className="season">
                  <i>☀️</i>Blaze
                </div>
                <div className="season">
                  <i>🍂</i>Harvest
                </div>
              </div>
              <div className="chests">
                <div className="chest" style={{ color: "#D1B085", borderColor: "#7C5522" }}>
                  <b>12</b>days · Bronze
                </div>
                <div className="chest" style={{ color: "#E6EBEB", borderColor: "#8E9696" }}>
                  <b>25</b>days · Silver
                </div>
                <div className="chest" style={{ color: "#F7E9A2", borderColor: "#C98F1E" }}>
                  <b>38</b>days · Gold
                </div>
                <div className="chest" style={{ color: "#DDBDEB", borderColor: "#763BAF" }}>
                  <b>50</b>days · Diamond
                </div>
              </div>
            </div>
            <div className="card span2" data-reveal>
              <div className="k" style={{ color: "var(--xp)" }} data-count="100">
                100
              </div>
              <h3 style={{ marginTop: 14 }}>Levels to climb</h3>
              <p>Every 5 levels: credits, XP boosts, streak shields and titles. And it keeps going after 100.</p>
            </div>
            <div className="card span2" data-reveal>
              <div className="k" style={{ color: "var(--gold)" }}>
                ×3
              </div>
              <h3 style={{ marginTop: 14 }}>Weekly challenges</h3>
              <p>Easy, medium, hard: up to 600 XP and 25 credits each, with days left on Home.</p>
            </div>
            <div className="card span2 crop" data-reveal>
              <h3>My Card</h3>
              <p>Your title, border and cover. Save or share it as an image.</p>
              <div className="shot">
                <img decoding="async" src={shot("my-card")} alt="My Card with title picker" loading="lazy" />
              </div>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>Season progress</h3>
              <p>A ring of days trained, the chest track and every month at a glance.</p>
              <div className="shot">
                <img decoding="async" src={shot("season")} alt="Season screen with days trained" loading="lazy" />
              </div>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>Your profile hub</h3>
              <p>Store, inventory, season, card and rewards, one tap each.</p>
              <div className="shot">
                <img decoding="async" src={shot("profile-hub")} alt="Profile hub" loading="lazy" />
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* PLATFORMS */}
      <section id="platforms">
        <div className="wrap">
          <div className="head center">
            <span className="eyebrow" data-reveal>
              Everywhere you lift
            </span>
            <Lines lines={["iPhone.", <span key="a" className="grad">And Android.</span>]} />
            <p className="lead" data-reveal>
              The same coach, ranks, Ego Meter, Spotter and store on both. Pick your phone, not your features.
            </p>
          </div>
          <div className="bento">
            <div className="card span3" data-reveal>
              <div className="ic">
                <span style={{ width: 22, height: 22, display: "block" }}>
                  <AppleLogo />
                </span>
              </div>
              <h3>On iPhone</h3>
              <p>Readiness from Apple Health, a Live Activity on your lock screen, and Spotter on your Apple Watch.</p>
            </div>
            <div className="card span3" data-reveal>
              <div className="ic" style={{ color: "#7CF29C" }}>
                <span style={{ width: 22, height: 22, display: "block" }}>
                  <AndroidLogo />
                </span>
              </div>
              <h3>On Android</h3>
              <p>The full app: coach, ranks, Spotter, store, seasons and rewards, with recovery from Health Connect.</p>
            </div>
            <div className="card span6 row" data-reveal>
              <div>
                <h3>Train from your wrist</h3>
                <p>On Apple Watch: live sets, rest timer and heart rate. Your phone stays in your pocket.</p>
              </div>
              <img decoding="async" src={shot("watch")} alt="Spotter on Apple Watch" style={{ width: 150, borderRadius: 30, border: "1px solid var(--line)" }} loading="lazy" />
            </div>
          </div>
        </div>
      </section>

      {/* PRIVACY */}
      <section id="privacy" style={{ paddingTop: 40 }}>
        <div className="wrap">
          <div className="head">
            <span className="eyebrow" data-reveal>
              Private by design
            </span>
            <Lines lines={["Your training.", "Your phone."]} />
          </div>
          <div className="trio">
            <div className="card" data-reveal>
              <div className="ic">🔒</div>
              <h3>On-device</h3>
              <p>Workouts, history and health data live on your phone. No account.</p>
            </div>
            <div className="card" data-reveal>
              <div className="ic">❤️</div>
              <h3>Health, your call</h3>
              <p>Recovery is read only to set readiness. You choose every category.</p>
            </div>
            <div className="card" data-reveal>
              <div className="ic">🧠</div>
              <h3>No AI calls</h3>
              <p>The coach runs on your phone. No LLM, no data sent anywhere to compute it.</p>
            </div>
            <div className="card" data-reveal>
              <div className="ic">⇩</div>
              <h3>Yours to export</h3>
              <p>Take everything out as JSON or CSV, any time.</p>
            </div>
          </div>
        </div>
      </section>

      {/* FAQ */}
      <section id="faq" style={{ paddingTop: 40 }}>
        <div className="wrap">
          <div className="head center">
            <span className="eyebrow" data-reveal>
              FAQ
            </span>
            <Lines lines={["Questions?"]} />
          </div>
          <div className="faq">
            {FAQ.map((f) => (
              <details key={f.q} data-reveal>
                <summary>{f.q}</summary>
                <p>{f.a}</p>
              </details>
            ))}
          </div>
        </div>
      </section>

      {/* FOOTER */}
      <footer id="soon">
        <div className="wrap">
          <div className="soon">
            <img className="icon" src={asset("/icon.png")} alt="Spotter app icon" />
            <span className="eyebrow" data-reveal>
              Spotter for iPhone &amp; Android
            </span>
            <Lines lines={["Coming", <span key="s" className="grad">soon.</span>]} />
            <p className="lead" data-reveal>
              We&apos;re putting the last plates on the bar. Get ready to lift honest and rank up.
            </p>
            <div data-reveal>
              <StoreBadges dark />
            </div>
          </div>
          <div className="foot">
            <a className="brand" href="#top" style={{ fontSize: 18 }}>
              <img src={asset("/icon.png")} alt="" style={{ width: 28, height: 28 }} />
              Spotter
            </a>
            <span>Fonts: Oxanium, Barlow (SIL OFL)</span>
            <span>© 2026 Spotter</span>
          </div>
        </div>
      </footer>
    </>
  );
}
