use super::*;
use crate::connect::{service_name, Connect};

// ── Connections Service ──
//
// The app's "Connected apps": which training apps a person's workouts go
// to, connecting one (a sign-in at Strava, a key for intervals.icu) and
// letting it go. The sending itself is src/connect's.

#[derive(Clone)]
pub struct ServerConnectionsService {
    pub db: ServerDb,
    pub connect: Connect,
}

fn service(raw: i32) -> Result<&'static str, Status> {
    ConnectedService::try_from(raw)
        .ok()
        .and_then(service_name)
        .ok_or_else(|| Status::invalid_argument("no such service"))
}

#[tonic::async_trait]
impl ConnectionsService for ServerConnectionsService {
    async fn list_connections(
        &self,
        request: Request<ListConnectionsRequest>,
    ) -> Result<Response<ListConnectionsResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let connections = self.connect.list(&user_id).await.map_err(internal_error)?;
        Ok(Response::new(ListConnectionsResponse { connections }))
    }

    async fn start_connection(
        &self,
        request: Request<StartConnectionRequest>,
    ) -> Result<Response<StartConnectionResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let service = service(request.into_inner().service)?;
        info!(rpc = "StartConnection", %user_id, service, "request");
        if service != crate::connect::STRAVA {
            return Err(Status::invalid_argument("connected with a key"));
        }
        let url = self
            .connect
            .start_strava(&user_id)
            .map_err(Status::failed_precondition)?;
        Ok(Response::new(StartConnectionResponse { url }))
    }

    async fn connect_with_key(
        &self,
        request: Request<ConnectWithKeyRequest>,
    ) -> Result<Response<ConnectWithKeyResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let req = request.into_inner();
        let service = service(req.service)?;
        info!(rpc = "ConnectWithKey", %user_id, service, "request");
        if service != crate::connect::INTERVALS {
            return Err(Status::invalid_argument("connected by signing in"));
        }
        let connection = self
            .connect
            .connect_intervals(&user_id, &req.account_id, &req.key)
            .await
            .map_err(|error| {
                info!(rpc = "ConnectWithKey", %user_id, %error, "not connected");
                Status::invalid_argument(error)
            })?;
        Ok(Response::new(ConnectWithKeyResponse {
            connection: Some(connection),
        }))
    }

    async fn disconnect(
        &self,
        request: Request<DisconnectRequest>,
    ) -> Result<Response<DisconnectResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let service = service(request.into_inner().service)?;
        info!(rpc = "Disconnect", %user_id, service, "request");
        self.connect
            .disconnect(&user_id, service)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(DisconnectResponse {}))
    }
}
