"use client";

import { useRef } from "react";
import { useFrame } from "@react-three/fiber";
import type { Group } from "three";

/** A faceted rank crystal: an elongated octahedron with a ring, in a tier's two colors. */
export function Crystal({
  a,
  b,
  spin = 0.4,
  ...props
}: { a: string; b: string; spin?: number } & React.ComponentProps<"group">) {
  const ref = useRef<Group>(null);
  useFrame((_, dt) => {
    if (ref.current) ref.current.rotation.y += dt * spin;
  });
  return (
    <group {...props}>
      <group ref={ref}>
        <mesh scale={[0.78, 1.15, 0.78]}>
          <octahedronGeometry args={[1, 0]} />
          <meshPhysicalMaterial
            color={a}
            emissive={b}
            emissiveIntensity={0.35}
            metalness={0.35}
            roughness={0.12}
            clearcoat={1}
            clearcoatRoughness={0.05}
            flatShading
          />
        </mesh>
        <mesh scale={[0.46, 0.68, 0.46]}>
          <octahedronGeometry args={[1, 0]} />
          <meshBasicMaterial color={a} transparent opacity={0.9} />
        </mesh>
      </group>
      <mesh rotation={[Math.PI / 2.2, 0, 0]}>
        <torusGeometry args={[1.05, 0.025, 8, 64]} />
        <meshBasicMaterial color={b} transparent opacity={0.75} toneMapped={false} />
      </mesh>
    </group>
  );
}
