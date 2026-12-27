import { createClient } from "@connectrpc/connect";
import { SettingsService } from "@/gen/workout/v1/settings_pb";
import { WorkoutService } from "@/gen/workout/v1/workout_pb";
import { transport } from "./grpc";

export const settingsClient = createClient(SettingsService, transport);
export const workoutClient = createClient(WorkoutService, transport);
