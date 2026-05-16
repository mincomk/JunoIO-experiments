use jio_fw::state::{JunoState, Script, Transition};

use crate::modes::{
    ascend::AscendState, cruise::CruiseState, descend::DescendState, idle::IdleState,
};

pub fn flight_plan() -> Script {
    let s = Script::new();
    let s = run_state(s, IdleState::new());
    let s = run_state(s, AscendState::new());
    let s = run_state(s, CruiseState::new());
    run_state(s, DescendState::new())
}

fn run_state(script: Script, mut state: impl JunoState) -> Script {
    let mut inited = false;
    script.wait_until(move |ctx| {
        if !inited {
            state.init(ctx);
            inited = true;
        }
        matches!(state.step(ctx), Transition::Done)
    })
}
