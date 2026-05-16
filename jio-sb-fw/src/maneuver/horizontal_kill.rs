use jio::Craft;
use jio_fw::{
    math::horizontal_dir_heading,
    state::{JunoState, StateCtx, Transition},
};

use super::change_heading::ChangeHeadingManeuver;

pub struct HorizontalKillManeuver {
    kill_start_speed: f32,
    complete_speed: f32,
    aligner: ChangeHeadingManeuver,
}

impl HorizontalKillManeuver {
    pub fn new(kill_start_speed: f32, complete_speed: f32) -> Self {
        Self {
            kill_start_speed,
            complete_speed,
            aligner: ChangeHeadingManeuver::new(0.0, 0.0),
        }
    }

    pub fn is_complete(&self, ctx: &StateCtx<'_>) -> bool {
        ctx.craft()
            .map(|c| c.state.horizontal_speed < self.complete_speed)
            .unwrap_or(false)
    }
}

impl JunoState for HorizontalKillManeuver {
    fn step(&mut self, ctx: &mut StateCtx<'_>) -> Transition {
        let Some(craft) = ctx.craft().cloned() else {
            return Transition::Stay;
        };

        let kill_rate = if craft.state.horizontal_speed > self.kill_start_speed {
            1.0
        } else {
            craft.state.horizontal_speed / self.kill_start_speed
        };

        jio_fw::plot::push("kill_rate", ctx.now, kill_rate as f64);

        let horizontal_max_accel = ((craft.state.max_engine_thrust / craft.state.mass).powi(2)
            - craft.state.gravity_acceleration_mag.powi(2))
        .sqrt();

        let throttle = throttle_for_net_accel(
            net_accel(
                kill_rate,
                horizontal_max_accel,
                craft.state.gravity_acceleration_mag,
            ),
            &craft,
        );

        let pitch = calculate_pitch(
            kill_rate,
            horizontal_max_accel,
            craft.state.gravity_acceleration_mag,
        );

        let eff_heading = -horizontal_dir_heading(
            craft.state.surface_velocity,
            craft.state.nav_east,
            craft.state.nav_north,
        );

        ctx.control.throttle(throttle);
        self.aligner.set_target(eff_heading, pitch);
        self.aligner.step(ctx);

        Transition::Stay
    }
}

#[inline]
fn net_accel(kill_rate: f32, horizontal_max_accel: f32, g: f32) -> f32 {
    (kill_rate.powi(2) * horizontal_max_accel.powi(2) + g.powi(2)).sqrt()
}

#[inline]
fn throttle_for_net_accel(net_accel: f32, craft: &Craft) -> f32 {
    net_accel * craft.state.mass / craft.state.max_engine_thrust
}

#[inline]
fn calculate_pitch(kill_rate: f32, horizontal_max_accel: f32, g: f32) -> f32 {
    (g / (kill_rate * horizontal_max_accel)).atan().to_degrees()
}
