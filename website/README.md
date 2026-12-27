# Spotter website

The landing page, a Next.js app exported as static files and published to GitHub Pages by
`.github/workflows/pages.yml` on every push to `main` that touches `website/`.

```sh
npm install
npm run dev          # http://localhost:3000
npm run build        # static export in out/
```

- Stack: Next.js (App Router, `output: "export"`), CSS 3D transforms (hero stage, theme ring, card tilt),
  GSAP ScrollTrigger (pinned phone story, theme ring, scroll-driven hero), Lenis (smooth scroll). No WebGL.
- Rank badges, Engine forms, achievement badges, Spotters, chests and seasons (`public/ranks`, `engine`, `achievements`, `spotters`, `seasons`) are drawn by the
  app itself: `tool/website_art.sh art` in the repo root writes them again after the app's art changes.
- Reveals use `data-reveal` (CSS `translate` + IntersectionObserver), so they never clash with transforms.
- `NEXT_PUBLIC_BASE_PATH` sets the path prefix (the workflow passes `/spotter-app`); always build asset
  URLs with `asset()` / `shot()` from `src/lib/asset.ts`.
- Screenshots live in `public/shots` (WebP, 640 px wide): `tool/website_art.sh shots` takes most of them from the app with made-up
  training in it. The logger, plates, summary, widgets and Watch ones come from simulators running the demo app
  (`tool/demo/main_demo.dart`).
