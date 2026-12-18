"use client";

import dynamic from "next/dynamic";
import { useEffect, useRef, useState, useSyncExternalStore } from "react";
import { gsap } from "gsap";
import { ScrollTrigger } from "gsap/ScrollTrigger";

gsap.registerPlugin(ScrollTrigger);

const HeroScene = dynamic(() => import("./three/HeroScene"), { ssr: false });
const RankScene = dynamic(() => import("./three/RankScene"), { ssr: false });

/** Renders only while (nearly) on screen, so two canvases never burn frames off screen. */
function useOnScreen<T extends Element>(margin = "200px") {
  const ref = useRef<T>(null);
  const [seen, setSeen] = useState(false);
  const [visible, setVisible] = useState(false);
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const io = new IntersectionObserver(
      ([e]) => {
        setVisible(e.isIntersecting);
        if (e.isIntersecting) setSeen(true);
      },
      { rootMargin: margin },
    );
    io.observe(el);
    return () => io.disconnect();
  }, [margin]);
  return { ref, seen, visible };
}

let gl: boolean | undefined;
function webgl() {
  if (gl !== undefined) return gl;
  try {
    const c = document.createElement("canvas");
    gl = !!(c.getContext("webgl2") || c.getContext("webgl"));
  } catch {
    gl = false;
  }
  return gl;
}
const noop = () => () => {};
/** null on the server and during hydration, then whether WebGL works. */
const useWebgl = () => useSyncExternalStore<boolean | null>(noop, webgl, () => null);

export function HeroCanvas({ fallback }: { fallback: React.ReactNode }) {
  const { ref, seen, visible } = useOnScreen<HTMLDivElement>("0px");
  const ok = useWebgl();
  return (
    <div ref={ref} style={{ position: "absolute", inset: 0 }}>
      {ok === false && <div className="canvas-fallback">{fallback}</div>}
      {ok && seen && <HeroScene active={visible} />}
    </div>
  );
}

export function RankCanvas() {
  const { ref, seen, visible } = useOnScreen<HTMLDivElement>();
  const [progress] = useState(() => ({ current: 0 }));
  const ok = useWebgl();
  useEffect(() => {
    const el = ref.current;
    if (!el) return;
    const st = ScrollTrigger.create({
      trigger: el,
      start: "top 95%",
      end: "bottom 40%",
      scrub: true,
      onUpdate: (s) => (progress.current = s.progress),
    });
    return () => st.kill();
  }, [ref, progress]);
  return (
    <div ref={ref} className="rank-canvas">
      {ok && seen && <RankScene progress={progress} active={visible} />}
    </div>
  );
}
