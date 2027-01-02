"use client";

import { useEffect, useRef, useState } from "react";
import { gsap } from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import { shot } from "@/lib/asset";

gsap.registerPlugin(ScrollTrigger);

const STEPS = [
  {
    n: "01",
    title: ["Your day,", "at a glance."],
    body: "Home shows your rank, level, streak, today's readiness, which muscles are recovered and the next workout. Your Spotter says hi.",
    points: ["Muscle recovery: ready vs recovering", "Today's three tasks and weekly challenges", "One tap to start the next workout"],
    img: "home-eclipse",
    alt: "Spotter home screen with the Spotter mascot, rank and recovery",
  },
  {
    n: "02",
    title: ["Every set,", "already figured out."],
    body: "Open a workout and the weight, reps and sets are waiting. The coach reads your history and recovery and picks today's load. Not a template: yours.",
    points: ["Weight × reps × sets for every exercise", "Per-set targets and rep ranges", "Warm-up sets built in, that only ever add plates"],
    img: "logger",
    alt: "Workout logger with suggested sets",
  },
  {
    n: "03",
    title: ["Missed a rep?", "It adapts. Now."],
    body: "Fall short on a set and the next one adjusts before you've caught your breath, with a suggested drop set to finish the volume.",
    points: ["Suggested drop rows after a missed set", "Holds you when you haven't earned the jump", "Deload advice when you need it"],
    img: "logger-drop",
    alt: "Logger suggesting a drop set after a missed set",
  },
  {
    n: "04",
    title: ["Rough night?", "Still ahead."],
    body: "On a Yellow or Red day the coach takes weight off and adds reps, a drop set or a short pause, so the workout still beats last time. Feel good anyway? One tap brings last time's weights back.",
    points: ["Your first set stays as last time on Yellow", "See how close you are to beating last time", "Switch the whole workout or one exercise, on your wrist too"],
    img: "logger-lighter",
    alt: "Logger on a Red day: the lighter plan with its switch and the line to beat",
  },
  {
    n: "05",
    title: ["Plate math,", "done for you."],
    body: "Tell Spotter what plates your gym has. It shows exactly what goes on each side, and what changes from the last set.",
    points: ["Your own plate inventory and bars", "Smith machine and stack add-ons", "Fewest plate changes between sets"],
    img: "plates",
    alt: "Plate sheet showing what to load on each side",
  },
  {
    n: "06",
    title: ["A buddy", "between sets."],
    body: "Your Spotter reacts to your sets, cheers PRs and keeps the ego in check. In your headphones, if you want: it can talk.",
    points: ["Rest timer with the last seconds you can feel", "Quiet, Normal or Chatty", "Voice only through headphones"],
    img: "logger-spotter",
    alt: "Logger while resting, with the Spotter's message",
  },
  {
    n: "07",
    title: ["Finish.", "Collect."],
    body: "The last set ends with a moment of its own: your Spotter goes off, the numbers land one by one, ranks move and the coins come in.",
    points: ["Records, volume and effort, counted up", "Rank-ups with a full-screen moment", "XP into your level, credits for the store"],
    img: "finish",
    alt: "The moment after a workout: Spotter cheering under the words Iron moved",
  },
];

export default function PhoneStory() {
  const root = useRef<HTMLDivElement>(null);
  const [active, setActive] = useState(0);

  useEffect(() => {
    const mm = gsap.matchMedia();
    mm.add("(min-width: 1081px) and (prefers-reduced-motion: no-preference)", () => {
      const el = root.current!;
      const steps = gsap.utils.toArray<HTMLElement>(".story-step", el);
      const imgs = gsap.utils.toArray<HTMLElement>(".screens img", el);
      const phone = el.querySelector(".story-phone");
      gsap.set(steps.slice(1), { opacity: 0, y: 60 });
      gsap.set(imgs.slice(1), { opacity: 0, scale: 1.08 });

      const tl = gsap.timeline({
        defaults: { ease: "power2.inOut", duration: 1 },
        scrollTrigger: {
          trigger: el,
          pin: el.querySelector(".story-pin"),
          start: "top top",
          end: `+=${STEPS.length * 85}%`,
          scrub: 0.8,
          onUpdate: (s) => setActive(Math.min(STEPS.length - 1, Math.round(s.progress * (STEPS.length - 1)))),
        },
      });
      tl.fromTo(phone, { rotateY: -16, rotateX: 6 }, { rotateY: 16, rotateX: -4, duration: STEPS.length - 1, ease: "none" }, 0);
      for (let i = 1; i < STEPS.length; i++) {
        const at = i - 1 + 0.2;
        tl.to(steps[i - 1], { opacity: 0, y: -60, duration: 0.5 }, at)
          .to(steps[i], { opacity: 1, y: 0, duration: 0.5 }, at + 0.3)
          .to(imgs[i - 1], { opacity: 0, scale: 0.94, duration: 0.6 }, at)
          .to(imgs[i], { opacity: 1, scale: 1, duration: 0.6 }, at + 0.1);
      }
      tl.to({}, { duration: 0.3 });
    });
    return () => mm.revert();
  }, []);

  return (
    <section className="story" id="coach" ref={root}>
      <div className="story-pin">
        <div className="wrap">
          <div className="story-steps">
            {STEPS.map((s) => (
              <div className="story-step" key={s.n}>
                <span className="num">{s.n} / 0{STEPS.length}</span>
                <h2>
                  {s.title[0]}
                  <br />
                  <span className="grad">{s.title[1]}</span>
                </h2>
                <p className="lead">{s.body}</p>
                <ul>
                  {s.points.map((p) => (
                    <li key={p}>{p}</li>
                  ))}
                </ul>
                <img className="mobile-shot" src={shot(s.img)} alt={s.alt} loading="lazy" />
              </div>
            ))}
          </div>
          <div className="story-media" aria-hidden>
            <div className="halo" style={{ background: "var(--mint)" }} />
            <div className="story-phone">
              <div className="phone" style={{ width: "100%" }}>
                <div className="screens">
                  {STEPS.map((s) => (
                    <img key={s.img} src={shot(s.img)} alt="" loading="lazy" decoding="async" />
                  ))}
                </div>
              </div>
              <span className="story-tag t1">✓ Suggested for today</span>
              <span className="story-tag t2">+80 XP</span>
              <div className="story-dots">
                {STEPS.map((s, i) => (
                  <i key={s.n} className={i === active ? "on" : ""} />
                ))}
              </div>
            </div>
          </div>
        </div>
      </div>
    </section>
  );
}
