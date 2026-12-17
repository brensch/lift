//! Body weight and body measurements.

use super::*;

/// The heaviest body weight recorded, in kg: past anyone's.
const MAX_BODY_WEIGHT_KG: f32 = 650.0;

impl<'a> Call<'a> {
    // ── Body weight ──

    /// A body weight, as the request says (`RecordBodyWeightRequest`):
    /// recorded unless it is one already held, or (`if_newer`) one measured
    /// no later than the account's latest. Health's weight is read on
    /// opening the app and at each workout's start, so this is what keeps
    /// a reading that hasn't changed from being recorded again.
    pub fn record_body_weight(
        &mut self,
        req: RecordBodyWeightRequest,
    ) -> Result<RecordBodyWeightResponse, CoreError> {
        let weight_kg = req.weight_kg;
        if !weight_kg.is_finite() || weight_kg <= 0.0 || weight_kg > MAX_BODY_WEIGHT_KG {
            return Err(CoreError::InvalidArgument(
                "A body weight is more than 0 and at most 650 kg".into(),
            ));
        }
        let measured_at_ms = if req.measured_at_ms > 0 {
            req.measured_at_ms
        } else {
            self.now_ms
        };
        let readings = &self.account.body_weights;
        let stale = req.if_newer
            && readings
                .last()
                .is_some_and(|latest| measured_at_ms <= latest.measured_at_ms);
        let held = readings
            .iter()
            .any(|r| r.measured_at_ms == measured_at_ms && r.weight_kg == weight_kg);
        if stale || held {
            return Ok(RecordBodyWeightResponse { recorded: false });
        }
        self.record(Fact::BodyWeightMeasured(BodyWeightMeasured {
            weight_kg,
            measured_at_ms,
            from_health: req.from_health,
        }))?;
        Ok(RecordBodyWeightResponse { recorded: true })
    }

    // ── Body measurements ──

    /// Start measuring something, by the name and unit asked (trimmed).
    pub fn add_body_measure(
        &mut self,
        req: AddBodyMeasureRequest,
    ) -> Result<AddBodyMeasureResponse, CoreError> {
        let (name, unit) = (req.name.trim(), req.unit.trim());
        crate::account::check_measure(&self.account.measures, None, name, unit)?;
        let id = self.record(Fact::BodyMeasureAdded(BodyMeasureAdded {
            name: name.into(),
            unit: unit.into(),
        }))?;
        Ok(AddBodyMeasureResponse { id })
    }

    /// A body measure's name and unit, as asked (trimmed).
    pub fn edit_body_measure(
        &mut self,
        req: EditBodyMeasureRequest,
    ) -> Result<EditBodyMeasureResponse, CoreError> {
        let (name, unit) = (req.name.trim(), req.unit.trim());
        self.record(Fact::BodyMeasureEdited(BodyMeasureEdited {
            measure_id: req.id,
            name: name.into(),
            unit: unit.into(),
        }))?;
        Ok(EditBodyMeasureResponse {})
    }

    pub fn remove_body_measure(
        &mut self,
        req: RemoveBodyMeasureRequest,
    ) -> Result<RemoveBodyMeasureResponse, CoreError> {
        self.record(Fact::BodyMeasureRemoved(BodyMeasureRemoved {
            measure_id: req.id,
        }))?;
        Ok(RemoveBodyMeasureResponse {})
    }

    /// What was measured at one time: the body weight (as one entered) and
    /// the measures' values, all or none of them recorded.
    pub fn record_measurements(
        &mut self,
        req: RecordMeasurementsRequest,
    ) -> Result<RecordMeasurementsResponse, CoreError> {
        let measured_at_ms = if req.measured_at_ms > 0 {
            req.measured_at_ms
        } else {
            self.now_ms
        };
        let weighed = req.weight_kg != 0.0;
        if weighed
            && !(req.weight_kg.is_finite()
                && req.weight_kg > 0.0
                && req.weight_kg <= MAX_BODY_WEIGHT_KG)
        {
            return Err(CoreError::InvalidArgument(
                "A body weight is more than 0 and at most 650 kg".into(),
            ));
        }
        if !weighed && req.values.is_empty() {
            return Err(CoreError::InvalidArgument("Nothing was measured".into()));
        }
        // Every value checked before anything is recorded.
        let mut seen = BTreeSet::new();
        for v in &req.values {
            if !v.value.is_finite() {
                return Err(CoreError::InvalidArgument(
                    "A measurement is a number".into(),
                ));
            }
            if !self.account.measures.iter().any(|m| m.id == v.id) {
                return Err(CoreError::NotFound("No such measurement".into()));
            }
            if !seen.insert(v.id.as_str()) {
                return Err(CoreError::InvalidArgument(
                    "A measurement is taken once at a time".into(),
                ));
            }
        }
        if weighed {
            self.record(Fact::BodyWeightMeasured(BodyWeightMeasured {
                weight_kg: req.weight_kg,
                measured_at_ms,
                from_health: false,
            }))?;
        }
        if !req.values.is_empty() {
            self.record(Fact::BodyMeasured(BodyMeasured {
                measured_at_ms,
                values: req
                    .values
                    .into_iter()
                    .map(|v| BodyMeasuredValue {
                        measure_id: v.id,
                        value: v.value,
                    })
                    .collect(),
            }))?;
        }
        Ok(RecordMeasurementsResponse {})
    }
}

impl<'a> View<'a> {
    /// Everything else measured of the body, in the order it was added.
    pub fn get_body_measures(&self) -> GetBodyMeasuresResponse {
        GetBodyMeasuresResponse {
            measures: self.account.measures.clone(),
        }
    }

    /// Every body weight recorded, oldest first.
    pub fn get_body_weight(&self) -> GetBodyWeightResponse {
        GetBodyWeightResponse {
            readings: self.account.body_weights.clone(),
        }
    }
}
