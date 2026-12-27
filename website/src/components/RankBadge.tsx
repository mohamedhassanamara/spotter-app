/**
 * The app's rank emblem, drawn by the app itself (EmblemPainter → public/ranks, see tool/website_art.sh), so it never differs from it.
 * The picture has room around the emblem for its wings, wreath and glow: the image is wider than its box and hangs out of it evenly.
 */
import { TIERS } from "@/lib/tiers";
import { asset } from "@/lib/asset";

export function RankBadge({ tier, division = 3, title }: { tier: number; division?: number; title?: string }) {
  const name = TIERS[tier].name;
  return (
    <span className="rb">
      <img src={asset(`/ranks/${name.toLowerCase()}-${tier === 8 ? 1 : division}.webp`)} alt={title ?? `${name} rank`} width={360} height={390} decoding="async" />
    </span>
  );
}
