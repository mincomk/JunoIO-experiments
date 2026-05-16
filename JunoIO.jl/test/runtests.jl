using Test
using JunoIO
using JSON3
using Sockets

@testset "snapshot construction" begin
    snap = JunoIO.Snapshot(seq=42, time=1.5, altitude_agl=120.0, grounded=true)
    @test snap.seq == 42
    @test snap.altitude_agl == 120.0
    @test snap.grounded === true
    @test snap.altitude_asl == 0.0
end

@testset "build_snapshot from dict" begin
    state = Dict{String,Any}(
        "altitude_agl" => 250.5,
        "altitude_asl" => 500.0,
        "mass" => 12.5,
        "grounded" => false,
        "planet_name" => "Cylero",
        "velocity_x" => 1.0,
        "velocity_y" => 2.0,
        "velocity_z" => 3.0,
        "active_engine_count" => 3,
    )
    snap = JunoIO.build_snapshot(7, 0.25, state)
    @test snap.seq == 7
    @test snap.time == 0.25
    @test snap.altitude_agl == 250.5
    @test snap.planet_name == "Cylero"
    @test snap.active_engine_count == 3
end

@testset "StateView vector aliases" begin
    snap = JunoIO.Snapshot(
        velocity_x=1.0, velocity_y=2.0, velocity_z=3.0,
        position_x=10.0, position_y=20.0, position_z=30.0,
        gravity_acceleration=9.81,
        gravity_acceleration_x=0.0, gravity_acceleration_y=-9.81, gravity_acceleration_z=0.0,
    )
    view = JunoIO.StateView(snap)
    @test view.altitude_agl == 0.0
    @test view.position == [10.0, 20.0, 30.0]
    @test view.velocity_orbit == [1.0, 2.0, 3.0]
    @test view.gravity_acceleration == 9.81
    @test view.gravity_acceleration_vector == [0.0, -9.81, 0.0]
end

@testset "ControlState property setters clamp" begin
    c = JunoIO.ControlState()
    c.throttle = 1.5
    c.pitch = -2.0
    c.yaw = 0.3
    c.translation_mode_enabled = true
    @test c.throttle == 1.0
    @test c.pitch == -1.0
    @test c.yaw == 0.3
    @test c.translation_mode_enabled === true
    d = JunoIO.as_dict(c)
    @test d["throttle"] == 1.0
    @test d["pitch"] == -1.0
    @test d["yaw"] == 0.3
    @test d["translation_mode_enabled"] === true
    @test !haskey(d, "roll")
end

@testset "build_control_payload round-trip" begin
    c = JunoIO.ControlState()
    c.throttle = 0.5
    c.pitch = 0.1
    bytes = JunoIO.build_control_payload(123, c;
        display=("Hello", 5.0),
        flight_log=("event", true),
        activate_stage=true,
        time_warp_mode=2,
        heading_lock_mode="prograde",
        heading_lock_vector=[1.0, 0.0, 0.0],
        attitude_target=Dict("heading_deg" => 90.0, "pitch_deg" => 10.0),
        activation_group=(1, true),
        target_burn_node=true,
        pid_gains_pitch=(0.5, 0.1, 0.05),
        pid_gains_roll=(0.4, 0.1, 0.05),
        messages=[Dict("scope" => "broadcast", "message" => "hi", "data" => nothing)],
    )
    parsed = JunoIO._to_plain(JSON3.read(String(copy(bytes))))
    @test parsed["seq"] == 123
    @test parsed["control"]["throttle"] == 0.5
    @test parsed["control"]["pitch"] == 0.1
    @test parsed["display"]["message"] == "Hello"
    @test parsed["display"]["duration"] == 5.0
    @test parsed["flight_log"]["message"] == "event"
    @test parsed["flight_log"]["replace"] === true
    @test parsed["stage"]["activate_next"] === true
    @test parsed["time_warp"]["mode"] == 2
    @test parsed["heading_lock"]["mode"] == "prograde"
    @test parsed["heading_lock_vector"]["x"] == 1.0
    @test parsed["attitude_target"]["heading_deg"] == 90.0
    @test parsed["activation_group"]["group"] == 1
    @test parsed["activation_group"]["enabled"] === true
    @test parsed["target_node"]["name"] == "burnnode"
    @test parsed["pid_gains_pitch"]["p"] == 0.5
    @test parsed["pid_gains_roll"]["p"] == 0.4
    @test parsed["messages"][1]["message"] == "hi"
