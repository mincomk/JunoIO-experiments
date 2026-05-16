use jio_fw::state::{JunoState, StateCtx, Transition};

pub struct SuicideBurnManeuver {
    floor_agl: f32,
    armed: bool,
    burning: bool,
}

impl SuicideBurnManeuver {
    pub fn new(floor_agl: f32) -> Self {
        Self {
            floor_agl,
            armed: false,
            burning: false,
        }
    }

    pub fn is_complete(&self, ctx: &StateCtx<'_>) -> bool {
        ctx.craft()
            .map(|c| {
                c.state.vertical_speed >= -3.0 && c.state.altitude_agl <= self.floor_agl + 10.0
            })
            .unwrap_or(false)
    }
}

impl JunoState for SuicideBurnManeuver {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        if !self.armed {
            ctx.control.attitude_target(Some(0.0), Some(90.0));
            self.armed = true;
        }

        let Some(craft) = ctx.craft() else {
            return Transition::Stay;
        };
        let p = suicide_burn_predicate(&craft.state, self.floor_agl);

        jio_fw::plot::push("p (m)", ctx.now, p as f64);

        if self.burning && craft.state.vertical_speed > -5.0 {
            ctx.control.throttle(0.0);
        } else if p < 0.0 {
            ctx.control.throttle(1.0);
            self.burning = true;
        }

        Transition::Stay
    }
}

fn suicide_burn_predicate(state: &jio::State, floor_agl: f32) -> f32 {
    let a = (state.max_engine_thrust / state.mass) - state.gravity_acceleration_mag;
    let stop_t = -(state.vertical_speed / a);
    (state.altitude_agl - floor_agl) + state.vertical_speed * stop_t + 0.5 * a * stop_t * stop_t
}
