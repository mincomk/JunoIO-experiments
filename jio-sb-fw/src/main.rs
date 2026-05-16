mod maneuver;
mod mission;
mod modes;

use jio::{Client, Control};
use jio_fw::plot::{PlotGroup, run_plot_window};
use jio_fw::state::{Executor, StateCtx};
use tokio::runtime::Builder;

fn main() {
    let mut pg = PlotGroup::new(2_000);

    pg.channel("AGL");
    pg.channel("ASL");
    pg.channel("vspeed (m/s)");
    pg.channel("p (m)");
    pg.channel("vspeed error");
    pg.channel("throttle");
    pg.channel("kill_rate");

    pg.channel("hdg_err");
    pg.channel("pitch_err");
    pg.channel("roll_err");

    pg.subplot("Altitude")
        .xlabel("t (s)")
        .ylabel("m")
        .ymin(0.0)
        .ymax(4000.0)
        .line("AGL")
        .line("ASL");
    pg.subplot("Vertical Speed")
        .xlabel("t (s)")
        .ylabel("m/s")
        .line("vspeed (m/s)");
    pg.subplot("PID")
        .xlabel("t (s)")
        .ymin(-180.0)
        .ymax(180.0)
        .line("hdg_err")
        .line("pitch_err")
        .line("roll_err");
    pg.subplot("Kill Rate")
        .xlabel("t (s)")
        .ylabel("m")
        .ymin(-0.2)
        .ymax(1.2)
        .line("kill_rate");

    pg.install();

    let executor = Executor::new(mission::flight_plan());
    run_plot_window("jio-sb-fw", pg, move || {
        let rt = Builder::new_current_thread()
            .enable_all()
            .build()
            .expect("tokio runtime");
        if let Err(e) = rt.block_on(run_loop(executor)) {
            eprintln!("flight loop error: {e}");
        }
    });
}

async fn run_loop(mut executor: Executor) -> jio::Result<()> {
    let mut client = Client::connect().await?;
    let mut control = Control::default();

    loop {
        let tel = client.next_telemetry().await?;
        let Some(craft) = tel.active() else { continue };
        let now = craft.state.total_time as f64;

        jio_fw::plot::push("AGL", now, craft.state.altitude_agl as f64);
        jio_fw::plot::push("ASL", now, craft.state.altitude_asl as f64);
        jio_fw::plot::push("vspeed (m/s)", now, craft.state.vertical_speed as f64);

        let mut ctx = StateCtx {
            telemetry: &tel,
            control: &mut control,
            client: &client,
            dt: craft.state.frame_delta_time,
            now,
        };
        executor.step(&mut ctx);

        client.send_control(tel.seq, &control).await?;
        control.clear_transient();
    }
}
