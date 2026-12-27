import { authHeaders } from "./grpc";
import { settingsClient, workoutClient } from "./workout-client";
import { exerciseName } from "./exercises";
import { WeightUnit } from "@/gen/workout/v1/settings_pb";
import type { DisplayUnit } from "./format";

// Plain view-model the dashboard renders. Both the live loader and the demo
// generator produce this shape, so the page never touches proto types.

export interface ProgressPoint {
  dateS: number;
  topWeightLb: number;
  topReps: number;
  e1rmLb: number;
  volumeLb: number;
  sets: number;
}

export interface ExerciseSeries {
  key: string;
  name: string;
  /** A bodyweight lift (by load style, as the core says): its maxes are rep
   *  maxes, a count of reps, not pounds — even with added weight. */
  bodyweight: boolean;
  points: ProgressPoint[]; // oldest first
}

export interface WorkoutRow {
  id: string;
  name: string;
  startS: number;
  durationS: number;
  restingS: number;
  volumeLb: number;
  topExercise: string;
  heaviestSetLb: number;
}

export interface DashboardData {
  unit: DisplayUnit;
  workoutCount: number;
  totalVolumeLb: number;
  sinceS: number;
  /** When the data was loaded: ranges end here, so a fresh load includes
   *  every workout it fetched. */
  nowS: number;
  exercises: ExerciseSeries[]; // most-improved first
  workouts: WorkoutRow[]; // newest first
}

export async function loadDashboardData(token: string): Promise<DashboardData> {
  const opts = authHeaders(token);
  const [progress, summaries, settings] = await Promise.all([
    workoutClient.getExerciseProgress({}, opts),
    workoutClient.listWorkoutSummaries({}, opts),
    // Unit preference is cosmetic — don't fail the dashboard over it.
    settingsClient.getSettings({}, opts).catch(() => null),
  ]);

  let unit: DisplayUnit = "lb";
  for (const s of settings?.settings ?? []) {
    if (s.setting.case === "weightUnit" && s.setting.value.unit === WeightUnit.KG) {
      unit = "kg";
    }
  }

  const exercises: ExerciseSeries[] = progress.exercises.map((ex) => ({
    key: ex.exercise,
    name: exerciseName(ex.exercise, ex.name),
    bodyweight: ex.bodyweight,
    points: ex.points.map((p) => ({
      dateS: Number(p.dateMs) / 1000,
      topWeightLb: p.topWeight,
      topReps: p.topReps,
      e1rmLb: p.estimatedMax,
      volumeLb: p.volume,
      sets: p.sets,
    })),
  }));

  const workouts: WorkoutRow[] = summaries.workouts
    .filter((w) => w.workout && w.summary)
    .map((w) => {
      const workout = w.workout!;
      const summary = w.summary!;
      const top = summary.exercises[0]; // sorted by volume, heaviest first
      return {
        id: workout.id,
        name: workout.name,
        startS: Number(workout.startedAtMs) / 1000,
        durationS: Number(summary.durationMs) / 1000,
        restingS: Number(summary.restingMs) / 1000,
        volumeLb: summary.totalVolume,
        topExercise: top ? exerciseName(top.exercise, top.name) : "—",
        heaviestSetLb: top?.heaviestSetWeight ?? 0,
      };
    });

  return {
    unit,
    workoutCount: progress.workoutCount,
    totalVolumeLb: progress.totalVolume,
    sinceS: Number(progress.sinceMs) / 1000,
    nowS: Math.floor(Date.now() / 1000),
    exercises,
    workouts,
  };
}
