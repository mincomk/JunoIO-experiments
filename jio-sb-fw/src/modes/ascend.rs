use jio_fw::state::{JunoState, Script, StateCtx, Transition};

pub struct AscendState {
    script: Script,
}

impl AscendState {
    pub fn new() -> Self {
        let script = Script::new()
            .act(|ctx| {
                ctx.control.display("Ascending", 2.0);
                ctx.control.stage(); // detach
            })
            .wait(0.8)
            .act(|ctx| {
                ctx.control.stage(); // engine
                ctx.control.throttle(1.0);
            })
            .wait(0.3)
            .act(|ctx| {
                ctx.control.throttle(0.0);
            })
            .wait(1.0);
        Self { script }
    }
}

impl Default for AscendState {
    fn default() -> Self {
        Self::new()
    }
}

impl JunoState for AscendState {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        self.script.step(ctx)
    }
}
