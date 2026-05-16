use jio_fw::{
    pid::Pid,
    state::{JunoState, StateCtx, Transition},
};

pub struct LandingManeuver {
    pid: Pid,
    target_vspeed: f32,
    armed: bool,
}

impl LandingManeuver {
    pub fn new(target_vspeed: f32) -> Self {
        Self {
            pid: Pid::new(0.015, 0.005, 0.0),
            target_vspeed,
            armed: false,
        }
    }

    pub fn is_complete(&self, ctx: &StateCtx<'_>) -> bool {
        ctx.craft().map(|c| c.state.grounded).unwrap_or(false)
    }
}

impl JunoState for LandingManeuver {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        if !self.armed {
            ctx.control.activation_group(8, true);
            ctx.control.throttle(0.0);
            self.armed = true;
        }

        let Some(craft) = ctx.craft() else {
            return Transition::Stay;
        };

        let vspeed = craft.state.vertical_speed;
        let sample = self.pid.update(vspeed, self.target_vspeed, ctx.now);
        ctx.control.throttle(sample.output);

        jio_fw::plot::push("vspeed error", ctx.now, (vspeed - self.target_vspeed) as f64);
        jio_fw::plot::push("throttle", ctx.now, sample.output as f64);

        Transition::Stay
    }
}
