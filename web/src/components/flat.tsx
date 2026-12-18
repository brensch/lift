import type { ReactNode } from "react";
import { cn } from "@/lib/utils";

// The app's flat building blocks (app/lib/widgets/common/flat.dart) for the
// website: full-width sections split by hairlines, the content in a centred
// column so it reads on a phone and a desk.

/** The centred column every flat section's content sits in. */
function Column({ className, children }: { className?: string; children: ReactNode }) {
  return <div className={cn("max-w-xl mx-auto px-5", className)}>{children}</div>;
}

/** A heading over the rows under it. */
export function FlatHeading({ children }: { children: ReactNode }) {
  return <Column className="pt-6 pb-1 text-base font-bold text-text">{children}</Column>;
}

/** One full-width block, a hairline under it. */
export function FlatSection({ className, children }: { className?: string; children: ReactNode }) {
  return (
    <div className="border-b border-border">
      <Column className={cn("py-5", className)}>{children}</Column>
    </div>
  );
}

/** A full-width row: a label over a quieter line, whatever goes on the right. */
export function FlatRow({
  label,
  sub,
  right,
}: {
  label: ReactNode;
  sub?: ReactNode;
  right?: ReactNode;
}) {
  return (
    <div className="border-b border-border">
      <Column className="py-3.5 flex items-center justify-between gap-4">
        <div className="min-w-0">
          <div className="font-semibold text-text">{label}</div>
          {sub && <div className="text-sm text-muted mt-0.5">{sub}</div>}
        </div>
        {right}
      </Column>
    </div>
  );
}
