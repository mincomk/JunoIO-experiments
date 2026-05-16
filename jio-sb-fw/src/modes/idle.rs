use jio_fw::state::{JunoState, Script, StateCtx, Transition};

pub struct IdleState {
    script: Script,
}

impl IdleState {
    pub fn new() -> Self {
        let script = Script::new()
            .act(|ctx| {
                ctx.control.display("Idle", 2.0);
                ctx.control.yaw(0.0);
                ctx.control.pitch(0.0);
                ctx.control.roll(0.0);
            })
            .wait(0.1);
        Self { script }
    }
}

impl Default for IdleState {
    fn default() -> Self {
        Self::new()
    }
}

impl JunoState for IdleState {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        self.script.step(ctx)
    }
}
