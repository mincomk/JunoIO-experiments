use jio_fw::{
    math::angle_difference_deg,
    pid::Pid,
    state::{JunoState, StateCtx, Transition},
};

pub struct CruiseManeuver {
    pid_altitude: Pid,
    pid_vspeed: Pid,
    target_altitude: f32,
    target_heading: f32,
}

impl CruiseManeuver {
    pub fn new(target_altitude: f32, target_heading: f32) -> Self {
        Self {
            pid_altitude: Pid::new(0.5, 0.0, 0.0),
            pid_vspeed: Pid::new(0.5, 0.0, 0.0),
            target_altitude,
            target_heading,
        }
    }

    pub fn is_complete(&self, _ctx: &StateCtx<'_>) -> bool {
        false
    }
}

impl JunoState for CruiseManeuver {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        let tolerance = 30.0;

        let Some(craft) = ctx.craft().cloned() else {
            return Transition::Stay;
        };

        let control_alt =
            self.pid_altitude
                .update(craft.state.altitude_asl, self.target_altitude, ctx.now);
        let control_vspeed =
            self.pid_vspeed
                .update(craft.state.vertical_speed, control_alt.output, ctx.now);

        let pitch_control = control_vspeed.output.clamp(-10.0, 10.0);

        let mg_ft =
            craft.state.mass * craft.state.gravity_acceleration_mag / craft.state.max_engine_thrust;
        let required_pitch = mg_ft.asin().to_degrees() + pitch_control;
        let required_pitch = required_pitch.clamp(-tolerance, tolerance);

        ctx.control
            .attitude_target(Some(self.target_heading), Some(required_pitch));

        let heading_error = angle_difference_deg(craft.state.heading, self.target_heading).abs();
        let pitch_error = angle_difference_deg(craft.state.pitch, required_pitch).abs();

        if heading_error < tolerance && pitch_error < tolerance {
            ctx.control.throttle(1.0);
        } else {
            ctx.control.throttle(0.0);
        }

        Transition::Stay
    }
}
