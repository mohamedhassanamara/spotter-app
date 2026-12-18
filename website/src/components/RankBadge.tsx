/**
 * The app's rank emblem (lib/features/ranks/presentation/rank_badge.dart, EmblemPainter) drawn as SVG.
 * 120 × 130 design box; same geometry, palette and per-tier escalation; division marks under the crystal.
 * Server-renderable: no hooks, ids come from `uid`.
 */
import { TIERS } from "@/lib/tiers";

type P = [number, number];

// ---- colour helpers (Flutter Color.lerp / HSL lightness shift) ----
const hex = (h: string) => [1, 3, 5].map((i) => parseInt(h.slice(i, i + 2), 16));
const toHex = (c: number[]) => "#" + c.map((v) => Math.round(Math.max(0, Math.min(255, v))).toString(16).padStart(2, "0")).join("");
const lerp = (a: string, b: string, f: number) => {
  const x = hex(a), y = hex(b), t = Math.max(0, Math.min(1, f));
  return toHex(x.map((v, i) => v + (y[i] - v) * t));
};
function shade(c: string, amount: number) {
  const [r, g, b] = hex(c).map((v) => v / 255);
  const max = Math.max(r, g, b), min = Math.min(r, g, b);
  let h = 0, s = 0;
  const l = (max + min) / 2;
  if (max !== min) {
    const d = max - min;
    s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
    h = max === r ? (g - b) / d + (g < b ? 6 : 0) : max === g ? (b - r) / d + 2 : (r - g) / d + 4;
    h /= 6;
  }
  const L = Math.max(0, Math.min(1, l + amount));
  if (s === 0) return toHex([L * 255, L * 255, L * 255]);
  const q = L < 0.5 ? L * (1 + s) : L + s - L * s, p = 2 * L - q;
  const f = (t: number) => {
    if (t < 0) t += 1;
    if (t > 1) t -= 1;
    if (t < 1 / 6) return p + (q - p) * 6 * t;
    if (t < 1 / 2) return q;
    if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6;
    return p;
  };
  return toHex([f(h + 1 / 3) * 255, f(h) * 255, f(h - 1 / 3) * 255]);
}

// ---- geometry ----
const TOP: P = [60, 14], UR: P = [90, 36], LR: P = [80, 86], BOT: P = [60, 106], LL: P = [40, 86], UL: P = [30, 36];
const T1: P = [60, 30], T2: P = [77, 47], T3: P = [60, 84], T4: P = [43, 47];
const FACETS: [P[], number][] = [
  [[UL, TOP, T1, T4], 0],
  [[TOP, UR, T2, T1], 0.22],
  [[T4, T1, T2, T3], 0.1],
  [[UR, LR, T3, T2], 0.72],
  [[UL, T4, T3, LL], 0.45],
  [[LL, BOT, LR, T3], 1],
];
const OUTLINE: P[] = [TOP, UR, LR, BOT, LL, UL];
const pts = (p: P[]) => p.map(([x, y]) => `${+x.toFixed(2)},${+y.toFixed(2)}`).join(" ");
const mirror = (p: P[]): P[] => p.map(([x, y]) => [120 - x, y]);
const CREST: P[] = [[60, 17], [68, 30], [60, 34], [52, 30]];

