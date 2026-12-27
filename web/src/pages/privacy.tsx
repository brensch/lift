import type { ReactNode } from "react";

// The privacy policy: text, in one column.

function Heading({ children }: { children: ReactNode }) {
  return <h2 className="mt-10 mb-0 text-lg font-bold text-text">{children}</h2>;
}

/** A kind of data, and what it is. */
function Kind({ name, children }: { name: string; children: ReactNode }) {
  return (
    <p>
      <strong className="text-text">{name}:</strong> {children}
    </p>
  );
}

export function PrivacyPage() {
  return (
    <div className="max-w-2xl mx-auto px-5 py-12 leading-relaxed text-muted [&_p]:mt-3 [&_p]:mb-0">
      <h1 className="m-0 text-2xl font-bold text-text">Privacy policy</h1>
      <p>Effective date: December 27, 2026</p>
      <p>
        This policy explains what data Schlift collects, why we collect it, and how you can control
        or delete it.
      </p>

      <Heading>Data we collect</Heading>
      <Kind name="Account data">
        Username, account creation time, and authentication credentials (for passkey login).
      </Kind>
      <Kind name="Workout data">
        Workouts, exercise groups, planned sets, completed sets, and related timestamps.
      </Kind>
      <Kind name="Optional device telemetry">
        Heart-rate samples from supported wearable integrations.
      </Kind>
      <Kind name="Usage data">
        Which screens of the app you open and for how long, linked to your account. It stays on our
        own server, is never shared with or sold to anyone, and is deleted when you delete your
        account.
      </Kind>
      <Kind name="Errors">
        When something goes wrong, the app sends us the error from its log, with the app's version
        and the kind of phone (Android or iPhone), linked to your account. That includes errors
        expected in normal use, such as no signal or a prompt you declined. An error can name an
        exercise, a workout's ID or the message you were shown. We keep it for 30 days and a count
        of it for 180, and delete both when you delete your account. So we hear of problems, our own
        Discord channel gets an error's name, the app's version, the kind of phone and how many
        people it hit, never who.
      </Kind>
      <Kind name="AI assistants you connect">
        Which of our tools your assistant uses, when, how long they take and whether they work,
        linked to your account, and any feedback it sends us about them. Not what it asks for or is
        told. It stays on our own server and is deleted when you delete your account.
      </Kind>
      <Kind name="Security data">
        Session tokens and limited metadata needed to protect accounts and detect abuse. This
        includes whether sign-in attempts succeed and, when one fails on your device, the general
        reason (for example, that it was cancelled).
      </Kind>

      <Kind name="Bugs and feature requests">
        What you write, the photo if you add one, and the app's log of the last five minutes. They
        are deleted when you delete your account.
      </Kind>

      <Kind name="Motivational things you suggest">
        What you write. If it is accepted, everyone can be shown it with your username under it.
        They are deleted when you delete your account, but stay with workouts that were started with
        them.
      </Kind>

      <Heading>How we use data</Heading>
      <p>
        Provide core functionality (saving workouts, syncing sessions, and powering progress/history
        views).
      </p>
      <p>Secure accounts and authenticate users through passkeys and session management.</p>
      <p>Operate and improve reliability of the service.</p>
      <p>See which parts of the app get used and where people get stuck, so we know what to fix.</p>

      <Heading>Data sharing</Heading>
      <p>
        We do not sell your personal data. We only share data when required to run the service, meet
        legal obligations, or protect users and the platform.
      </p>
      <p>
        When you train with someone in the app you become gym bros. A gym bro, and an AI assistant
        they connect, can see your username, workouts, programme and progress, and any body weight
        or measurements you record, and can send you changes that you accept or decline. Your page
        in their app shows how your training is going: your estimated one-rep maxes, the calories
        you have burned, how long you have lifted, rested and yapped, your streaks and achievements,
        and how the two of you rest and train together. Some achievements show how many people you
        have trained with at once, that you were first on a new version of the app, or how you use
        the app, like opening its release notes; for those we keep which versions you have used,
        when you first opened the notes, when you first sent someone a few words, and when you
        changed your emoji. They see when you are training and which workout, and can send you a few
        words while you do, which are not kept. Your streaks and progress rank beside theirs on
        their leaderboard. Remove a gym bro in the app and they can no longer see any of it.
      </p>

      <Heading>Data retention</Heading>
      <p>
        We retain data while your account is active. You can request immediate deletion of your
        account and associated data at the{" "}
        <a href="/delete-account" className="text-text underline underline-offset-2">
          account deletion page
        </a>
        .
      </p>

      <Heading>Your choices</Heading>
      <p>You can stop using the service at any time.</p>
      <p>
        You can delete your account and workout data permanently through the account deletion page.
      </p>

      <Heading>Contact</Heading>
      <p>For privacy requests, contact the Schlift project maintainer.</p>
    </div>
  );
}
