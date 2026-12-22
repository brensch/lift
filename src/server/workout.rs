use super::*;

// ── Workout Service ──
//
// Reads for the web, answered by the core from the account the phone syncs —
// the same code the phone runs to answer them itself.

#[derive(Clone)]
pub struct ServerWorkoutService {
    pub db: ServerDb,
}

#[tonic::async_trait]
impl WorkoutService for ServerWorkoutService {
    async fn list_workout_summaries(
        &self,
        request: Request<ListWorkoutSummariesRequest>,
    ) -> Result<Response<ListWorkoutSummariesResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "ListWorkoutSummaries", %user_id, "request");
        Ok(Response::new(
            read_api(&self.db, &user_id, |call| call.list_workout_summaries()).await?,
        ))
    }

    async fn get_exercise_progress(
        &self,
        request: Request<GetExerciseProgressRequest>,
    ) -> Result<Response<GetExerciseProgressResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "GetExerciseProgress", %user_id, "request");
        Ok(Response::new(
            read_api(&self.db, &user_id, |call| call.get_exercise_progress()).await?,
        ))
    }

    async fn list_heart_rates(
        &self,
        request: Request<ListHeartRatesRequest>,
    ) -> Result<Response<ListHeartRatesResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        info!(rpc = "ListHeartRates", %user_id, "request");
        let workout_ids = self
            .db
            .heart_rate_workouts(&user_id)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(ListHeartRatesResponse { workout_ids }))
    }

    async fn get_heart_rates(
        &self,
        request: Request<GetHeartRatesRequest>,
    ) -> Result<Response<GetHeartRatesResponse>, Status> {
        /// Most workouts a call: a phone fills in years of them in turns.
        const MOST: usize = 50;
        let user_id = authed_user_id(&request, &self.db).await?;
        let workout_ids = request.into_inner().workout_ids;
        if workout_ids.len() > MOST {
            return Err(Status::invalid_argument(format!(
                "at most {MOST} workouts a call"
            )));
        }
        info!(rpc = "GetHeartRates", %user_id, workouts = workout_ids.len(), "request");
        let beats = self
            .db
            .heart_rates(&user_id, &workout_ids)
            .await
            .map_err(internal_error)?;
        let heart_rates = beats
            .into_iter()
            .map(|b| {
                let samples: Vec<WorkoutHeartRatePoint> = b
                    .t_ms
                    .iter()
                    .zip(&b.bpm)
                    .map(|(&sampled_at_ms, &bpm)| WorkoutHeartRatePoint {
                        sampled_at_ms,
                        bpm: f32::from(bpm),
                    })
                    .collect();
                let recorded =
                    schlift_core::events::HeartRateRecorded::new(&b.workout_id, &samples);
                RecordedHeartRate {
                    workout_id: b.workout_id,
                    start_ms: recorded.start_ms,
                    gaps_ms: recorded.gaps_ms,
                    bpm_changes: recorded.bpm_changes,
                }
            })
            .collect();
        Ok(Response::new(GetHeartRatesResponse { heart_rates }))
    }

    async fn get_workout_heart_rate(
        &self,
        request: Request<GetWorkoutHeartRateRequest>,
    ) -> Result<Response<GetWorkoutHeartRateResponse>, Status> {
        let user_id = authed_user_id(&request, &self.db).await?;
        let workout_id = request.into_inner().workout_id;
        info!(rpc = "GetWorkoutHeartRate", %user_id, %workout_id, "request");
        let beats = self
            .db
            .workout_heart_rate(&user_id, &workout_id)
            .await
            .map_err(internal_error)?;
        Ok(Response::new(GetWorkoutHeartRateResponse {
            samples: beats
                .map(|b| {
                    b.t_ms
                        .iter()
                        .zip(&b.bpm)
                        .map(|(&sampled_at_ms, &bpm)| WorkoutHeartRatePoint {
                            sampled_at_ms,
                            bpm: f32::from(bpm),
                        })
                        .collect()
                })
                .unwrap_or_default(),
        }))
    }
}
