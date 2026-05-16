use jio_fw::state::{JunoState, Script, StateCtx, Transition};

use crate::maneuver::{
    horizontal_kill::HorizontalKillManeuver, landing::LandingManeuver,
    suicide_burn::SuicideBurnManeuver,
};

pub struct DescendState {
    script: Script,
}

impl DescendState {
    pub fn new() -> Self {
        let mut killer = HorizontalKillManeuver::new(100.0, 0.5);
        let mut faller = SuicideBurnManeuver::new(15.0);
        let mut lander = LandingManeuver::new(-1.0);

        let script = Script::new()
            .act(|ctx| {
                ctx.control.display("Killing Horizontal Velocity", 2.0);
            })
            .wait_until(move |ctx| {
                killer.step(ctx);
                killer.is_complete(ctx)
            })
            .act(|ctx| {
                ctx.control.throttle(0.0);
                ctx.control.display("Falling", 2.0);
            })
            .wait_until(move |ctx| {
                faller.step(ctx);
                faller.is_complete(ctx)
            })
            .act(|ctx| {
                ctx.control.display("Entering landing", 2.0);
            })
            .wait_until(move |ctx| {
                lander.step(ctx);
                lander.is_complete(ctx)
            })
            .act(|ctx| {
                ctx.control.throttle(0.0);
                ctx.control.display("Landed!", 5.0);
            });
        Self { script }
    }
}

impl Default for DescendState {
    fn default() -> Self {
        Self::new()
    }
}

impl JunoState for DescendState {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        self.script.step(ctx)
    }
}
