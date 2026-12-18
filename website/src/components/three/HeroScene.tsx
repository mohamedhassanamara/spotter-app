"use client";

import { Suspense, useRef } from "react";
import { Canvas, useFrame, useThree } from "@react-three/fiber";
import { Environment, Float, Image, Lightformer, RoundedBox, Sparkles } from "@react-three/drei";
import { MathUtils, type Group } from "three";
import { Crystal } from "./Crystal";
import { TIERS } from "@/lib/tiers";
import { shot } from "@/lib/asset";

const W = 3.1;
const H = 6.6;

function Phone({ url, ...props }: { url: string } & React.ComponentProps<"group">) {
  return (
    <group {...props}>
      <RoundedBox args={[W, H, 0.34]} radius={0.46} smoothness={6}>
        <meshPhysicalMaterial color="#1b2333" metalness={0.85} roughness={0.28} clearcoat={1} clearcoatRoughness={0.15} />
      </RoundedBox>
      {/* side buttons */}
      <mesh position={[W / 2 + 0.01, 1.4, 0]}>
        <boxGeometry args={[0.06, 0.9, 0.12]} />
        <meshStandardMaterial color="#2a3446" metalness={0.9} roughness={0.3} />
      </mesh>
      <mesh position={[-W / 2 - 0.01, 1.7, 0]}>
        <boxGeometry args={[0.06, 0.5, 0.12]} />
        <meshStandardMaterial color="#2a3446" metalness={0.9} roughness={0.3} />
      </mesh>
      <Image url={url} scale={[W - 0.2, (W - 0.2) / 0.46]} radius={0.38} position={[0, 0, 0.176]} toneMapped={false} />
    </group>
  );
}

function Rig() {
  const main = useRef<Group>(null);
  const left = useRef<Group>(null);
  const right = useRef<Group>(null);
  const crystals = useRef<Group>(null);
  const { viewport, pointer } = useThree();
  const fit = Math.min(1.15, viewport.width / 9.5);

  useFrame((state, dt) => {
    const t = state.clock.elapsedTime;
    const intro = MathUtils.smootherstep(Math.min(1, t / 1.8), 0, 1);
    const p = Math.min(1.2, window.scrollY / window.innerHeight);
    const k = 1 - Math.pow(0.001, dt);

    if (main.current) {
      main.current.rotation.y = MathUtils.lerp(main.current.rotation.y, -0.32 + pointer.x * 0.35 + p * 0.9 + (1 - intro) * -2.4, k * 2);
      main.current.rotation.x = MathUtils.lerp(main.current.rotation.x, 0.08 - pointer.y * 0.18 - p * 0.25, k * 2);
      main.current.position.y = MathUtils.lerp(main.current.position.y, (1 - intro) * -9 + p * 2.2, k * 2);
    }
    if (left.current) {
      left.current.position.x = MathUtils.lerp(left.current.position.x, -3.3 * intro - p * 2.4, k);
      left.current.rotation.y = MathUtils.lerp(left.current.rotation.y, 0.5 + pointer.x * 0.2 + p * 0.4, k);
      left.current.position.y = MathUtils.lerp(left.current.position.y, -0.6 + (1 - intro) * -6 + p * 1.2, k);
    }
    if (right.current) {
      right.current.position.x = MathUtils.lerp(right.current.position.x, 3.3 * intro + p * 2.4, k);
      right.current.rotation.y = MathUtils.lerp(right.current.rotation.y, -0.5 + pointer.x * 0.2 - p * 0.4, k);
      right.current.position.y = MathUtils.lerp(right.current.position.y, -0.3 + (1 - intro) * -6 + p * 1.6, k);
    }
    if (crystals.current) {
      crystals.current.rotation.y = t * 0.08 + pointer.x * 0.2;
      crystals.current.scale.setScalar(intro);
    }
  });

  const picks = [0, 3, 4, 5, 6, 8];
  return (
    <group scale={fit}>
      <group ref={left} position={[-3.3, -0.6, -2.4]} scale={0.78}>
        <Phone url={shot("logger-done")} />
      </group>
      <group ref={right} position={[3.3, -0.3, -2.4]} scale={0.78}>
        <Phone url={shot("store")} />
      </group>
      <group ref={main}>
        <Float speed={1.6} rotationIntensity={0.15} floatIntensity={0.5}>
          <Phone url={shot("home-aurora")} />
        </Float>
      </group>
      <group ref={crystals}>
        {picks.map((ti, i) => {
          const ang = (i / picks.length) * Math.PI * 2;
          const r = 5.4;
          return (
            <Float key={ti} speed={2 + i * 0.3} floatIntensity={1.4} rotationIntensity={0.6}>
              <Crystal
                a={TIERS[ti].a}
                b={TIERS[ti].b}
                position={[Math.cos(ang) * r, Math.sin(ang * 2) * 2.2, Math.sin(ang) * r * 0.5 - 1]}
                scale={0.42}
                spin={0.6 + i * 0.1}
              />
            </Float>
          );
        })}
      </group>
      <Sparkles count={70} scale={[14, 10, 6]} size={2.4} speed={0.35} color="#7CF29C" opacity={0.7} />
      <Sparkles count={40} scale={[14, 10, 6]} size={2} speed={0.25} color="#B98CFF" opacity={0.6} />
    </group>
  );
}

export default function HeroScene({ active = true }: { active?: boolean }) {
  return (
    <Canvas
      frameloop={active ? "always" : "never"}
      dpr={[1, 1.8]}
      camera={{ position: [0, 0, 15], fov: 36 }}
      gl={{ antialias: true, alpha: true, powerPreference: "high-performance" }}
    >
      <ambientLight intensity={0.5} />
      <directionalLight position={[4, 6, 6]} intensity={1.6} />
      <pointLight position={[-6, 2, 4]} intensity={60} color="#7CF29C" />
      <pointLight position={[6, -2, 3]} intensity={60} color="#B98CFF" />
      <Suspense fallback={null}>
        <Rig />
        <Environment resolution={256}>
          <Lightformer intensity={2} position={[0, 5, -8]} scale={[12, 4, 1]} color="#ffffff" />
          <Lightformer intensity={3} position={[-6, 0, 2]} rotation-y={Math.PI / 2} scale={[8, 2, 1]} color="#7CF29C" />
          <Lightformer intensity={3} position={[6, 0, 2]} rotation-y={-Math.PI / 2} scale={[8, 2, 1]} color="#B98CFF" />
          <Lightformer intensity={1.5} position={[0, -6, 3]} rotation-x={-Math.PI / 2} scale={[10, 10, 1]} color="#5AB8FF" />
        </Environment>
      </Suspense>
    </Canvas>
  );
}
