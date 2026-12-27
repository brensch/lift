import { createClient } from "@connectrpc/connect";
import { AssistantService } from "@/gen/workout/v1/assistant_pb";
import { transport } from "./grpc";

export const assistantClient = createClient(AssistantService, transport);
