use jio::HeadingLockMode;
use jio_fw::state::{JunoState, StateCtx, Transition};

pub struct DecelerateManeuver {
    target_speed: f32,
    armed: bool,
}

impl DecelerateManeuver {
    pub fn new(target_speed: f32) -> Self {
        Self {
            target_speed,
            armed: false,
        }
    }

    pub fn is_complete(&self, ctx: &StateCtx<'_>) -> bool {
        ctx.craft()
            .map(|c| c.state.surface_speed < self.target_speed)
            .unwrap_or(false)
    }
}

impl JunoState for DecelerateManeuver {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        if !self.armed {
            ctx.control.throttle(0.0);
            ctx.control.brake(1.0);
            ctx.control.heading_lock(HeadingLockMode::Prograde);
            self.armed = true;
        }
        Transition::Stay
    }
}
