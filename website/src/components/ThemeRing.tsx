"use client";

import { useEffect, useRef } from "react";
import { gsap } from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";
import { shot } from "@/lib/asset";

gsap.registerPlugin(ScrollTrigger);

const THEMES = [
  { img: "theme-mint", name: "Mint Dark", tier: "Free" },
  { img: "theme-ocean", name: "Ocean", tier: "Simple · 300" },
  { img: "theme-ember", name: "Ember", tier: "Simple · 300" },
  { img: "theme-volt", name: "Volt", tier: "Simple · 300" },
  { img: "theme-light", name: "Clean Light", tier: "Simple · 300" },
  { img: "theme-neon", name: "Neon Arena", tier: "Premium · 1,200" },
  { img: "theme-gold", name: "Gold Standard", tier: "Premium · 1,200" },
  { img: "theme-midnight", name: "Midnight Iron", tier: "Premium · 1,200" },
  { img: "home-aurora", name: "Aurora", tier: "Legendary · 2,500" },
  { img: "home-eclipse", name: "Eclipse", tier: "Mythic · 6,000" },
  { img: "home-celestial", name: "Celestial", tier: "Mythic · 6,000" },
];

/** A 3D carousel of every theme that turns as you scroll (pinned on wide screens, auto-spins otherwise). */
export default function ThemeRing() {
  const root = useRef<HTMLElement>(null);

  useEffect(() => {
    const el = root.current!;
    const ring = el.querySelector<HTMLElement>(".ring")!;
    const items = gsap.utils.toArray<HTMLElement>(".ring-item", el);
    const n = items.length;
    const place = () => {
      const w = items[0].offsetWidth;
      const r = Math.round(w / 2 / Math.tan(Math.PI / n)) + 70;
      items.forEach((it, i) => {
        it.style.transform = `rotateY(${(i * 360) / n}deg) translateZ(${r}px)`;
      });
      ring.style.setProperty("--r", `${r}px`);
      return r;
    };
    let r = place();
    const onResize = () => (r = place());
    window.addEventListener("resize", onResize);

    const mm = gsap.matchMedia();
    mm.add("(prefers-reduced-motion: no-preference)", () => {
      const st = { rot: 0 };
      const apply = () => (ring.style.transform = `translateZ(${-r}px) rotateX(-6deg) rotateY(${st.rot}deg)`);
      apply();
      gsap.to(st, {
        rot: -360 + 360 / n,
        ease: "none",
        onUpdate: apply,
        scrollTrigger: { trigger: el, pin: el.querySelector(".themes-pin"), start: "top top", end: "+=220%", scrub: 1 },
      });
    });
    mm.add("(prefers-reduced-motion: reduce)", () => {
      ring.style.transform = `translateZ(${-r}px)`;
    });
    return () => {
      window.removeEventListener("resize", onResize);
      mm.revert();
    };
  }, []);

  return (
    <section className="themes" id="themes" ref={root}>
      <div className="themes-pin">
        <div className="wrap">
          <div className="head center" style={{ marginBottom: 20 }}>
            <span className="eyebrow" style={{ color: "var(--xp)" }}>
              Themes
            </span>
            <h2 style={{ fontSize: "clamp(34px, 4.2vw, 60px)" }}>
              Fifteen looks. <span className="grad">Earned, not bought.</span>
            </h2>
            <p className="lead">
              From free Mint Dark to mythic themes with living effects: starfields, shooting stars, light that pours down as you finish a set.
            </p>
          </div>
        </div>
        <div className="ring-stage">
          <div className="ring">
            {THEMES.map((t) => (
              <div className="ring-item" key={t.name}>
                <div className="phone">
                  <img src={shot(t.img)} alt={`${t.name} theme`} loading="lazy" />
                </div>
                <div className="cap">
                  <b>{t.name}</b>
                  <span>{t.tier}</span>
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </section>
  );
}
