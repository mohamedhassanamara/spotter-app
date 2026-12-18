"use client";

import { useState } from "react";
import { asset } from "@/lib/asset";

const CHARS = [
  { id: "blob", name: "Blob" },
  { id: "robot", name: "Robo" },
  { id: "coach", name: "Coach" },
] as const;

const SKINS = [
  { id: "original", name: "Original", perk: "Your everyday buddy. Dress it with gear from the store.", price: "Free", rar: "Base", c: "#7CF29C" },
  { id: "gilded", name: "Gilded", perk: "Lucky: one workout in four finds +10 to +40 credits.", price: "2,000", rar: "Legendary", c: "#FFC145" },
  { id: "cosmic", name: "Cosmic", perk: "Stargazer: +10% XP on every workout.", price: "2,200", rar: "Legendary", c: "#8E7BFF" },
  { id: "phoenix", name: "Phoenix", perk: "Rebirth: a free streak shield every week.", price: "2,800", rar: "Legendary", c: "#FF8A3D" },
  { id: "tycoon", name: "Tycoon", perk: "Earns 1 credit an hour while you're away, up to 8 a day.", price: "3,500", rar: "Legendary", c: "#E0B44C" },
];

function tilt(e: React.PointerEvent<HTMLElement>) {
  const el = e.currentTarget;
  const r = el.getBoundingClientRect();
  const x = (e.clientX - r.left) / r.width - 0.5;
  const y = (e.clientY - r.top) / r.height - 0.5;
  el.style.transform = `perspective(900px) rotateY(${x * 18}deg) rotateX(${-y * 18}deg) translateY(-6px)`;
}
function untilt(e: React.PointerEvent<HTMLElement>) {
  e.currentTarget.style.transform = "";
}

export default function SpotterPicker() {
  const [ch, setCh] = useState<(typeof CHARS)[number]["id"]>("blob");
  return (
    <div>
      <div className="chars" role="tablist" aria-label="Character">
        {CHARS.map((c) => (
          <button key={c.id} role="tab" aria-selected={ch === c.id} className={ch === c.id ? "on" : ""} onClick={() => setCh(c.id)}>
            {c.name}
          </button>
        ))}
      </div>
      <div className="skins">
        {SKINS.map((s, i) => (
          <article
            className="skin"
            key={s.id}
            style={{ ["--c" as string]: s.c }}
            onPointerMove={tilt}
            onPointerLeave={untilt}
            data-reveal
          >
            <span className="rar">{s.rar}</span>
            <div className="art">
              <img className="idle" src={asset(`/spotters/${ch}-${s.id}.webp`)} alt={`${s.name} ${ch}`} loading="lazy" />
              <img className="hy" src={asset(`/spotters/${ch}-${s.id}-hyped.webp`)} alt="" loading="lazy" />
            </div>
            <h3>{s.name}</h3>
            <p>{s.perk}</p>
            <span className="price">
              {i > 0 && <span className="coin">C</span>}
              {s.price}
            </span>
          </article>
        ))}
      </div>
    </div>
  );
}
