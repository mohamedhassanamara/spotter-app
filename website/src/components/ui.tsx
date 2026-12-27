import type { ReactNode } from "react";

/** A heading whose lines slide up out of a mask on scroll. Pass each line as a child array item. */
export function Lines({ as: Tag = "h2", lines, className }: { as?: "h1" | "h2"; lines: ReactNode[]; className?: string }) {
  return (
    <Tag data-lines className={className}>
      {lines.map((l, i) => (
        <span className="line" key={i}>
          <span>{l}</span>
        </span>
      ))}
    </Tag>
  );
}

export const AppleLogo = () => (
  <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden>
    <path d="M12.152 6.896c-.948 0-2.415-1.078-3.96-1.04-2.04.027-3.91 1.183-4.961 3.014-2.117 3.675-.546 9.103 1.519 12.09 1.013 1.454 2.208 3.09 3.792 3.039 1.52-.065 2.09-.987 3.935-.987 1.831 0 2.35.987 3.96.948 1.637-.026 2.676-1.48 3.676-2.948 1.156-1.688 1.636-3.325 1.662-3.415-.039-.013-3.182-1.221-3.22-4.857-.026-3.04 2.48-4.494 2.597-4.559-1.429-2.09-3.623-2.324-4.39-2.376-2-.156-3.675 1.09-4.61 1.09zM15.53 3.83c.843-1.012 1.4-2.427 1.245-3.83-1.207.052-2.662.805-3.532 1.818-.78.896-1.454 2.338-1.273 3.714 1.338.104 2.715-.688 3.559-1.701" />
  </svg>
);

export const PlayLogo = () => (
  <svg viewBox="0 0 24 24" aria-hidden>
    <path fill="#34A853" d="M3.609 1.814 13.792 12 3.61 22.186a.996.996 0 0 1-.61-.92V2.734a1 1 0 0 1 .609-.92z" />
    <path fill="#FBBC04" d="m17.698 9.509 2.807 1.626a1 1 0 0 1 0 1.73l-2.808 1.626L15.206 12l2.492-2.491z" />
    <path fill="#4285F4" d="m14.499 12.707 2.302 2.302-10.937 6.333 8.635-8.635z" />
    <path fill="#EA4335" d="M5.864 2.658 16.802 8.99l-2.303 2.303-8.635-8.635z" />
  </svg>
);

export const AndroidLogo = () => (
  <svg viewBox="0 0 24 24" fill="currentColor" aria-hidden>
    <path d="M17.6 9.48l1.84-3.18c.16-.31.04-.69-.26-.85a.637.637 0 0 0-.83.22l-1.88 3.24a11.43 11.43 0 0 0-8.94 0L5.65 5.67a.643.643 0 0 0-.87-.2c-.28.18-.37.54-.22.83L6.4 9.48A10.78 10.78 0 0 0 1 18h22a10.78 10.78 0 0 0-5.4-8.52zM7 15.25a1.25 1.25 0 1 1 0-2.5 1.25 1.25 0 0 1 0 2.5zm10 0a1.25 1.25 0 1 1 0-2.5 1.25 1.25 0 0 1 0 2.5z" />
  </svg>
);

export function StoreBadges({ dark = false }: { dark?: boolean }) {
  return (
    <div className="stores">
      <a className={`store${dark ? " dark" : ""}`} href="#soon" aria-label="Coming soon on the App Store">
        <span className="soon-tag">Soon</span>
        <AppleLogo />
        <span>
          <small>Coming soon on the</small>
          <b>App Store</b>
        </span>
      </a>
      <a className="store dark" href="#soon" aria-label="Coming soon on Google Play">
        <span className="soon-tag">Soon</span>
        <PlayLogo />
        <span>
          <small>Coming soon on</small>
          <b>Google Play</b>
        </span>
      </a>
    </div>
  );
}
