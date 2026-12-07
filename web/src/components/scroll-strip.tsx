import { useEffect, useRef, useState, type ReactNode } from "react";
import { ChevronLeft, ChevronRight } from "lucide-react";

// A row that scrolls sideways, with a round button hovering over each end
// to move it along: the left one once it has moved off the start, the right
// one until it reaches the end.

const BUTTON =
  "absolute top-1/2 -translate-y-1/2 z-10 flex h-12 w-12 items-center justify-center rounded-full border border-border bg-surface/90 text-text shadow-[0_8px_24px_rgba(17,17,17,0.18)] backdrop-blur transition-opacity duration-200 hover:bg-surface cursor-pointer";

export function ScrollStrip({
  className,
  style,
  children,
}: {
  className?: string;
  style?: React.CSSProperties;
  children: ReactNode;
}) {
  const strip = useRef<HTMLDivElement>(null);
  const [left, setLeft] = useState(false);
  const [right, setRight] = useState(false);

  useEffect(() => {
    const el = strip.current;
    if (!el) return;
    // A few pixels' slack: snapping can stop just short of either end.
    const update = () => {
      setLeft(el.scrollLeft > 8);
      setRight(el.scrollLeft + el.clientWidth < el.scrollWidth - 8);
    };
    update();
    el.addEventListener("scroll", update, { passive: true });
    window.addEventListener("resize", update);
    return () => {
      el.removeEventListener("scroll", update);
      window.removeEventListener("resize", update);
    };
  }, []);

  // Most of a screen at a time, so the next pictures come fully in.
  const move = (direction: number) => {
    const el = strip.current;
    if (el) el.scrollBy({ left: direction * el.clientWidth * 0.8, behavior: "smooth" });
  };

  return (
    <div className="relative">
      <div ref={strip} className={className} style={style}>
        {children}
      </div>
      <button
        type="button"
        aria-label="Scroll left"
        onClick={() => move(-1)}
        className={`${BUTTON} left-4 md:left-8 ${left ? "opacity-100" : "opacity-0 pointer-events-none"}`}
      >
        <ChevronLeft size={22} />
      </button>
      <button
        type="button"
        aria-label="Scroll right"
        onClick={() => move(1)}
        className={`${BUTTON} right-4 md:right-8 ${right ? "opacity-100" : "opacity-0 pointer-events-none"}`}
      >
        <ChevronRight size={22} />
      </button>
    </div>
  );
}
