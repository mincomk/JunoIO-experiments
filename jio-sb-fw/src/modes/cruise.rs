use jio_fw::state::{JunoState, Script, StateCtx, Transition};

use crate::maneuver::{
    change_heading::ChangeHeadingManeuver, cruise::CruiseManeuver, decelerate::DecelerateManeuver,
};

pub struct CruiseState {
    script: Script,
}

impl CruiseState {
    pub fn new() -> Self {
        let mut cruiser = CruiseManeuver::new(3500.0, 0.0);
        let mut decelerator = DecelerateManeuver::new(400.0);
        let mut heading = ChangeHeadingManeuver::new(180.0, 0.0);

        let script = Script::new()
            .act(|ctx| {
                ctx.control.display("Cruising", 2.0);
            })
            .loop_wait(5.0, move |ctx| {
                cruiser.step(ctx);
            })
            .act(|ctx| {
                ctx.control.display("Decelerating", 2.0);
            })
            .wait_until(move |ctx| {
                decelerator.step(ctx);
                decelerator.is_complete(ctx)
            })
            .act(|ctx| {
                ctx.control.display("Heading change", 2.0);
            })
            .wait_until(move |ctx| {
                heading.step(ctx);
                heading.is_complete(ctx)
            });
        Self { script }
    }
}

impl Default for CruiseState {
    fn default() -> Self {
        Self::new()
    }
}

impl JunoState for CruiseState {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        self.script.step(ctx)
    }
}
