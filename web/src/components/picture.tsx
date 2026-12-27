import type { PictureFiles } from "@/content";
import { pictureUrl } from "@/lib/pictures";

/**
 * One of the synced pictures (scripts/sync-content.mjs), in the size the
 * screen needs. `sizes` is how wide it is on the page. It is fetched as it is
 * scrolled to, and holds its place until then. As AVIF, or for a browser that
 * can't draw that, WebP.
 */
export function Picture({
  picture,
  sizes,
  alt,
  className,
}: {
  picture: PictureFiles;
  sizes: string;
  alt: string;
  className?: string;
}) {
  const { width, height, files } = picture;
  const srcSet = (of: { file: string; width: number }[]) =>
    of.map((f) => `${pictureUrl(f.file)} ${f.width}w`).join(", ");
  const avif = files.flatMap((f) => (f.avif ? [{ file: f.avif, width: f.width }] : []));
  return (
    // No box of its own: the img is laid out as if it stood alone.
    <picture className="contents">
      {avif.length > 0 && <source type="image/avif" sizes={sizes} srcSet={srcSet(avif)} />}
      <img
        // Before src and srcSet: set after them, Safari fetches at once.
        loading="lazy"
        sizes={sizes}
        srcSet={srcSet(files)}
        src={pictureUrl(files[files.length - 1].file)}
        width={width}
        height={height}
        alt={alt}
        className={className}
      />
    </picture>
  );
}
