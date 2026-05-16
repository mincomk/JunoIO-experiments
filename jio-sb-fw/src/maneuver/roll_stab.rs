use jio_fw::{
    pid::Pid,
    state::{JunoState, StateCtx, Transition},
};

pub struct RollStabManeuver {
    pid_roll: Pid,
    target_roll: f32,
}

impl RollStabManeuver {
    pub fn new(target_roll: f32) -> Self {
        Self {
            pid_roll: Pid::new(0.5, 0.0, 0.0),
            target_roll,
        }
    }

    pub fn is_complete(&self, _ctx: &StateCtx<'_>) -> bool {
        false
    }
}

impl JunoState for RollStabManeuver {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        let Some(craft) = ctx.craft().cloned() else {
            return Transition::Stay;
        };

        let control_roll =
            self.pid_roll
                .update(craft.state.side_slip, self.target_roll, ctx.now);
        ctx.control.roll(control_roll.output);

        Transition::Stay
    }
}
