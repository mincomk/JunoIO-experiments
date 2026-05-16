use jio::HeadingLockMode;
use jio_fw::{
    math::{angle_difference_deg, effective_h_pitch, heading_pitch_to_yaw_pitch},
    pid::Pid,
    state::{JunoState, StateCtx, Transition},
};

pub struct ChangeHeadingManeuver {
    target_heading: f32,
    target_pitch: f32,
    pitch_pid: Pid,
    yaw_pid: Pid,
    pitch_rate_pid: Pid,
    yaw_rate_pid: Pid,
    armed: bool,
    last_heading_err: f32,
    last_pitch_err: f32,
    last_bank: f32,
}

impl ChangeHeadingManeuver {
    pub fn new(target_heading: f32, target_pitch: f32) -> Self {
        Self {
            target_heading,
            target_pitch,
            pitch_pid: Pid::new(4.0, 2.0 / 100.0, 3.0),
            yaw_pid: Pid::new(4.0, 2.0, 3.0),
            pitch_rate_pid: Pid::new(0.5 / 100.0, 0.0, 0.1 / 100.0),
            yaw_rate_pid: Pid::new(0.5 / 100.0, 0.0, 0.1 / 100.0),
            armed: false,
            last_heading_err: f32::INFINITY,
            last_pitch_err: f32::INFINITY,
            last_bank: f32::INFINITY,
        }
    }

    pub fn set_target(&mut self, heading: f32, pitch: f32) {
        self.target_heading = heading;
        self.target_pitch = pitch;
    }

    pub fn is_complete(&self, _ctx: &StateCtx<'_>) -> bool {
        self.last_heading_err.abs() < 2.0 && self.last_pitch_err.abs() < 2.0
    }
}

impl JunoState for ChangeHeadingManeuver {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        let Some(craft) = ctx.craft().cloned() else {
            return Transition::Stay;
        };

        ctx.control.brake(0.0);
        ctx.control.heading_lock(HeadingLockMode::None);

        let h_pitch = effective_h_pitch(craft.state.heading, craft.state.pitch);
        let h_pitch_target = effective_h_pitch(self.target_heading, self.target_pitch);

        let heading_error = angle_difference_deg(craft.state.heading, self.target_heading);
        let h_pitch_error = angle_difference_deg(h_pitch, h_pitch_target);

        let (yaw_error, pitch_error) =
            heading_pitch_to_yaw_pitch(heading_error, h_pitch_error, craft.state.bank_angle);

        let yaw_c = self.yaw_pid.update_by_error(yaw_error, ctx.now);
        let pitch_c = self.pitch_pid.update_by_error(pitch_error, ctx.now);

        let angular_vel = craft.state.angular_velocity;
        let yaw_rate = angular_vel.y;
        let pitch_rate = angular_vel.x;

        let yaw_rate_c = self.yaw_rate_pid.update(yaw_rate, yaw_c.output, ctx.now);
        let pitch_rate_c = self
            .pitch_rate_pid
            .update(pitch_rate, pitch_c.output, ctx.now);

        jio_fw::plot::push("hdg_err", ctx.now, heading_error as f64);
        jio_fw::plot::push("pitch_err", ctx.now, pitch_error as f64);

        ctx.control.yaw(-yaw_rate_c.output);
        ctx.control.pitch(-pitch_rate_c.output);

        self.last_heading_err = heading_error;
        self.last_pitch_err = pitch_error;
        self.last_bank = craft.state.bank_angle;

        Transition::Stay
    }
}
