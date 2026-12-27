import { createClient } from "@connectrpc/connect";
import { AdminService } from "@/gen/workout/v1/analytics_pb";
import { transport } from "./grpc";

export const adminClient = createClient(AdminService, transport);
