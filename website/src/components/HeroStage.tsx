"use client";

import { useEffect, useRef } from "react";
import { gsap } from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import { RankBadge } from "./RankBadge";
import { shot } from "@/lib/asset";

gsap.registerPlugin(ScrollTrigger);

// tier, x %, y %, depth px, size px
const BADGES: [number, number, number, number, number][] = [
  [8, 24, -8, -220, 112],
  [3, 2, 8, 140, 74],
  [5, 94, 20, 90, 84],
  [6, -2, 70, -120, 96],
  [4, 88, 78, 180, 70],
  [7, 70, -2, 40, 64],
];

/**
 * The hero: three phones and floating rank badges in CSS 3D. GPU-composited transforms only, no WebGL:
 * the pointer tilts the stage (CSS variables set on rAF, only while the pointer moves), scrolling turns it.
 */
export default function HeroStage() {
  const root = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const el = root.current!;
    const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (reduce) return;
    const target = { x: 0, y: 0 }, cur = { x: 0, y: 0 };
    let raf = 0;
    const loop = () => {
      cur.x += (target.x - cur.x) * 0.08;
      cur.y += (target.y - cur.y) * 0.08;
      el.style.setProperty("--px", cur.x.toFixed(4));
      el.style.setProperty("--py", cur.y.toFixed(4));
      raf = Math.abs(target.x - cur.x) + Math.abs(target.y - cur.y) > 0.001 ? requestAnimationFrame(loop) : 0;
    };
    const onMove = (e: PointerEvent) => {
      if (e.pointerType !== "mouse") return;
      target.x = e.clientX / innerWidth - 0.5;
      target.y = e.clientY / innerHeight - 0.5;
      if (!raf) raf = requestAnimationFrame(loop);
    };
    window.addEventListener("pointermove", onMove, { passive: true });

    const ctx = gsap.context(() => {
      gsap.to(el.querySelector(".stage-scroll"), {
        rotateY: 28,
        rotateX: 14,
        y: 140,
        scale: 0.86,
        ease: "none",
        scrollTrigger: { trigger: el, start: "top top+=100", end: "bottom top", scrub: 0.6 },
      });
      // side phones spread through a CSS variable, so their own 3D transforms stay intact
      gsap.to(el, {
        "--spread": 1,
        ease: "none",
        scrollTrigger: { trigger: el, start: "top top+=100", end: "bottom top", scrub: 0.6 },
      });
    }, el);

    return () => {
      window.removeEventListener("pointermove", onMove);
      cancelAnimationFrame(raf);
      ctx.revert();
    };
  }, []);

  return (
    <div className="stage" ref={root}>
      <div className="stage-scroll">
        <div className="stage-3d">
          <div className="hphone side left">
            <img src={shot("logger-done")} alt="The workout logger with suggested sets" width={1206} height={2622} decoding="async" />
          </div>
          <div className="hphone side right">
            <img src={shot("store")} alt="The store with credits earned by training" width={1206} height={2622} decoding="async" />
          </div>
          <div className="hphone main">
            <img src={shot("home-aurora")} alt="Spotter home screen with rank, level and streak" width={1206} height={2622} fetchPriority="high" />
          </div>
          {BADGES.map(([tier, x, y, z, size], i) => (
            <div
              className="hbadge"
              key={tier}
              style={{ left: `${x}%`, top: `${y}%`, width: size, ["--z" as string]: `${z}px`, ["--d" as string]: `${i * -1.1}s` }}
            >
              <RankBadge tier={tier} uid={`h${tier}`} />
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
