import type { PictureFiles } from "@/content";
import { pictureUrl } from "@/lib/pictures";

/**
 * One of the synced pictures (scripts/sync-content.mjs), in the size the
 * screen needs. `sizes` is how wide it is on the page. It is fetched as it is
 * scrolled to, and holds its place until then.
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
  return (
    <img
      // Before src and srcSet: set after them, Safari fetches at once.
      loading="lazy"
      sizes={sizes}
      srcSet={files.map((f) => `${pictureUrl(f.file)} ${f.width}w`).join(", ")}
      src={pictureUrl(files[files.length - 1].file)}
      width={width}
      height={height}
      alt={alt}
      className={className}
    />
  );
}
