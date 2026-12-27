"use client";

import { useEffect } from "react";
import Lenis from "lenis";
import { gsap } from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";

gsap.registerPlugin(ScrollTrigger);

/** Page-wide motion: smooth scroll, scroll progress, reveals, heading lines, count-ups, card spotlight, nav hide. */
export default function Motion() {
  useEffect(() => {
    const reduce = matchMedia("(prefers-reduced-motion: reduce)").matches;
    document.documentElement.classList.add("js");

    let lenis: Lenis | null = null;
    const tick = (t: number) => lenis?.raf(t * 1000);
    if (!reduce) {
      lenis = new Lenis({ duration: 1.15, smoothWheel: true, anchors: { offset: -80 } });
      lenis.on("scroll", ScrollTrigger.update);
      gsap.ticker.add(tick);
      gsap.ticker.lagSmoothing(0);
      if (process.env.NODE_ENV !== "production") (window as unknown as { __lenis: Lenis }).__lenis = lenis;
    }

    const ctx = gsap.context(() => {
      // scroll progress bar
      gsap.to(".progress", { scaleX: 1, ease: "none", scrollTrigger: { start: 0, end: "max", scrub: 0.3 } });

      // nav hides on scroll down, returns on scroll up
      const nav = document.querySelector(".nav");
      ScrollTrigger.create({
        start: 200,
        end: "max",
        onUpdate: (s) => nav?.classList.toggle("hide", s.direction === 1 && s.scroll() > 400),
      });

      if (reduce) return;

      // headings: each line slides up from its mask
      gsap.utils.toArray<HTMLElement>("[data-lines]").forEach((el) => {
        gsap.from(el.querySelectorAll(".line > span"), {
          yPercent: 110,
          rotate: 3,
          duration: 1.1,
          ease: "expo.out",
          stagger: 0.09,
          scrollTrigger: { trigger: el, start: "top 88%" },
        });
      });

      // parallax
      gsap.utils.toArray<HTMLElement>("[data-parallax]").forEach((el) => {
        const amt = parseFloat(el.dataset.parallax || "60");
        gsap.fromTo(el, { y: amt }, { y: -amt, ease: "none", scrollTrigger: { trigger: el, start: "top bottom", end: "bottom top", scrub: true } });
      });

      // count-ups
      gsap.utils.toArray<HTMLElement>("[data-count]").forEach((el) => {
        const n = parseFloat(el.dataset.count || "0");
        const pre = el.dataset.prefix || "";
        const suf = el.dataset.suffix || "";
        const o = { v: 0 };
        gsap.to(o, {
          v: n,
          duration: 1.8,
          ease: "power3.out",
          scrollTrigger: { trigger: el, start: "top 90%" },
          onUpdate: () => (el.textContent = pre + Math.round(o.v).toLocaleString("en-US") + suf),
        });
      });
    });

    // Fade-up reveals: CSS transitions on `opacity` and the standalone `translate` property, so they never
    // fight transforms set elsewhere (tilt, hover, parallax). Siblings entering together are staggered.
    const io = new IntersectionObserver(
      (entries) => {
        let n = 0;
        for (const e of entries) {
          if (!e.isIntersecting) continue;
          const el = e.target as HTMLElement;
          el.style.transitionDelay = `${Math.min(n++, 6) * 70}ms`;
          el.classList.add("in");
          io.unobserve(el);
        }
      },
      { rootMargin: "0px 0px -8% 0px" },
    );
    document.querySelectorAll("[data-reveal]").forEach((el) => io.observe(el));

    // card spotlight follows the pointer
    const onMove = (e: PointerEvent) => {
      const c = (e.target as HTMLElement).closest?.(".card") as HTMLElement | null;
      if (!c) return;
      const r = c.getBoundingClientRect();
      c.style.setProperty("--mx", `${e.clientX - r.left}px`);
      c.style.setProperty("--my", `${e.clientY - r.top}px`);
    };
    document.addEventListener("pointermove", onMove);

    // images loading late change layout: refresh triggers once everything is in
    const refresh = () => ScrollTrigger.refresh();
    window.addEventListener("load", refresh);

    return () => {
      io.disconnect();
      document.removeEventListener("pointermove", onMove);
      window.removeEventListener("load", refresh);
      ctx.revert();
      gsap.ticker.remove(tick);
      lenis?.destroy();
    };
  }, []);

  return <div className="progress" aria-hidden />;
}
