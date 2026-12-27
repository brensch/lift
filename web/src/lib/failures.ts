import type { FailureStat } from "@/gen/workout/v1/analytics_pb";

// How the admin page says what fails in the app.

type Failure = Omit<FailureStat, "$typeName" | "$unknown">;

/** The versions something failed in, in the order the server gives: newest first. */
export function failureVersions(failures: Pick<Failure, "appVersion">[]): string[] {
  return [...new Set(failures.map((f) => f.appVersion))];
}

/** "PlatformException: invalid_sound", or where nothing was thrown, a dash. */
export function failureKind(kind: string): string {
  return kind.replaceAll(":", ": ") || "–";
}

/** Where in the app's code it came from, when the app could tell. */
export function failurePlace({ file, line }: Pick<Failure, "file" | "line">): string {
  return file ? `${file}:${line}` : "";
}

const PLATFORMS: Record<string, string> = { android: "Android", ios: "iPhone" };

export function failurePlatforms(platforms: string[]): string {
  return platforms.map((p) => PLATFORMS[p] ?? (p || "unknown")).join(", ");
}

/** What a version's rows are, with those that needn't be fixed left out unless asked for. */
export function failuresOf<F extends Pick<Failure, "appVersion" | "expected">>(
  failures: F[],
  version: string,
  withExpected: boolean,
): F[] {
  return failures.filter((f) => f.appVersion === version && (withExpected || !f.expected));
}
