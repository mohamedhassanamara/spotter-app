export const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
export const asset = (p: string) => `${BASE}${p}`;
export const shot = (name: string) => asset(`/shots/${name}.webp`);
