import { Link } from "react-router-dom";
import { WobblyText } from "@/components/wobbly-text";
import { Button } from "@/components/ui/button";
import { ArrowRight, ChevronDown } from "lucide-react";
import { useReveal } from "@/lib/useReveal";
import { formatReleaseDate } from "@/lib/format";
import { cn } from "@/lib/utils";
import { CONTENT, LATEST, site } from "@/content";
import { BotChat } from "@/components/bot-chat";
import { Picture } from "@/components/picture";
import { STATUS_BAR } from "@/lib/pictures";
import { ScrollStrip } from "@/components/scroll-strip";

// The page has no copy of its own: every string is store/listing.yaml (see
// src/content.ts). Layout only.

/** How many of the latest release's changes the home page shows. */
const WHATS_NEW_SHOWN = 6;

const APP_STORE = {
  url: "https://apps.apple.com/us/app/schlift/id6761754276",
  label: site("app_store_button"),
};
const PLAY_STORE = {
  url: "https://play.google.com/store/apps/details?id=com.brensch.schlift",
  label: site("play_store_button"),
};

const ua = typeof navigator !== "undefined" ? navigator.userAgent : "";
const isIOS =
  /iPhone|iPad|iPod/i.test(ua) ||
  // iPadOS 13+ reports as a Mac, so disambiguate with touch support.
  (typeof navigator !== "undefined" &&
    navigator.platform === "MacIntel" &&
    navigator.maxTouchPoints > 1);
const isAndroid = /Android/i.test(ua);

// Show the user's store if we can tell what they're on; otherwise show both.
const onPhone = isIOS || isAndroid;
const stores = isIOS ? [APP_STORE] : isAndroid ? [PLAY_STORE] : [APP_STORE, PLAY_STORE];

function Reveal({
  children,
  className,
  delay = 0,
}: {
  children: React.ReactNode;
  className?: string;
  delay?: number;
}) {
  const { ref, visible } = useReveal();
  return (
    <div
      ref={ref}
      className={cn(
        visible ? "animate-reveal-up motion-reduce:animate-none" : "opacity-0 translate-y-12",
        className,
      )}
      style={visible ? { animationDelay: `${delay}ms` } : undefined}
    >
      {children}
    </div>
  );
}

function StoreButtons({ size = "lg" }: { size?: "lg" | "default" }) {
  return (
    <div className="flex gap-3 flex-wrap justify-center">
      {stores.map((store) => (
        <a
          key={store.url}
          href={store.url}
          // On a phone the link hands over to the store's app. Not in a new
          // tab there: the browsers inside Instagram, TikTok and Facebook have
          // no tabs, and some do nothing when asked for one.
          target={onPhone ? undefined : "_blank"}
          rel="noopener noreferrer"
          className="no-underline"
        >
          <Button variant="primary" size={size} className="group">
            {store.label}
            <ArrowRight
              size={16}
              className="ml-2 transition-transform group-hover:translate-x-0.5"
            />
          </Button>
        </a>
      ))}
    </div>
  );
}

function Eyebrow({ children }: { children: React.ReactNode }) {
  return <p className="text-xs uppercase tracking-[0.2em] text-muted/60 mb-3">{children}</p>;
}

