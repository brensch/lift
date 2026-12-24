import { useState } from "react";
import { Check, Copy, ExternalLink } from "lucide-react";
import { Button } from "@/components/ui/button";
import { site } from "@/content";
import { useInBrowser } from "@/lib/use-in-browser";

// Connecting an AI over MCP, as the app has it (ConnectAiSteps in
// app/lib/widgets/connect_ai.dart): a button that adds Schlift to Claude,
// and one that copies the connector's address for any other AI. The OAuth
// side is src/mcp; the consent page it sends people to is /connect.

/** Claude's page for adding a custom connector, filled in with this one. */
const addToClaude = (mcpUrl: string) =>
  `https://claude.ai/customize/connectors?${new URLSearchParams({
    modal: "add-custom-connector",
    connectorName: "Schlift",
    connectorUrl: mcpUrl,
  })}`;

export function ConnectBot() {
  // The MCP endpoint, on whichever host served this page (dev or prod).
  const origin = useInBrowser(() => window.location.origin, "https://schlift.com");
  const mcpUrl = `${origin}/api/mcp`;
  const [copied, setCopied] = useState(false);
  const [shown, setShown] = useState(false);
  async function copy() {
    try {
      await navigator.clipboard.writeText(mcpUrl);
      setCopied(true);
    } catch {
      // No clipboard (an old browser, or not https): show it to select.
      setShown(true);
    }
  }
  const Icon = copied ? Check : Copy;
  return (
    <div className="max-w-md text-center">
      <a href={addToClaude(mcpUrl)} target="_blank" rel="noreferrer" className="no-underline">
        <Button variant="primary" size="lg" className="w-full">
          <ExternalLink size={18} className="mr-2" />
          {site("bot_claude")}
        </Button>
      </a>
      <p className="mt-2 mb-0 text-lg font-bold text-primary">{site("bot_claude_free")}</p>
      <Button size="lg" className="mt-3 w-full" onClick={copy}>
        <Icon size={18} className="mr-2" />
        {site("bot_other")}
      </Button>
      {shown && <p className="mt-2 mb-0 font-mono text-sm break-all select-all">{mcpUrl}</p>}
      <p className="mt-1 mb-0 text-sm text-muted">{site("bot_other_note")}</p>
    </div>
  );
}