end

@testset "parse_snapshot_payload round-trip" begin
    envelope = Dict(
        "type" => "telemetry",
        "seq" => 99,
        "t" => 12.5,
        "active_craft_id" => "craft_1",
        "crafts" => Dict(
            "craft_1" => Dict(
                "craft_id" => "craft_1",
                "name" => "Booster",
                "state" => Dict(
                    "altitude_agl" => 75.0,
                    "altitude_asl" => 100.0,
                    "mass" => 5.0,
                    "grounded" => true,
                    "velocity_x" => 1.0, "velocity_y" => 2.0, "velocity_z" => 3.0,
                ),
            ),
        ),
        "target" => Dict(
            "target_type" => "body",
            "target_id" => "body_1",
            "name" => "Cylero",
            "radius" => 600000.0,
        ),
        "events" => [Dict(
            "event_type" => "collision",
            "event_id" => "ev_1",
            "time" => 12.0,
            "relative_velocity" => 1.2,
            "is_ground_collision" => true,
        )],
    )
    bytes = JSON3.write(envelope)
    parsed = JunoIO.parse_snapshot_payload(bytes)
    @test parsed !== nothing
    @test parsed.seq == 99
    @test parsed.time == 12.5
    @test parsed.active_craft_id == "craft_1"
    @test haskey(parsed.crafts, "craft_1")
    snap = parsed.crafts["craft_1"].state
    @test snap.altitude_agl == 75.0
    @test snap.grounded === true
    @test parsed.target !== nothing
    @test parsed.target.target_type == "body"
    @test parsed.target.radius == 600000.0
    @test length(parsed.events) == 1
    @test parsed.events[1].event_type == "collision"
    @test parsed.events[1].is_ground_collision === true
end

@testset "RPC payload round-trip" begin
    bytes = JunoIO.build_rpc_request_payload(7, "list_crafts", Dict{String,Any}())
    parsed = JunoIO._to_plain(JSON3.read(String(copy(bytes))))
    @test parsed["type"] == "rpc_request"
    @test parsed["id"] == 7
    @test parsed["method"] == "list_crafts"

    resp_bytes = JunoIO.build_rpc_response_payload(7, true; result=Dict("ok" => 1))
    resp = JunoIO.parse_rpc_response_payload(resp_bytes)
    @test resp !== nothing
    @test resp["id"] == 7
    @test resp["ok"] === true

    err_bytes = JunoIO.build_rpc_response_payload(8, false;
        error_code="bad", error_message="nope")
    err = JunoIO.parse_rpc_response_payload(err_bytes)
    @test err !== nothing
    @test err["ok"] === false
    @test err["error"]["message"] == "nope"
end

@testset "_normalize_craft_id" begin
    @test JunoIO._normalize_craft_id(5) == "craft_5"
    @test JunoIO._normalize_craft_id("5") == "craft_5"
    @test JunoIO._normalize_craft_id("craft_5") == "craft_5"
    @test JunoIO._normalize_craft_id("Booster") == "Booster"
end

@testset "FSM helpers via facade" begin
    j = JunoIO.JunoFacade()
    JunoIO._replace!(j.state, JunoIO.Snapshot(seq=0, time=10.0))
    JunoIO._set_connected!(j, true)
    JunoIO.set_mode!(j, :ascent)
    @test JunoIO.mode_just_entered(j) === true
    @test JunoIO.mode_elapsed_time(j) ≈ 0.0
    JunoIO._replace!(j.state, JunoIO.Snapshot(seq=1, time=13.0))
    @test JunoIO.wait_seconds_done(j, 2.0)
    @test !JunoIO.wait_seconds_done(j, 4.0)
end

@testset "Examples load" begin
    for path in (
        joinpath(@__DIR__, "..", "examples", "hello_display.jl"),
        joinpath(@__DIR__, "..", "examples", "fsm", "timed_transition.jl"),
        joinpath(@__DIR__, "..", "examples", "fsm", "timed_conditional_transition.jl"),
        joinpath(@__DIR__, "..", "examples", "script", "timed_wait.jl"),
        joinpath(@__DIR__, "..", "examples", "script", "conditional_wait.jl"),
        joinpath(@__DIR__, "..", "examples", "script", "tick_loop_demo.jl"),
    )
        m = Module(:__JunoIOExampleTest__)
        Core.eval(m, :(using JunoIO))
        @test (Base.include(m, abspath(path)); true)
    end
end
