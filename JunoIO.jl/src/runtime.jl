mutable struct JunoRuntime
    facade::JunoFacade
    transport::UdpBridgeTransport
    state_timeout::Float64
    send_interval::Float64
    last_snapshot_time::Float64
    last_control_send::Float64
    last_sequence::Int
end

function JunoRuntime(;
    facade::JunoFacade=JunoFacade(),
    transport::Union{UdpBridgeTransport,Nothing}=nothing,
    state_timeout::Real=0.5,
    send_interval::Real=0.05,
)
    if transport === nothing
        transport = UdpBridgeTransport(poll_timeout=min(Float64(send_interval) / 2.0, 0.02))
    end
    rt = JunoRuntime(
        facade,
        transport,
        Float64(state_timeout),
        Float64(send_interval),
        0.0,
        0.0,
        -1,
    )
    _set_rpc_caller!(facade, (method, args) -> call_rpc_via_runtime(rt, method, args))
    return rt
end

_monotonic() = time()

function call_rpc_via_runtime(rt::JunoRuntime, method::AbstractString, args; timeout::Real=1.0)
    _ensure_rpc_open(rt)
    return call_rpc(rt.transport, method, args; timeout=timeout)
end

function _ensure_rpc_open(rt::JunoRuntime)
    open_rpc!(rt.transport)
    return nothing
end

function send_control_packet!(rt::JunoRuntime, now::Real=_monotonic())
    j = rt.facade
    send_control(
        rt.transport,
        Int(j.state.seq),
        j.control;
        display=_consume_display!(j),
        flight_log=_consume_flight_log!(j),
        activate_stage=_consume_stage_activation!(j),
        time_warp_mode=_consume_time_warp_mode!(j),
        heading_lock_mode=_consume_heading_lock_mode!(j),
        heading_lock_vector=_consume_heading_lock_vector!(j),
        attitude_target=_consume_attitude_target!(j),
        activation_group=_consume_activation_group!(j),
        target_burn_node=_consume_target_burn_node!(j),
        pid_gains_pitch=_consume_pid_gains_pitch!(j),
        pid_gains_roll=_consume_pid_gains_roll!(j),
        messages=_consume_messages!(j),
    )
    rt.last_control_send = Float64(now)
    return nothing
end

function refresh_connection!(rt::JunoRuntime, now::Real=_monotonic())
    connected = rt.last_snapshot_time > 0.0 &&
        Float64(now) - rt.last_snapshot_time <= rt.state_timeout
    _set_connected!(rt.facade, connected)
    return connected
end

function process_snapshot!(rt::JunoRuntime, env::TelemetryEnvelope, program::AbstractJunoProgram,
                            now::Real=_monotonic())::Bool
    if env.seq <= rt.last_sequence
        refresh_connection!(rt, now)
        return false
    end
    rt.last_sequence = env.seq
    rt.last_snapshot_time = Float64(now)
    new_events = _apply_telemetry!(rt.facade, env)
    _set_connected!(rt.facade, true)
    for ev in new_events
        ev isa MessageReceivedEventView && on_message(program, rt.facade, ev)
        on_event(program, rt.facade, ev)
    end
    loop(program, rt.facade)
    send_control_packet!(rt, now)
    return true
end

function run!(rt::JunoRuntime, program::AbstractJunoProgram)
    open!(rt.transport)
    try
        on_start(program, rt.facade)
        while true
            snapshot = receive_latest_snapshot(rt.transport)
            now = _monotonic()
            if snapshot !== nothing
                process_snapshot!(rt, snapshot, program, now)
                continue
            end
            connected = refresh_connection!(rt, now)
            if connected && now - rt.last_control_send >= rt.send_interval
                send_control_packet!(rt, now)
            end
        end
    finally
        close!(rt.transport)
    end
    return nothing
end

function run!(program::AbstractJunoProgram; kwargs...)
    rt = JunoRuntime(; kwargs...)
    return run!(rt, program)
end
