import type { ReactNode } from "react";
import { FlatHeading, FlatRow, FlatSection } from "@/components/flat";
import { WobblyText } from "@/components/wobbly-text";

// The privacy policy, laid out as the app is: full-width sections, each
// under its heading on the darker band, one point a row.

/** One point of a section: a row of quiet text. */
function Point({ children }: { children: ReactNode }) {
  return (
    <FlatSection className="py-3.5">
      <p className="m-0 text-muted leading-relaxed">{children}</p>
    </FlatSection>
  );
}

export function PrivacyPage() {
  return (
    <div className="pb-16">
      <FlatSection className="pt-10 pb-6 space-y-3">
        <h1 className="font-display text-3xl font-extrabold tracking-tight m-0">
          <WobblyText text="PRIVACY POLICY" seed={77} />
        </h1>
        <p className="m-0 text-sm text-muted">Effective date: February 20, 2026</p>
        <p className="m-0 text-lg leading-snug text-text">
          This policy explains what data Schlift collects, why we collect it, and how you can
          control or delete it.
        </p>
      </FlatSection>

      <FlatHeading>Data We Collect</FlatHeading>
      <FlatRow
        label="Account data"
        sub="Username, account creation time, and authentication credentials (for passkey login)."
      />
      <FlatRow
        label="Workout data"
        sub="Workouts, exercise groups, planned sets, completed sets, and related timestamps."
      />
      <FlatRow
        label="Optional device telemetry"
        sub="Heart-rate samples from supported wearable integrations."
      />
      <FlatRow
        label="Usage data"
        sub="Which screens of the app you open and for how long, linked to your account. It stays on our own server, is never shared with or sold to anyone, and is deleted when you delete your account."
      />
      <FlatRow
        label="Security data"
        sub="Session tokens and limited metadata needed to protect accounts and detect abuse. This includes whether sign-in attempts succeed and, when one fails on your device, the general reason (for example, that it was cancelled)."
      />

      <FlatHeading>How We Use Data</FlatHeading>
      <Point>
        Provide core functionality (saving workouts, syncing sessions, and powering progress/history
        views).
      </Point>
      <Point>Secure accounts and authenticate users through passkeys and session management.</Point>
      <Point>Operate and improve reliability of the service.</Point>
      <Point>
        See which parts of the app get used and where people get stuck, so we know what to fix.
      </Point>

      <FlatHeading>Data Sharing</FlatHeading>
      <Point>
        We do not sell your personal data. We only share data when required to run the service, meet
        legal obligations, or protect users and the platform.
      </Point>

      <FlatHeading>Data Retention</FlatHeading>
      <Point>
        We retain data while your account is active. You can request immediate deletion of your
        account and associated data at the{" "}
        <a href="/delete-account" className="text-text underline underline-offset-2">
          account deletion page
        </a>
        .
      </Point>

      <FlatHeading>Your Choices</FlatHeading>
      <Point>You can stop using the service at any time.</Point>
      <Point>
        You can delete your account and workout data permanently through the account deletion page.
      </Point>

      <FlatHeading>Contact</FlatHeading>
      <Point>For privacy requests, contact the Schlift project maintainer.</Point>
    </div>
  );
}
