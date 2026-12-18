# Spotter website

The landing page, a Next.js app exported as static files and published to GitHub Pages by
`.github/workflows/pages.yml` on every push to `main` that touches `website/`.

```sh
npm install
npm run dev          # http://localhost:3000
npm run build        # static export in out/
```

- Stack: Next.js (App Router, `output: "export"`), three.js via @react-three/fiber + drei (hero and rank
  crystals), GSAP ScrollTrigger (pinned phone story, theme ring, reveals), Lenis (smooth scroll).
- `NEXT_PUBLIC_BASE_PATH` sets the path prefix (the workflow passes `/spotter-app`); always build asset
  URLs with `asset()` / `shot()` from `src/lib/asset.ts`.
- Screenshots live in `public/shots` (WebP, 640 px wide), cut from the app's docs screenshots; the Spotter
  tiles in `public/spotters` are cut from `docs/store/shots/spotter-skins.png`.
