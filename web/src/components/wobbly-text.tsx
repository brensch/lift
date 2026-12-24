import type { CSSProperties } from "react";
import { cn } from "@/lib/utils";

function seededRandom(seed: number) {
  let state = seed >>> 0;
  return function next() {
    state = (1664525 * state + 1013904223) >>> 0;
    return state / 4294967296;
  };
}

export function WobblyText({
  text,
  seed = 42,
  className = "",
  jumble = false,
}: {
  text: string;
  seed?: number;
  className?: string;
  /** Throw the letters about: tilts and hops you can see, for a big wordmark. */
  jumble?: boolean;
}) {
  const rng = seededRandom(seed);
  // Each letter its own way and distance, scaled to the text's size.
  const either = (min: number, max: number) => (rng() < 0.5 ? -1 : 1) * (min + rng() * (max - min));
  const letterStyle = (): CSSProperties =>
    jumble
      ? ({
          "--jumble-x": `${either(0.004, 0.012).toFixed(3)}em`,
          "--jumble-y": `${either(0.01, 0.025).toFixed(3)}em`,
          "--jumble-turn": `${either(1.5, 3.5).toFixed(1)}deg`,
          animationDuration: `${(10 + rng() * 6).toFixed(2)}s`,
          animationDelay: `${(rng() * -16).toFixed(2)}s`,
        } as CSSProperties)
      : {
          animation: `wobbly-move ${(10 + rng() * 8).toFixed(2)}s ease-in-out infinite`,
          animationDelay: `${(rng() * -18).toFixed(2)}s`,
        };
  return (
    <span className={className}>
      {/* The word whole, for what reads the page rather than looks at it. */}
      <span className="sr-only">{text}</span>
      <span aria-hidden>
        {Array.from(text, (letter, i) => (
          <span
            key={i}
            className={cn("inline-block", jumble && "wobbly-jumble")}
            style={letterStyle()}
          >
            {letter === " " ? "\u00A0" : letter}
          </span>
        ))}
      </span>
    </span>
  );
}
