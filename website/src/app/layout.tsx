import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import "./globals.css";

const display = localFont({
  src: [
    { path: "../fonts/Oxanium-Bold.woff2", weight: "700" },
    { path: "../fonts/Oxanium-ExtraBold.woff2", weight: "800" },
  ],
  variable: "--font-display",
  display: "swap",
});

const body = localFont({
  src: [
    { path: "../fonts/Barlow-Regular.woff2", weight: "400" },
    { path: "../fonts/Barlow-Medium.woff2", weight: "500" },
    { path: "../fonts/Barlow-SemiBold.woff2", weight: "600" },
  ],
  variable: "--font-body",
  display: "swap",
});

export const metadata: Metadata = {
  title: "Spotter — Lift honest. Rank up.",
  description:
    "Spotter is a gamified strength and cardio app for iPhone and Android. A coach that suggests every set, cardio plans that run on your watch, an Ego Meter that punishes ego lifting, nine rank tiers, a Spotter buddy with a wardrobe, and a store you pay for with sweat. Coming soon.",
  openGraph: {
    title: "Spotter — Lift honest. Rank up.",
    description: "The training partner that tells you what to lift, calls out your ego and turns honest reps into ranks. Coming soon to iPhone and Android.",
    type: "website",
  },
};

export const viewport: Viewport = {
  themeColor: "#090C12",
  width: "device-width",
  initialScale: 1,
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" className={`${display.variable} ${body.variable}`}>
      <body>{children}</body>
    </html>
  );
}
