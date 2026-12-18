"use client";

import { Suspense, useRef } from "react";
import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { Environment, Lightformer, Sparkles } from "@react-three/drei";
import { MathUtils, type Group } from "three";
import { Crystal } from "./Crystal";
import { TIERS } from "@/lib/tiers";

/** Nine tier crystals in a row; they rise one after another as `progress.current` goes 0 → 1. */
function Row({ progress }: { progress: { current: number } }) {
  const { viewport, pointer } = useThree();
  const refs = useRef<(Group | null)[]>([]);
  const spacing = Math.min(1.9, viewport.width / 9.6);
  const size = spacing * 0.36;

  useFrame((state, dt) => {
    const k = 1 - Math.pow(0.002, dt);
    const p = progress.current;
    refs.current.forEach((g, i) => {
      if (!g) return;
      const local = MathUtils.clamp(p * 1.6 - i * 0.07, 0, 1);
      const e = MathUtils.smootherstep(local, 0, 1);
      const targetY = -3.5 + e * (3.5 + (i - 4) * 0.12) + Math.sin(state.clock.elapsedTime * 1.4 + i) * 0.08;
      g.position.y = MathUtils.lerp(g.position.y, targetY, k * 3);
      g.scale.setScalar(MathUtils.lerp(g.scale.x, size * (0.55 + e * 0.45 + i * 0.03), k * 3));
      g.rotation.x = pointer.y * 0.2;
    });
  });

  return (
    <group>
      {TIERS.map((t, i) => (
        <group
          key={t.name}
          ref={(el) => {
            refs.current[i] = el;
          }}
          position={[(i - 4) * spacing, -3.5, 0]}
          scale={size * 0.5}
        >
          <Crystal a={t.a} b={t.b} spin={0.5 + i * 0.06} />
        </group>
      ))}
      <Sparkles count={60} scale={[viewport.width, 4, 3]} size={2} speed={0.3} color="#FFD25E" opacity={0.5} />
    </group>
  );
}

export default function RankScene({ progress, active = true }: { progress: { current: number }; active?: boolean }) {
  return (
    <Canvas frameloop={active ? "always" : "never"} dpr={[1, 1.8]} camera={{ position: [0, 0, 10], fov: 35 }} gl={{ alpha: true, antialias: true }}>
      <ambientLight intensity={0.6} />
      <directionalLight position={[3, 5, 6]} intensity={1.8} />
      <pointLight position={[0, -3, 4]} intensity={40} color="#FFD25E" />
      <Suspense fallback={null}>
        <Row progress={progress} />
        <Environment resolution={128}>
          <Lightformer intensity={2.5} position={[0, 4, -6]} scale={[12, 3, 1]} />
          <Lightformer intensity={2} position={[-5, 0, 3]} rotation-y={Math.PI / 2} scale={[6, 2, 1]} color="#A6F5CF" />
          <Lightformer intensity={2} position={[5, 0, 3]} rotation-y={-Math.PI / 2} scale={[6, 2, 1]} color="#DDBDEB" />
        </Environment>
      </Suspense>
    </Canvas>
  );
}
