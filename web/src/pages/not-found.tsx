import { Link } from "react-router-dom";
import { Button } from "@/components/ui/button";
import { site } from "@/content";

/** An address that isn't a page. The server says so too, with a 404
 *  (deploy/Caddyfile). */
export function NotFoundPage() {
  return (
    <div className="max-w-2xl mx-auto px-5 py-24 text-center">
      <h1 className="font-display text-3xl font-extrabold tracking-tight m-0">
        {site("not_found_heading")}
      </h1>
      <p className="mt-4 mb-8 text-muted leading-relaxed">{site("not_found_text")}</p>
      <Link to="/" className="no-underline">
        <Button variant="primary" size="lg">
          {site("not_found_button")}
        </Button>
      </Link>
    </div>
  );
}