export function HomePage() {
  const { testimonials, otherFeatures, screenshots, botDemo } = CONTENT;
  // The store description's opening, whole: the about section says it.
  const about = CONTENT.about;

  return (
    <div className="flex flex-col overflow-hidden">
      {/* Hero */}
      <section className="relative flex flex-col items-center justify-center text-center px-5 min-h-[calc(100vh-4rem)]">
        <div className="pointer-events-none absolute inset-0 overflow-hidden">
          <div className="absolute -top-[30%] -left-[10%] w-[60vw] h-[60vw] rounded-full bg-ok/[0.05] blur-[120px]" />
        </div>

        <div className="relative z-10 flex flex-col items-center">
          <div className="opacity-0" style={{ animation: "fade-in 0.8s ease-out 0.1s forwards" }}>
            <h1 className="font-wordmark text-[clamp(3.5rem,11vw,8rem)] font-bold tracking-[-0.02em] leading-[0.85] m-0">
              <WobblyText text="SCHLIFT" seed={42} />
            </h1>
          </div>

          <p
            className="mt-7 font-display text-2xl md:text-3xl font-bold tracking-tight m-0 opacity-0"
            style={{ animation: "fade-in 0.8s ease-out 0.3s forwards" }}
          >
            {CONTENT.tagline}
          </p>

          <p
            className="mt-3 font-display text-xl md:text-2xl text-primary m-0 opacity-0"
            style={{ animation: "fade-in 0.8s ease-out 0.38s forwards" }}
          >
            {CONTENT.promotionalText}
          </p>

          <div
            className="mt-10 opacity-0"
            style={{ animation: "fade-in 0.8s ease-out 0.6s forwards" }}
          >
            <StoreButtons />
          </div>

          <p
            className="mt-4 text-xs tracking-wide uppercase text-muted/50 opacity-0"
            style={{ animation: "fade-in 0.8s ease-out 0.8s forwards" }}
          >
            {site("under_buttons")}
          </p>
        </div>

        <div
          className="absolute bottom-8 opacity-0"
          style={{ animation: "fade-in 1s ease-out 1.2s forwards" }}
        >
          <ChevronDown size={20} className="text-muted/30 animate-bounce" />
        </div>
      </section>

      {/* Screenshots — the store slides, same captions */}
      {screenshots.length > 0 && (
        <section className="mt-16 border-y border-border/50 bg-surface/30 pt-20">
          <Reveal delay={100}>
            <ScrollStrip
              // Room below for the pictures' shadows, which the scroller
              // would otherwise clip; the section's rule is where they end.
              className="flex gap-6 overflow-x-auto snap-x snap-mandatory pb-20"
              style={{
                scrollbarWidth: "none",
                // Line the first slide up with the heading's left edge (the
                // 64rem content column) and let the rest run off to the right.
                paddingInline: "max(1.25rem, calc((100vw - 64rem) / 2 + 1.25rem))",
                scrollPaddingInline: "max(1.25rem, calc((100vw - 64rem) / 2 + 1.25rem))",
              }}
            >
              {screenshots.map((s) => (
                <figure
                  key={s.title}
                  className="snap-start shrink-0 w-[260px] sm:w-[300px] m-0 flex flex-col"
                >
                  {/* Room for a title on two lines and a subtitle under it, the
                      same under every slide, so a longer caption doesn't push
                      its picture lower than the rest. */}
                  <figcaption className="mb-5 min-h-[6rem] md:min-h-[6.5rem]">
                    <h3 className="font-display font-bold text-2xl md:text-3xl tracking-tight m-0">
                      {s.title}
                    </h3>
                    {s.subtitle && (
                      <p className="text-base text-muted leading-relaxed mt-1.5 mb-0">
                        {s.subtitle}
                      </p>
                    )}
                  </figcaption>
                  {s.device === "watch" ? (
                    // The watches one over the other, no frames: the round
                    // Wear OS capture, then the Apple Watch's rounded square.
                    <div className="flex-1 flex flex-col items-center justify-center gap-6">
                      {/* Each in a case as thick as the phones' frames. */}
                      <div className="w-[76%] rounded-full border border-border bg-surface p-2.5 shadow-[0_24px_64px_rgba(17,17,17,0.18)]">
                        <Picture
                          picture={s.picture}
                          sizes="(min-width: 640px) 206px, 176px"
                          alt={`${s.title}: Wear OS`}
                          className="block w-full h-auto rounded-full"
                        />
                      </div>
                      {s.applePicture && (
                        <div className="w-[66%] rounded-[2.6rem] border border-border bg-surface p-2.5 shadow-[0_24px_64px_rgba(17,17,17,0.18)]">
                          <Picture
                            picture={s.applePicture}
                            sizes="(min-width: 640px) 176px, 150px"
                            alt={`${s.title}: Apple Watch`}
                            className="block w-full h-auto rounded-[2rem]"
                          />
                        </div>
                      )}
                    </div>
                  ) : (
                    <div className="rounded-[2rem] border border-border bg-surface p-2 shadow-[0_24px_64px_rgba(17,17,17,0.18)]">
                      {/* The capture leaves its top for a status bar: the top
                          38 of its 1080 wide cut off (as the slides do), and the
                          Android one the Play slides have drawn over the rest. */}
                      <div className="relative overflow-hidden rounded-[1.6rem]">
                        <Picture
                          picture={s.picture}
                          sizes="(min-width: 640px) 282px, 242px"
                          alt={s.title}
                          className="block w-full h-auto mt-[-3.5185%]"
                        />
                        <img
                          src={STATUS_BAR}
                          alt=""
                          className="absolute inset-x-0 top-0 block w-full h-auto"
                        />
                      </div>
                    </div>
                  )}
                </figure>
              ))}
            </ScrollStrip>
          </Reveal>
        </section>
      )}

      {/* About — the opening of the store description */}
      <section className="max-w-3xl mx-auto px-5 py-24 w-full">
        <Reveal>
          <h2 className="font-display text-3xl md:text-5xl font-bold tracking-tight m-0 mb-8">
            {site("about_heading")}
          </h2>
          {about.map((p, i) => {
            // A paragraph of "- " lines is a list, as the stores show it.
            const lines = p.split("\n").map((l) => l.trim());
            if (lines.every((l) => l.startsWith("- "))) {
              return (
                <ul key={i} className="mt-6 mb-0 pl-5 text-lg leading-relaxed list-disc">
                  {lines.map((l) => (
                    <li key={l} className="mt-2">
                      {l.slice(2)}
                    </li>
                  ))}
                </ul>
              );
            }
            return (
              <p key={i} className={cn("text-lg leading-relaxed m-0", i > 0 && "mt-6")}>
                {p}
              </p>
            );
          })}
        </Reveal>
      </section>

      {/* The bot: connect it, and it writes the programme */}
      <div className="border-t border-border/50" />
      <section className="max-w-5xl mx-auto px-5 py-24 w-full grid grid-cols-1 md:grid-cols-[1fr_1.15fr] gap-12 items-center">
        <Reveal>
          <Eyebrow>{site("bot_eyebrow")}</Eyebrow>
          <h2 className="font-display text-3xl md:text-5xl font-bold tracking-tight m-0">
            {site("bot_heading")}
          </h2>
          <p className="mt-5 text-lg text-muted leading-relaxed whitespace-pre-line">
            {site("bot_text").trim()}
          </p>
          <div className="mt-8">
            <Link to="/bot" className="no-underline">
              <Button variant="primary" size="lg" className="group">
                {site("bot_button")}
                <ArrowRight
                  size={16}
                  className="ml-2 transition-transform group-hover:translate-x-0.5"
                />
              </Button>
            </Link>
          </div>
          <p className="mt-4 text-sm text-muted/70">{site("bot_works_with")}</p>
        </Reveal>
        <Reveal delay={120}>
          <BotChat title={botDemo.title} messages={botDemo.messages} />
        </Reveal>
      </section>

      {/* Testimonials */}
      {testimonials.length > 0 && (
        <section className="border-t border-border/50 bg-surface/30 py-24 px-5">
          <div className="max-w-5xl mx-auto">
            <Reveal>
              <h2 className="font-display text-3xl md:text-4xl font-bold tracking-tight m-0 mb-10">
                {CONTENT.testimonialsHeading}
              </h2>
            </Reveal>
            <div className="grid grid-cols-1 md:grid-cols-3 gap-5">
              {testimonials.map((t, i) => (
                <Reveal key={t.name} delay={i * 100}>
                  <blockquote className="m-0 h-full border border-border rounded-2xl bg-surface p-7 flex flex-col">
                    <p className="font-display text-xl font-bold tracking-tight leading-snug m-0 flex-1">
                      “{t.quote}”
                    </p>
                    <footer className="mt-6 text-sm text-muted">— {t.name}</footer>
                  </blockquote>
                </Reveal>
              ))}
            </div>
          </div>
        </section>
      )}

      {/* Other features — its own section */}
      {otherFeatures.items.length > 0 && (
        <section className="border-t border-border/50 py-24 px-5">
          <div className="max-w-5xl mx-auto">
            <Reveal>
              <h2 className="font-display text-3xl md:text-4xl font-bold tracking-tight m-0 mb-10 max-w-2xl">
                {otherFeatures.heading}
              </h2>
            </Reveal>
            {/* A box each, as on the store's "Much more" slide: the same
                picture, a rule, the name and what it does. */}
            <ul className="list-none p-0 m-0 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-5">
              {otherFeatures.items.map((item, i) => (
                <li key={i} className="min-w-0">
                  <Reveal
                    delay={(i % 4) * 80}
                    className="h-full flex flex-col border border-border rounded-2xl bg-surface overflow-hidden"
                  >
                    <Picture
                      picture={item.picture}
                      sizes="(min-width: 1024px) 230px, (min-width: 640px) 50vw, 100vw"
                      alt=""
                      className="block w-full aspect-[960/760] object-contain border-b border-border"
                    />
                    <div className="p-5">
                      <h3 className="font-display text-lg font-bold m-0">{item.label}</h3>
                      <p className="m-0 mt-2 text-muted leading-relaxed">{item.text}</p>
                    </div>
                  </Reveal>
                </li>
              ))}
            </ul>
            {otherFeatures.more.length > 0 && (
              <Reveal>
                {/* And the rest, in words: the description's bullets after
                    the pictured ones. */}
                {/* Two columns that each run down on their own, not rows. */}
                <ul className="mt-10 m-0 pl-5 md:columns-2 gap-x-14 max-w-5xl text-lg leading-relaxed list-disc marker:text-primary">
                  {otherFeatures.more.map((line, i) => (
                    <li key={i} className="mb-3 break-inside-avoid">
                      {line}
                    </li>
                  ))}
                </ul>
              </Reveal>
            )}
          </div>
        </section>
      )}

      {/* Companion dashboard */}
      <section className="border-t border-border/50 py-24 px-5">
        <div className="max-w-5xl mx-auto grid grid-cols-1 md:grid-cols-2 gap-12 items-center">
          <Reveal>
            <h2 className="font-display text-3xl md:text-4xl font-bold tracking-tight m-0">
              {site("companion_heading")}
            </h2>
            <p className="mt-5 text-muted leading-relaxed max-w-md">{site("companion_text")}</p>
            <div className="mt-7 flex gap-3 flex-wrap">
              <Link to="/demo" className="no-underline">
                <Button variant="primary" className="group">
                  {site("companion_demo_button")}
                  <ArrowRight
                    size={16}
                    className="ml-2 transition-transform group-hover:translate-x-0.5"
                  />
                </Button>
              </Link>
              <Link to="/login" className="no-underline">
                <Button>{site("companion_signin_button")}</Button>
              </Link>
            </div>
          </Reveal>

          <Reveal delay={120}>
            {/* The dashboard itself, small, in a browser window: a capture
                of /demo (make web-preview). */}
            <Link
              to="/demo"
              aria-label={site("companion_demo_button")}
              className="group block border border-border rounded-2xl bg-surface overflow-hidden no-underline transition-transform hover:-translate-y-1"
            >
              <div className="flex items-center gap-1.5 px-3.5 py-2.5 border-b border-border">
                {[0, 1, 2].map((dot) => (
                  <span key={dot} className="w-2.5 h-2.5 rounded-full bg-border" />
                ))}
                <span className="ml-3 flex-1 rounded-md bg-background px-3 py-1 font-mono text-[0.7rem] text-muted truncate">
                  schlift.com/dashboard
                </span>
              </div>
              <Picture
                picture={CONTENT.dashboard}
                sizes="(min-width: 768px) 488px, 100vw"
                alt=""
                className="block w-full h-auto"
              />
            </Link>
          </Reveal>
        </div>
      </section>

      {/* What's new — the latest release, from the change log */}
      {LATEST && (
        <section className="border-t border-border/50 bg-surface/30 py-20 px-5">
          <div className="max-w-5xl mx-auto grid grid-cols-1 md:grid-cols-5 gap-10">
            <Reveal className="md:col-span-2">
              <Eyebrow>{site("whats_new_heading")}</Eyebrow>
              <h2 className="font-display text-3xl font-bold tracking-tight m-0">
                {LATEST.version}
              </h2>
              <p className="mt-2 text-sm text-muted">{formatReleaseDate(LATEST.date)}</p>
            </Reveal>
            <Reveal delay={100} className="md:col-span-3">
              <ul className="list-none p-0 m-0 space-y-3">
                {LATEST.changes.slice(0, WHATS_NEW_SHOWN).map((line, i) => (
                  <li key={i} className="text-muted leading-relaxed">
                    {line}
                  </li>
                ))}
              </ul>
              <Link
                to="/changes"
                className="group mt-6 inline-flex items-center text-sm font-semibold text-text no-underline hover:underline"
              >
                {site("whats_new_all_button")}
                <ArrowRight
                  size={14}
                  className="ml-1.5 transition-transform group-hover:translate-x-0.5"
                />
              </Link>
            </Reveal>
          </div>
        </section>
      )}

      {/* Final CTA */}
      <section className="relative py-28 px-5 text-center overflow-hidden">
        <div className="pointer-events-none absolute inset-0">
          <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[60vw] h-[30vw] rounded-full bg-ok/[0.06] blur-[100px]" />
        </div>
        <Reveal className="relative z-10">
          <h2 className="font-display text-4xl md:text-5xl font-bold tracking-tight m-0">
            {site("cta_heading")}
          </h2>
          <p className="mt-4 text-muted max-w-sm mx-auto leading-relaxed">{site("cta_text")}</p>
          <div className="mt-8">
            <StoreButtons />
          </div>
        </Reveal>
      </section>
    </div>
  );
}
