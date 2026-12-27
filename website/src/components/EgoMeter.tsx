"use client";

import { useEffect, useRef, useState } from "react";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import { gsap } from "gsap";

gsap.registerPlugin(ScrollTrigger);

const LEVELS = [
  { name: "Clean", max: 0, color: "#7CF29C", effect: "Full XP, deals and looks." },
  { name: "Warned", max: 2, color: "#FFC145", effect: "−25% XP from sets and records." },
  { name: "Marked", max: 4, color: "#FF8A3D", effect: "−50% XP · no deal of the day." },
  { name: "Cursed", max: 6, color: "#FF5D6C", effect: "−50% XP · themes and special Spotters locked." },
  { name: "Banished", max: 10, color: "#D04BFF", effect: "All of it, and XP and credits taken per ego set." },
];

const levelFor = (pts: number) => LEVELS.find((l) => pts <= l.max) ?? LEVELS[LEVELS.length - 1];

/** The Ego Meter fills as you scroll past it, then cleans back down. */
export default function EgoMeter() {
  const ref = useRef<HTMLDivElement>(null);
  const [pts, setPts] = useState(0);

  useEffect(() => {
    const st = ScrollTrigger.create({
      trigger: ref.current,
      start: "top 85%",
      end: "bottom 15%",
      scrub: true,
      onUpdate: (s) => {
        // rises to 9 over the first 70%, then two clean workouts bring it to 5
        const p = s.progress;
        const v = p < 0.7 ? (p / 0.7) * 9 : 9 - ((p - 0.7) / 0.3) * 4;
        setPts(Math.max(0, Math.min(10, Math.round(v))));
      },
    });
    return () => st.kill();
  }, []);

  const lvl = levelFor(pts);
  return (
    <div className="meter" ref={ref} data-reveal>
      <div className="meter-top">
        <div>
          <div className="eyebrow" style={{ color: "var(--t3)" }}>
            Ego Meter
          </div>
          <div className="meter-label" style={{ color: lvl.color, marginTop: 10 }}>
            {lvl.name}
          </div>
          <div className="meter-sub">{lvl.effect}</div>
        </div>
        <div className="meter-pts" style={{ color: lvl.color }}>
          {pts}
          <small> /10</small>
        </div>
      </div>
      <div className="segs">
        {Array.from({ length: 10 }, (_, i) => {
          const on = i < pts;
          const c = levelFor(i + 1).color;
          return <i key={i} style={on ? { background: c, boxShadow: `0 0 16px -2px ${c}` } : undefined} />;
        })}
      </div>
      <div className="levels">
        <span>Warned</span>
        <span>Marked</span>
        <span>Cursed</span>
        <span>Banished</span>
        <span>10</span>
      </div>
    </div>
  );
}