export function RankBadge({
  tier,
  division = 3,
  uid,
  className,
  title,
}: {
  tier: number;
  division?: number;
  uid: string;
  className?: string;
  title?: string;
}) {
  const t = TIERS[tier];
  const light = t.a, deep = t.b;
  const at = (f: number) => lerp(light, deep, f);
  const olympian = tier === 7, immortal = tier === 8;
  const body = (f: number) => (olympian ? lerp("#5C86F0", deep, f) : at(f));
  const edge = (s: number) => (olympian ? shade(light, -0.12) : immortal ? "#14070C" : shade(deep, s));
  const ornate = tier >= 6;
  const div = immortal ? 0 : division;
  const id = (k: string) => `rb-${uid}-${k}`;

  const s = [0.82, 0.88, 1, 1, 1, 1, 0.9, 0.9, 0.96][tier];
  const cy = ornate ? 66 : 58;

  // gradients are collected while building the shapes
  const defs: React.ReactNode[] = [];
  let gi = 0;
  const lin = (c1: string, c2: string, dir: "h" | "d" | "v" = "h") => {
    const gid = id(`g${gi++}`);
    const [x2, y2] = dir === "h" ? [1, 0] : dir === "v" ? [0, 1] : [1, 1];
    defs.push(
      <linearGradient key={gid} id={gid} x1="0" y1="0" x2={x2} y2={y2}>
        <stop offset="0" stopColor={c1} />
        <stop offset="1" stopColor={c2} />
      </linearGradient>,
    );
    return `url(#${gid})`;
  };

  const parts: React.ReactNode[] = [];
  let k = 0;
  const poly = (p: P[], props: React.SVGProps<SVGPolygonElement>) => parts.push(<polygon key={k++} points={pts(p)} {...props} />);

  // glow (Platinum and up)
  if (tier >= 4) {
    const a = immortal ? 0.6 : ornate ? 0.3 : 0.2;
    parts.push(
      <circle key={k++} cx="60" cy="58" r={immortal ? 56 : 46} fill={light} opacity={a} filter={`url(#${id("b16")})`}>
        {immortal && <animate attributeName="opacity" values="0.35;0.75;0.35" dur="2.6s" repeatCount="indefinite" />}
      </circle>,
    );
    if (immortal) parts.push(<circle key={k++} cx="60" cy="58" r="34" fill={deep} opacity="0.55" filter={`url(#${id("b12")})`} />);
  }
  // rays (Immortal)
  if (immortal) {
    parts.push(
      <g key={k++} transform="translate(60 58)">
        <g>
          <animateTransform attributeName="transform" type="rotate" from="0" to="90" dur="10.4s" repeatCount="indefinite" />
          {Array.from({ length: 10 }, (_, r) => (
            <polygon key={r} points="-3,-30 0,-62 3,-30" fill={light} opacity="0.22" transform={`rotate(${r * 36})`} />
          ))}
        </g>
      </g>,
    );
  }
  // wings (Champion+)
  if (ornate) {
    const n = tier === 6 ? 3 : tier === 7 ? 4 : 5;
    for (let w = 0; w < n; w++) {
      const y = 30 + w * 11, reach = 20 + (n - w) * 5.5;
      const f: P[] = [[35, y], [35 - reach, y - 16 - (n - w) * 1.5], [35 - reach + 11, y - 2], [35 - reach + 6, y + 9], [37, y + 9]];
      for (const p of [f, mirror(f)])
        poly(p, { fill: lin(at(0.1 + w * 0.12), deep), stroke: edge(-0.15), strokeWidth: immortal ? 1.6 : 1.1, strokeLinejoin: "round" });
    }
  }
  // floating shards (Diamond)
  if (tier === 5) {
    for (const [[cx, cy2], r] of [[[22, 30], 7], [[14, 62], 5], [[20, 90], 6]] as [P, number][]) {
      const d: P[] = [[cx, cy2 - r * 1.5], [cx + r, cy2], [cx, cy2 + r * 1.5], [cx - r, cy2]];
      for (const p of [d, mirror(d)]) poly(p, { fill: lin(light, deep, "d"), stroke: "#fff", strokeOpacity: 0.55, strokeWidth: 1 });
    }
  }
  // side shards (Silver 1, Gold 2, Platinum 3 pairs)
  const pairs = tier === 2 ? 1 : tier === 3 ? 2 : tier === 4 ? 3 : 0;
  for (let p = 0; p < pairs; p++) {
    const y = 38 + p * 15, reach = 16 + (pairs - p) * 3;
    const sh: P[] = [[33, y], [33 - reach, y - 10], [33 - reach + 7, y + 4], [34, y + 12]];
    for (const q of [sh, mirror(sh)]) poly(q, { fill: lin(light, deep), stroke: shade(deep, -0.12), strokeWidth: 1.1, strokeLinejoin: "round" });
  }
  // drop shadow
  parts.push(<polygon key={k++} points={pts(OUTLINE)} transform="translate(0 3)" fill="#000" opacity="0.35" />);
  // division 3: edge glow
  if (div >= 3)
    parts.push(
      <polygon key={k++} points={pts(OUTLINE)} fill="none" stroke={light} strokeOpacity="0.6" strokeWidth="9" strokeLinejoin="round" filter={`url(#${id("b5")})`} />,
    );
  // crystal
  const facets: [P[], number][] =
    tier === 0
      ? [[[UL, TOP, BOT, LL], 0.15], [[TOP, UR, LR, BOT], 0.85]]
      : tier === 1
        ? [[[UL, TOP, T1, T3, LL], 0.1], [[TOP, UR, T2, T1], 0.3], [[T1, T2, T3], 0.45], [[UR, LR, T3, T2], 0.7], [[LL, BOT, LR, T3], 1]]
        : FACETS;
  const fstroke = immortal ? edge(0) : deep;
  for (const [p, f] of facets) poly(p, { fill: body(f), stroke: fstroke, strokeOpacity: 0.85, strokeWidth: tier === 0 ? 1 : 1.2, strokeLinejoin: "round" });
  if (tier >= 2)
    parts.push(<polyline key={k++} points={pts([UL, TOP, UR])} fill="none" stroke="#fff" strokeOpacity="0.6" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />);
  defs.push(
    <linearGradient key="ol" id={id("ol")} gradientUnits="userSpaceOnUse" x1="30" y1="14" x2="90" y2="106">
      <stop offset="0" stopColor={shade(light, 0.05)} />
      <stop offset="1" stopColor={shade(deep, -0.12)} />
    </linearGradient>,
    <radialGradient key="tb" id={id("tb")} gradientUnits="userSpaceOnUse" cx="60" cy="57" r="17">
      <stop offset="0" stopColor="#fff" stopOpacity="0.75" />
      <stop offset="1" stopColor="#fff" stopOpacity="0" />
    </radialGradient>,
  );
  parts.push(<polygon key={k++} points={pts(OUTLINE)} fill="none" stroke={`url(#${id("ol")})`} strokeWidth={tier <= 1 ? 2.2 : 3} strokeLinejoin="round" />);
  if (tier >= 4) parts.push(<polygon key={k++} points={pts([T1, T2, T3, T4])} fill={`url(#${id("tb")})`} />);
  // division 2+: inlay and shoulder studs
  if (div >= 2) {
    const inner = OUTLINE.map(([x, y]) => [60 + (x - 60) * 0.74, 60 + (y - 60) * 0.74] as P);
    parts.push(<polygon key={k++} points={pts(inner)} fill="none" stroke="#fff" strokeOpacity="0.55" strokeWidth="1.3" strokeLinejoin="round" />);
    for (const x of [27, 93])
      poly([[x, 31], [x + 4.5, 37], [x, 43], [x - 4.5, 37]], { fill: lin(shade(light, 0.12), deep, "d"), stroke: "#fff", strokeOpacity: 0.8, strokeWidth: 1 });
  }
  // division 3: bright edge and crest
  if (div >= 3) {
    parts.push(<polygon key={k++} points={pts(OUTLINE)} fill="none" stroke="#fff" strokeOpacity="0.85" strokeWidth="1.5" strokeLinejoin="round" />);
    poly(CREST, { fill: "#fff", fillOpacity: 0.8, stroke: deep, strokeOpacity: 0.7, strokeWidth: 0.9 });
  }
  // crown (Champion 3 points, Olympian / Immortal 5)
  if (ornate) {
    const n = tier === 6 ? 3 : 5;
    const left = 44, right = 76, base = 20, w = right - left;
    const c: P[] = [[left, base]];
    for (let q = 0; q < n; q++) {
      c.push([left + (w * q) / n, q === 0 ? base : base - 6]);
      c.push([left + (w * (q + 0.5)) / n, base - (q === Math.floor(n / 2) ? 17 : 12)]);
    }
    c.push([right, base - 6], [right, base]);
    poly(c, { fill: lin(light, deep, "v"), stroke: edge(-0.18), strokeWidth: immortal ? 1.8 : 1.2, strokeLinejoin: "round" });
    parts.push(<circle key={k++} cx="60" cy="12" r="2.2" fill="#fff" fillOpacity="0.9" />);
  }
  // beam (Olympian, Immortal)
  if (olympian || immortal) {
    const beam: P[] = [[60, 18], [66, 56], [60, 100], [54, 56]];
    poly(beam, { fill: "#fff", fillOpacity: 0.22 });
    poly(beam, { fill: light, fillOpacity: 0.35, filter: `url(#${id("b3")})` });
  }
  // Immortal: dark facets and a sweeping shimmer
  if (immortal) {
    for (const p of [[LL, BOT, LR, T3], [UR, LR, T3, T2]]) poly(p, { fill: "#000", fillOpacity: 0.55 });
    poly([T1, T2, T3, T4], { fill: "none", stroke: "#000", strokeOpacity: 0.7, strokeWidth: 1.6, strokeLinejoin: "round" });
    poly(CREST, { fill: "#000", fillOpacity: 0.6 });
    defs.push(
      <clipPath key="cl" id={id("cl")}>
        <polygon points={pts(OUTLINE)} />
      </clipPath>,
    );
    parts.push(
      <g key={k++} clipPath={`url(#${id("cl")})`}>
        <polygon points="-10,14 2,14 -28,106 -40,106" fill="#fff" fillOpacity="0.32">
          <animateTransform attributeName="transform" type="translate" from="0 0" to="140 0" dur="2.6s" repeatCount="indefinite" />
        </polygon>
      </g>,
    );
  }

  // division marks (outside the emblem's scale)
  const marks: React.ReactNode[] = [];
  if (div > 0) {
    for (let m = 0; m < 3; m++) {
      const x = 60 + (m - 1) * 13, y = 118;
      const d: P[] = [[x, y - 6], [x + 5, y], [x, y + 6], [x - 5, y]];
      marks.push(
        m < div ? (
          <polygon key={m} points={pts(d)} fill={lin(light, deep, "d")} stroke="#fff" strokeOpacity="0.7" strokeWidth="1" />
        ) : (
          <polygon key={m} points={pts(d)} fill="#000" fillOpacity="0.35" stroke={deep} strokeOpacity="0.7" strokeWidth="1" />
        ),
      );
    }
  }

  return (
    <svg viewBox="0 0 120 130" className={className} role="img" aria-label={title ?? `${t.name} rank`} overflow="visible">
      <defs>
        {[["b16", immortal ? 20 : 16], ["b12", 12], ["b5", 5], ["b3", 3]].map(([n, sd]) => (
          <filter key={n} id={id(n as string)} x="-50%" y="-50%" width="200%" height="200%">
            <feGaussianBlur stdDeviation={sd} />
          </filter>
        ))}
        {defs}
      </defs>
      <g transform={`translate(60 ${cy}) scale(${s}) translate(-60 -58)`}>{parts}</g>
      {marks}
    </svg>
  );
}
