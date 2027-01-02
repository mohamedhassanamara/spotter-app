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
  "Warm-ups included",
  "Apple Watch and Wear OS apps",
  "Home & lock screen widgets",
  "Ego Meter",
  "9 rank tiers",
  "Muscle body map",
  "Cardio plans",
  "Engine rank",
  "Daily tasks",
  "Seasons & chests",
  "Plate math",
  "Your own Spotter",
  "16 themes",
  "Gear & perks",
  "iPhone & Android",
];

const FAQ = [
  {
    q: "Which phones will Spotter run on?",
    a: "iPhone and Android. Spotter is built with Flutter, so both get the same coach, ranks, Ego Meter, Spotter and store. Both have a watch app: Apple Watch with iPhone, Wear OS with Android. On iPhone you also get home and lock screen widgets, and a Live Activity for your rest timer.",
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
    a: "Yes. Import your history from a Liftoff CSV export, or add past workouts by hand. Past workouts also give you a starting grant of credits.",
  },
  {
    q: "I've never followed a program. Where do I start?",
    a: "Pick a ready-made plan when you open Spotter: full body, upper/lower or push/pull/legs. Exercises, sets, rest times and warm-up sets are in. Change anything you like, or build your own.",
  },
  {
    q: "Is there cardio in it?",
    a: "Yes: plans for a distance from 3K to a marathon, or for your health, built from your answers and the days you pick. Run outside or on a treadmill, or use a bike, elliptical or stair machine. Every part has a heart-rate range, and each week adjusts to how the last one went.",
  },
  {
    q: "Can I leave my phone in the locker?",
    a: "With an Apple Watch or a Wear OS watch, yes. Start a workout on your wrist, see the current set and the next one, change weight, reps and effort with a tap or the crown, and finish it there. Cardio sessions run on it too. Everything is recorded in Apple Health or Health Connect as what it was, with your heart rate, and your phone has it all when you're back.",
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

const MOVES = [
  ["Barbell_Squat", "Squat"],
  ["Pullups", "Pull-up"],
  ["Bent_Over_Barbell_Row", "Barbell row"],
  ["Side_Lateral_Raise", "Lateral raise"],
  ["Leg_Press", "Leg press"],
  ["Cable_Crossover", "Cable crossover"],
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
          <a href="#cardio">Cardio</a>
          <a href="#watch">Watch</a>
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
              Strength and cardio, gamified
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
                <RankBadge tier={4} division={1} />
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
              <img decoding="async" src={shot("logger-drop")} alt="The next set adjusted after a missed one" loading="lazy" />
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
                  <RankBadge tier={i} division={i === 8 ? 0 : 3} title={`${t.name} badge`} />
                </div>
                <b style={{ color: t.a }}>{t.name}</b>
                <span>{i === 8 ? "Apex" : "I · II · III"}</span>
              </li>
            ))}
          </ol>
          <div className="divs-demo" data-reveal>
            <div className="divs-copy">
              <h3>Climb the divisions</h3>
              <p>Each tier has three divisions. The badge grows with you: a stone on each shoulder at II, a crest on top at III.</p>
            </div>
            <div className="divs-row">
              {[1, 2, 3].map((d) => (
                <figure key={d}>
                  <RankBadge tier={3} division={d} title={`Gold ${"I".repeat(d)} badge`} />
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
              <p>A glowing line in the color of every tier it crosses, a diamond on every rank-up, and the next rank always in sight.</p>
              <div className="shot">
                <img decoding="async" src={shot("rank-history")} alt="Overall rank with its chart: rank-ups marked and the next rank as a dashed line" loading="lazy" />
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
              <p>A detailed muscle map that lights up by rank, recovery or weekly volume. Find the weak spot in one look.</p>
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
              <div className="k" style={{ color: "var(--mint)" }} data-count="1168">
                1,168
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
            <div className="card span6" data-reveal>
              <h3>See the movement at a glance</h3>
              <p>Every exercise has its own picture that moves through the start, the middle and the end. Drawn for Spotter, and they work offline.</p>
              <div className="moves">
                {MOVES.map(([id, n]) => (
                  <figure key={id}>
                    <picture>
                      <source media="(prefers-reduced-motion: reduce)" srcSet={asset(`/exercises/${id}-still.webp`)} />
                      <img src={asset(`/exercises/${id}.webp`)} alt={`${n}: start, middle and end`} width={600} height={600} loading="lazy" decoding="async" />
                    </picture>
                    <figcaption>{n}</figcaption>
                  </figure>
                ))}
              </div>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>A plan from day one</h3>
              <p>Ready-made plans with warm-up sets, rest times and rep ranges. Or your own routines, down to 2 × 4–6 and then 1 × 20, with a replacement ready when the machine is taken.</p>
              <div className="shot">
                <img decoding="async" src={shot("train")} alt="Train tab with routines" loading="lazy" />
              </div>
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>Lifts that keep climbing</h3>
              <p>Every exercise with its e1RM trend, sessions and last time trained.</p>
              <div className="shot">
                <img decoding="async" src={shot("lifts")} alt="How many lifts are going up, and each lift with its trend" loading="lazy" />
              </div>
            </div>
          </div>
        </div>
      </section>

      {/* CARDIO */}
      <section className="cardio" id="cardio">
        <div className="wrap split">
          <div>
            <span className="eyebrow" data-reveal>
              Cardio plans
            </span>
            <Lines lines={["Your first 10K,", <span className="grad" key="c">day by day.</span>]} />
            <p className="lead" data-reveal>
              Say what you&apos;re after and which days you have. Spotter builds the weeks from where you are now, and changes them with how each
              session went. Small steps up, easier weeks in between.
            </p>
            <ul className="list" data-reveal>
              <li>
                <span>3K to marathon, or just healthier</span>
                <span>Starts at your level</span>
              </li>
              <li>
                <span>Run, bike, elliptical, stairs</span>
                <span>Switch any day</span>
              </li>
              <li>
                <span>Guided by your heart</span>
                <span>A range for every part</span>
              </li>
              <li>
                <span>Missed a day?</span>
                <span>It stays open until Sunday</span>
              </li>
            </ul>
          </div>
          <div className="media duo">
            <div className="phone sm" data-parallax="-30">
              <img decoding="async" src={shot("cardio-plan")} alt="Cardio tab with today's session and the week of a 10K plan" loading="lazy" />
            </div>
            <div className="phone sm" style={{ marginTop: 80, ["--glow" as string]: "rgba(255,138,61,.45)" }} data-parallax="50">
              <img decoding="async" src={shot("cardio-live")} alt="A running session: hard part, 2:37 left, heart rate in range" loading="lazy" />
            </div>
          </div>
        </div>
        <div className="wrap wide-row">
          <div className="phone wide" data-reveal>
            <img decoding="async" src={shot("cardio-wide")} alt="The running session in landscape" loading="lazy" />
          </div>
          <div data-reveal>
            <h3>Lean it on the treadmill</h3>
            <p>
              One tap turns the session on its side, with a clock you can read mid-stride. Your watch runs it, your phone follows on the same second:
              pause or skip on either one.
            </p>
          </div>
        </div>
        <div className="wrap split" style={{ marginTop: 90 }}>
          <div data-reveal>
            <h3>Every week ends with a report</h3>
            <p className="lead">
              What went well, what you gained, what went wrong and what comes next. It only says what your numbers show, and tells you why the next
              week looks the way it does.
            </p>
          </div>
          <div className="media">
            <div className="phone sm" style={{ margin: "0 auto" }} data-parallax="-30">
              <img decoding="async" src={shot("cardio-report")} alt="The report of week 2: sessions, time and heart rate on target, what went well, gains and what went wrong" loading="lazy" />
            </div>
          </div>
        </div>
      </section>

      {/* ENGINE */}
      <section className="engine" id="engine">
        <div className="wrap split">
          <div className="media duo">
            <div className="phone sm" data-parallax="50">
              <img decoding="async" src={shot("engine-forms")} alt="The Engine ladder: every form with the VO2 max it takes" loading="lazy" />
            </div>
            <div className="phone sm" style={{ marginTop: 80, ["--glow" as string]: "rgba(255,93,60,.45)" }} data-parallax="-30">
              <img decoding="async" src={shot("engine")} alt="Engine rank Inferno III with VO2 max and heart numbers" loading="lazy" />
            </div>
          </div>
          <div>
            <span className="eyebrow" style={{ color: "var(--orange)" }} data-reveal>
              Cardio · Engine rank
            </span>
            <Lines lines={["Your heart", <span key="e" className="grad-gold">has a rank too.</span>]} />
            <p className="lead" data-reveal>
              Your VO2 max becomes your Engine: seven forms from Spark to Supernova, by percentile for your age and sex. Every session you do
              gets its zones, drift, recovery and a score.
            </p>
            <div className="forms" data-reveal>
              {["Spark", "Ember", "Flame", "Blaze", "Inferno", "Nova", "Supernova"].map((n, i) => (
                <div className="form" key={n} style={{ ["--i" as string]: i }}>
                  <img src={asset(`/engine/${n.toLowerCase()}.webp`)} alt="" width={320} height={320} loading="lazy" decoding="async" />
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

      {/* WATCH + WIDGETS */}
      <section className="watch" id="watch">
        <div className="wrap split">
          <div>
            <span className="eyebrow" style={{ color: "var(--mint)" }} data-reveal>
              Apple Watch
            </span>
            <Lines lines={["The whole workout", <span className="grad" key="w">on your wrist.</span>]} />
            <p className="lead" data-reveal>
              Start, log and finish without touching your phone. The set you&apos;re on, the one after, your rest and your heart rate, in sync with
              the iPhone both ways. Cardio sessions run on it too, and your music is one swipe away.
            </p>
            <ul className="list" data-reveal>
              <li>
                <span>Weight, reps and effort</span>
                <span>Turn the Crown</span>
              </li>
              <li>
                <span>Rest timer</span>
                <span>Taps your wrist</span>
              </li>
              <li>
                <span>Every part of a run</span>
                <span>You feel when it changes</span>
              </li>
              <li>
                <span>Recorded in Apple Health</span>
                <span>Heart rate, zones, energy</span>
              </li>
              <li>
                <span>Battery saver for long days</span>
                <span>Fewer updates, same workout</span>
              </li>
            </ul>
          </div>
          <div className="watches">
            {["watch-set", "watch-rest", "watch-heart", "watch-run"].map((w, i) => (
              <div className="awatch" key={w} data-parallax={[30, -30, 30, -30][i]}>
                <img src={shot(w)} alt={["The current set on Apple Watch, with weight, reps and effort", "Rest timer with the next set", "Heart rate zones during the workout", "A cardio session: the part, the time left and the heart-rate range"][i]} loading="lazy" decoding="async" />
              </div>
            ))}
          </div>
        </div>
        <div className="wrap">
          <div className="card span6 widgets" data-reveal>
            <div>
              <h3>Widgets that start your workout</h3>
              <p>Your next routine with a Start button, your streak, readiness and rank: on the home screen, the lock screen and the watch face.</p>
            </div>
            <img src={shot("widgets")} alt="Spotter widgets on the iPhone home screen" loading="lazy" decoding="async" />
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
            <div className="card span6 geared" data-reveal>
              <div>
                <h3>Gear for every spot</h3>
                <p>Headband, earbuds, belt, sleeves, shoes, shaker, medal. Wear it all at once: each piece is a small bonus, up to +6% XP and +6 credits a workout.</p>
              </div>
              <div className="gear-row">
                {["blob", "robot", "coach"].map((c) => (
                  <img key={c} src={asset(`/spotters/${c}-geared.webp`)} alt={`${c} wearing every piece of gear`} width={360} height={360} loading="lazy" decoding="async" />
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
                <img decoding="async" src={shot("store-themes")} alt="Themes in the store, each in its own colors" loading="lazy" />
              </div>
              <div className="phone sm" data-parallax="-40" style={{ ["--glow" as string]: "rgba(255,193,69,.4)" }}>
                <img decoding="async" src={shot("store")} alt="Store: the credits balance and the deal of the day" loading="lazy" />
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
            <div className="card span6 icons" data-reveal>
              <h3>An app icon you have to earn</h3>
              <p>
                Spotter&apos;s icon on your Home Screen follows your overall rank. The rank plate is free. The dumbbell grows with
                every rank, and the bar loads another plate.
              </p>
              {["plate", "dumbbell", "bar"].map((set) => (
                <div className="icon-row" key={set}>
                  {["iron", "bronze", "silver", "gold", "platinum", "diamond", "champion", "olympian", "immortal"].map((r) => (
                    <img decoding="async" key={r} src={asset(`/icons/${set}_${r}.webp`)} alt={`${{ plate: "Rank plate", dumbbell: "Rank dumbbell", bar: "Your bar" }[set]} at ${r}`} loading="lazy" />
                  ))}
                </div>
              ))}
            </div>
            <div className="card span3 crop" data-reveal>
              <h3>Treat yourself, for real</h3>
              <p>Create your own rewards (a cheat meal, a movie night, a new shirt) and price them in credits. Buying one is a promise to enjoy it.</p>
              <div className="shot">
                <img decoding="async" src={shot("boosts")} alt="Real-life rewards in the store, priced in credits" loading="lazy" />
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
                {["Frost", "Bloom", "Blaze", "Harvest"].map((n, i) => (
                  <div className="season" key={n} style={{ backgroundImage: `url(${asset(`/seasons/season-${i + 1}.webp`)})` }}>
                    {n}
                  </div>
                ))}
              </div>
              <div className="chests">
                {[
                  ["Bronze", 12],
                  ["Silver", 25],
                  ["Gold", 38],
                  ["Diamond", 50],
                ].map(([n, d], i) => (
                  <div className="chest" key={n}>
                    <img src={asset(`/seasons/chest-${i}.webp`)} alt="" width={260} height={260} loading="lazy" decoding="async" />
                    <b>{d} days</b>
                    {n}
                  </div>
                ))}
              </div>
            </div>
            <div className="card span6 ach" data-reveal>
              <div>
                <h3>Achievements that level up</h3>
                <p>One badge per goal, growing stage by stage from bronze to a golden wreath. Put your three favourites on your card.</p>
              </div>
              <div className="ach-row">
                {[
                  ["sessions", "Workouts", 4],
                  ["streakDays", "Streak", 3],
                  ["prs", "Records", 4],
                  ["totalVolumeKg", "Volume", 3],
                  ["bestExerciseTier", "Best lift", 7],
                  ["zone2Hours", "Easy hours", 3],
                ].map(([id, n, stage]) => (
                  <figure key={id}>
                    <img src={asset(`/achievements/${id}-${stage}.webp`)} alt={`${n} badge, final stage`} width={200} height={213} loading="lazy" decoding="async" />
                    <figcaption>{n}</figcaption>
                  </figure>
                ))}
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
              <p>Your title, border, cover and three badges. Save or share it as an image.</p>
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
              <h3>Everything you earned</h3>
              <p>Store, inventory, season and rewards, one tap each from your profile.</p>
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
              <p>Readiness from Apple Health, widgets on your home and lock screen, a Live Activity while you train, and workouts and cardio on Apple Watch.</p>
            </div>
            <div className="card span3" data-reveal>
              <div className="ic" style={{ color: "#7CF29C" }}>
                <span style={{ width: 22, height: 22, display: "block" }}>
                  <AndroidLogo />
                </span>
              </div>
              <h3>On Android</h3>
              <p>The full app: coach, ranks, Spotter, store, seasons and rewards, with recovery from Health Connect, and workouts and cardio on Wear OS.</p>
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
