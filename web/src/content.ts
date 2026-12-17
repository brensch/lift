// Every word on the landing page comes from store/listing.yaml, via
// scripts/sync-content.mjs → src/generated/content.json. Edit the YAML, not
// the components.
import content from "./generated/content.json";
import latest from "./generated/latest.json";

export type Testimonial = { quote: string; name: string };
/** A picture's own size, and the files it is served from
 *  (components/picture.tsx). */
export type PictureFiles = {
  width: number;
  height: number;
  files: { file: string; width: number }[];
};
export type Screenshot = {
  picture: PictureFiles;
  /** A watch slide's Apple Watch capture, if it has one. */
  applePicture: PictureFiles | null;
  title: string;
  subtitle: string;
  device: "phone" | "watch";
};
export type Release = {
  version: string;
  /** YYYY-MM-DD. */
  date: string;
  changes: string[];
};
/** One line of the home page's mock bot chat. */
export type BotMessage =
  | { kind: "you"; text: string }
  | { kind: "bot"; text: string }
  | { kind: "tool"; tool: string; text: string };

export type Content = {
  name: string;
  tagline: string;
  promotionalText: string;
  /** Opening paragraphs of the store description. */
  about: string[];
  testimonialsHeading: string;
  testimonials: Testimonial[];
  otherFeatures: {
    heading: string;
    items: { label: string; text: string; picture: PictureFiles }[];
    // The rest, in words alone, under the pictured ones.
    more: string[];
  };
  website: Record<string, string>;
  botDemo: { title: string; messages: BotMessage[] };
  screenshots: Screenshot[];
  /** The sample dashboard, as the home page shows it. */
  dashboard: PictureFiles;
};

export const CONTENT = content as Content;

/** The newest release. Every one is in changelog.json, which only the
 *  /changes page loads: it is bigger than the rest of the content together. */
export const LATEST = latest as Release | null;

/** A site-only line from the `website:` section, or the key itself so a
 *  missing line is obvious on the page rather than silently blank. */
export function site(key: string): string {
  return CONTENT.website[key] ?? `[website.${key}]`;
}
