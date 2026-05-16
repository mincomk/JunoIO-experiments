const DEFAULT_HOST = "127.0.0.1"
const DEFAULT_TELEMETRY_PORT = 5005
const DEFAULT_COMMAND_PORT = 5006
const DEFAULT_RPC_REQUEST_PORT = 5007
const DEFAULT_RPC_RESPONSE_PORT = 5008

_as_optional_float(v) = v isa Real ? Float64(v) : nothing
_as_optional_int(v) = v isa Bool ? Int(v) : v isa Integer ? Int(v) : v isa Real ? Int(v) : nothing

function _to_plain(x)
    if x isa JSON3.Object || x isa AbstractDict
        out = Dict{String,Any}()
        for (k, v) in x
            out[String(k)] = _to_plain(v)
        end
        return out
    elseif x isa JSON3.Array || x isa AbstractVector
        return Any[_to_plain(v) for v in x]
    end
    return x
end

function _parse_vector3(value)::Union{TelemetryVector3,Nothing}
    value isa AbstractDict || return nothing
    TelemetryVector3(
        _as_float(get(value, "x", 0.0)),
        _as_float(get(value, "y", 0.0)),
        _as_float(get(value, "z", 0.0)),
    )
end

function _parse_body_ref(value)::Union{TelemetryBodyRef,Nothing}
    value isa AbstractDict || return nothing
    bid = _as_str(get(value, "body_id", nothing))
    bname = _as_str(get(value, "name", nothing))
    isempty(bid) && isempty(bname) && return nothing
    return TelemetryBodyRef(bid, bname)
end

function _parse_body_ref_from_target(value::AbstractDict)::Union{TelemetryBodyRef,Nothing}
    nested = _parse_body_ref(get(value, "parent_body", nothing))
    nested === nothing || return nested
    bid = _as_str(get(value, "parent_body_id", nothing))
    bname = _as_str(get(value, "parent_body_name", nothing))
    isempty(bid) && isempty(bname) && return nothing
    return TelemetryBodyRef(bid, bname)
end

function _parse_target(value)::Union{TelemetryTarget,Nothing}
    value === nothing && return nothing
    value isa AbstractDict || return nothing
    target_type = _as_str(get(value, "target_type", ""))
    target_id = _as_str(get(value, "target_id", ""))
    name = _as_str(get(value, "name", ""))
    isempty(target_type) && isempty(target_id) && isempty(name) && return nothing

    craft_id = _as_str(get(value, "craft_id", nothing))
    parent_craft_id = _as_str(get(value, "parent_craft_id", nothing))
    parent_craft_name = _as_str(get(value, "parent_craft_name", nothing))
    body_id = _as_str(get(value, "body_id", nothing))
    landmark_id = _as_str(get(value, "landmark_id", nothing))
    part_name = _as_str(get(value, "part_name", nothing))

    return TelemetryTarget(
        target_type=target_type,
        target_id=target_id,
        name=name,
        parent_body=_parse_body_ref_from_target(value),
        position=_parse_vector3(get(value, "position", nothing)),
        velocity=_parse_vector3(get(value, "velocity", nothing)),
        craft_id=isempty(craft_id) ? nothing : craft_id,
        part_id=_as_optional_int(get(value, "part_id", nothing)),
        part_name=isempty(part_name) ? nothing : part_name,
        parent_craft_id=isempty(parent_craft_id) ? nothing : parent_craft_id,
        parent_craft_name=isempty(parent_craft_name) ? nothing : parent_craft_name,
        body_id=isempty(body_id) ? nothing : body_id,
        radius=_as_optional_float(get(value, "radius", nothing)),
        mass=_as_optional_float(get(value, "mass", nothing)),
        mu=_as_optional_float(get(value, "mu", nothing)),
        angular_velocity=_as_optional_float(get(value, "angular_velocity", nothing)),
        landmark_id=isempty(landmark_id) ? nothing : landmark_id,
        latitude_deg=_as_optional_float(get(value, "latitude_deg", nothing)),
        longitude_deg=_as_optional_float(get(value, "longitude_deg", nothing)),
    )
end

function _parse_event(value)::Union{TelemetryEvent,Nothing}
    value isa AbstractDict || return nothing
    event_type = _as_str(get(value, "event_type", ""))
    event_id = _as_str(get(value, "event_id", ""))
    isempty(event_type) && isempty(event_id) && return nothing

    craft_id = _as_str(get(value, "craft_id", nothing))
    craft_name = _as_str(get(value, "craft_name", nothing))
    sender_craft_id = _as_str(get(value, "sender_craft_id", nothing))
    sender_craft_name = _as_str(get(value, "sender_craft_name", nothing))
    other_craft_id = _as_str(get(value, "other_craft_id", nothing))
    other_craft_name = _as_str(get(value, "other_craft_name", nothing))
    part_name = _as_str(get(value, "part_name", nothing))
    other_part_name = _as_str(get(value, "other_part_name", nothing))
    message_name = _as_str(get(value, "message_name", nothing))
    delivery_scope = _as_str(get(value, "delivery_scope", nothing))

    raw_ground = get(value, "is_ground_collision", nothing)
    is_ground = raw_ground isa Bool ? raw_ground : nothing

    return TelemetryEvent(
        event_type=event_type,
        event_id=event_id,
        time=_as_float(get(value, "time", 0.0)),
        craft_id=isempty(craft_id) ? nothing : craft_id,
        craft_name=isempty(craft_name) ? nothing : craft_name,
        sender_craft_id=isempty(sender_craft_id) ? nothing : sender_craft_id,
        sender_craft_name=isempty(sender_craft_name) ? nothing : sender_craft_name,
        other_craft_id=isempty(other_craft_id) ? nothing : other_craft_id,
        other_craft_name=isempty(other_craft_name) ? nothing : other_craft_name,
        part_id=_as_optional_int(get(value, "part_id", nothing)),
        part_name=isempty(part_name) ? nothing : part_name,
        other_part_id=_as_optional_int(get(value, "other_part_id", nothing)),
        other_part_name=isempty(other_part_name) ? nothing : other_part_name,
        message_name=isempty(message_name) ? nothing : message_name,
        message_data=get(value, "message_data", nothing),
        delivery_scope=isempty(delivery_scope) ? nothing : delivery_scope,
        parent_body=_parse_body_ref_from_target(value),
        new_parent_body=_parse_body_ref(get(value, "new_parent_body", nothing)),
        relative_velocity=_as_optional_float(get(value, "relative_velocity", nothing)),
        impulse=_as_optional_float(get(value, "impulse", nothing)),
        is_ground_collision=is_ground,
        point=_parse_vector3(get(value, "point", nothing)),
        normal=_parse_vector3(get(value, "normal", nothing)),
    )
end

function parse_snapshot_payload(payload)::Union{TelemetryEnvelope,Nothing}
    envelope = try
        raw = payload isa AbstractString ? payload : String(copy(payload))
        _to_plain(JSON3.read(raw))
    catch
        return nothing
    end
    envelope isa AbstractDict || return nothing
    get(envelope, "type", nothing) == "telemetry" || return nothing

    seq_raw = get(envelope, "seq", nothing)
    crafts_raw = get(envelope, "crafts", nothing)
    seq_raw isa Integer || return nothing
    crafts_raw isa AbstractDict || return nothing

    time_value = _as_float(get(envelope, "t", 0.0))
    active_craft_id = _as_str(get(envelope, "active_craft_id", ""))

    crafts = Dict{String,TelemetryCraft}()
    for (cid, cpayload) in crafts_raw
        cid_str = String(cid)
        cpayload isa AbstractDict || continue
        name = _as_str(get(cpayload, "name", ""))
        state = get(cpayload, "state", nothing)
        state isa AbstractDict || continue
        snap = build_snapshot(Int(seq_raw), time_value, state)
        crafts[cid_str] = TelemetryCraft(
            _as_str(get(cpayload, "craft_id", cid_str), cid_str),
            name,
            snap,
        )
    end

    events_raw = get(envelope, "events", nothing)
    events = TelemetryEvent[]
    if events_raw isa AbstractVector
        for ev in events_raw
            parsed = _parse_event(ev)
            parsed === nothing || push!(events, parsed)
        end
    end

    return TelemetryEnvelope(
        seq=Int(seq_raw),
        time=time_value,
        active_craft_id=active_craft_id,
        crafts=crafts,
        target=_parse_target(get(envelope, "target", nothing)),
        events=events,
    )
end

function build_control_payload(
    seq::Integer,
    control::ControlState;
    display=nothing,
    flight_log=nothing,
    activate_stage::Bool=false,
    time_warp_mode=nothing,
    heading_lock_mode=nothing,
    heading_lock_vector=nothing,
    attitude_target=nothing,
    activation_group=nothing,
    target_burn_node::Bool=false,
    pid_gains_pitch=nothing,
    pid_gains_roll=nothing,
    messages=nothing,
)::Vector{UInt8}
    message = Dict{String,Any}(
        "seq" => max(Int(seq), 0),
        "control" => as_dict(control),
    )

    if display !== nothing
        text, duration = display
        message["display"] = Dict{String,Any}(
            "message" => String(text),
            "duration" => max(0.0, Float64(duration)),
        )
    end
    if flight_log !== nothing
        text, replace = flight_log
        message["flight_log"] = Dict{String,Any}(
            "message" => String(text),
            "replace" => Bool(replace),
        )
    end
    if activate_stage
        message["stage"] = Dict{String,Any}("activate_next" => true)
    end
    if time_warp_mode !== nothing
        message["time_warp"] = Dict{String,Any}("mode" => max(0, Int(time_warp_mode)))
    end
    if heading_lock_mode !== nothing
        message["heading_lock"] = Dict{String,Any}("mode" => String(heading_lock_mode))
    end
    if heading_lock_vector !== nothing
        v = collect(Float64, heading_lock_vector)
        message["heading_lock_vector"] = Dict{String,Any}(
            "x" => v[1], "y" => v[2], "z" => v[3],
        )
    end
    if attitude_target !== nothing
        payload = Dict{String,Float64}()
        haskey(attitude_target, "heading_deg") &&
            (payload["heading_deg"] = Float64(attitude_target["heading_deg"]))
        haskey(attitude_target, "pitch_deg") &&
            (payload["pitch_deg"] = Float64(attitude_target["pitch_deg"]))
        isempty(payload) || (message["attitude_target"] = payload)
    end
    if activation_group !== nothing
        group, enabled = activation_group
        message["activation_group"] = Dict{String,Any}(
            "group" => max(1, Int(group)),
            "enabled" => Bool(enabled),
        )
    end
    if target_burn_node
        message["target_node"] = Dict{String,Any}("name" => "burnnode")
    end
    if pid_gains_pitch !== nothing
        p, i, d = pid_gains_pitch
        message["pid_gains_pitch"] = Dict{String,Float64}(
            "p" => Float64(p), "i" => Float64(i), "d" => Float64(d),
        )
    end
    if pid_gains_roll !== nothing
        p, i, d = pid_gains_roll
        message["pid_gains_roll"] = Dict{String,Float64}(
            "p" => Float64(p), "i" => Float64(i), "d" => Float64(d),
        )
    end
    if messages !== nothing && !isempty(messages)
        message["messages"] = collect(messages)
    end

    return Vector{UInt8}(JSON3.write(message))
end

function build_rpc_request_payload(request_id::Integer, method::AbstractString, args=nothing)::Vector{UInt8}
    payload = Dict{String,Any}(
        "type" => "rpc_request",
        "id" => max(Int(request_id), 0),
        "method" => String(method),
        "args" => args === nothing ? Dict{String,Any}() : args,
    )
    return Vector{UInt8}(JSON3.write(payload))
end

function build_rpc_response_payload(request_id::Integer, ok::Bool;
                                     result=nothing, error_code=nothing, error_message=nothing)::Vector{UInt8}
    payload = Dict{String,Any}(
        "type" => "rpc_response",
        "id" => max(Int(request_id), 0),
        "ok" => Bool(ok),
    )
    if ok
        payload["result"] = result === nothing ? Dict{String,Any}() : result
    else
        payload["error"] = Dict{String,Any}(
            "code" => error_code === nothing ? "rpc_error" : String(error_code),
            "message" => error_message === nothing ? "RPC request failed." : String(error_message),
        )
    end
    return Vector{UInt8}(JSON3.write(payload))
end

function parse_rpc_response_payload(payload)::Union{Dict{String,Any},Nothing}
    envelope = try
        raw = payload isa AbstractString ? payload : String(copy(payload))
        _to_plain(JSON3.read(raw))
    catch
        return nothing
    end
    envelope isa AbstractDict || return nothing
    get(envelope, "type", nothing) == "rpc_response" || return nothing
    get(envelope, "id", nothing) isa Integer || return nothing
    get(envelope, "ok", nothing) isa Bool || return nothing
    return envelope
end

mutable struct UdpBridgeTransport
    telemetry_address::Tuple{IPv4,Int}
    command_address::Tuple{IPv4,Int}
    rpc_request_address::Tuple{IPv4,Int}
    rpc_response_address::Tuple{IPv4,Int}
    poll_timeout::Float64
    telemetry_socket::Union{UDPSocket,Nothing}
    command_socket::Union{UDPSocket,Nothing}
    rpc_request_socket::Union{UDPSocket,Nothing}
    rpc_response_socket::Union{UDPSocket,Nothing}
    next_rpc_id::Int
    telemetry_channel::Channel{TelemetryEnvelope}
    rpc_channel::Channel{Dict{String,Any}}
    telemetry_task::Union{Task,Nothing}
    rpc_task::Union{Task,Nothing}
    closed::Bool
end

function UdpBridgeTransport(;
    telemetry_address=(IPv4(DEFAULT_HOST), DEFAULT_TELEMETRY_PORT),
    command_address=(IPv4(DEFAULT_HOST), DEFAULT_COMMAND_PORT),
    rpc_request_address=(IPv4(DEFAULT_HOST), DEFAULT_RPC_REQUEST_PORT),
    rpc_response_address=(IPv4(DEFAULT_HOST), DEFAULT_RPC_RESPONSE_PORT),
    poll_timeout::Real=0.02,
)
    return UdpBridgeTransport(
        telemetry_address,
        command_address,
        rpc_request_address,
        rpc_response_address,
        Float64(poll_timeout),
        nothing, nothing, nothing, nothing,
        1,
        Channel{TelemetryEnvelope}(Inf),
        Channel{Dict{String,Any}}(Inf),
        nothing, nothing,
        false,
    )
end

function open!(t::UdpBridgeTransport)
    open_streams!(t)
    open_rpc!(t)
    return t
end

function open_streams!(t::UdpBridgeTransport)
    if t.telemetry_socket === nothing
        sock = UDPSocket()
        bind(sock, t.telemetry_address[1], t.telemetry_address[2])
        t.telemetry_socket = sock
        t.telemetry_task = @async _telemetry_loop(t, sock)
    end
    if t.command_socket === nothing
        t.command_socket = UDPSocket()
    end
    return t
end

function open_rpc!(t::UdpBridgeTransport)
    if t.rpc_response_socket === nothing
        sock = UDPSocket()
        bind(sock, t.rpc_response_address[1], t.rpc_response_address[2])
        t.rpc_response_socket = sock
        t.rpc_task = @async _rpc_loop(t, sock)
    end
    if t.rpc_request_socket === nothing
        t.rpc_request_socket = UDPSocket()
    end
    return t
end

function close!(t::UdpBridgeTransport)
    t.closed = true
    for sym in (:telemetry_socket, :command_socket, :rpc_request_socket, :rpc_response_socket)
        sock = getfield(t, sym)
        if sock !== nothing
            try
                close(sock)
            catch
            end
            setfield!(t, sym, nothing)
        end
    end
    return t
end

function _telemetry_loop(t::UdpBridgeTransport, sock::UDPSocket)
    while !t.closed
        try
            bytes = recv(sock)
            env = parse_snapshot_payload(bytes)
            env === nothing || put!(t.telemetry_channel, env)
        catch e
            t.closed && break
            e isa EOFError && break
            e isa Base.IOError && break
            rethrow()
        end
    end
end

function _rpc_loop(t::UdpBridgeTransport, sock::UDPSocket)
    while !t.closed
        try
            bytes = recv(sock)
            resp = parse_rpc_response_payload(bytes)
            resp === nothing || put!(t.rpc_channel, resp)
        catch e
            t.closed && break
            e isa EOFError && break
            e isa Base.IOError && break
            rethrow()
        end
    end
end

function receive_latest_snapshot(t::UdpBridgeTransport)::Union{TelemetryEnvelope,Nothing}
    t.telemetry_socket === nothing && error("Telemetry socket is not open.")
    isready(t.telemetry_channel) || begin
        wait_result = timedwait(() -> isready(t.telemetry_channel), t.poll_timeout; pollint=0.005)
        wait_result === :ok || return nothing
    end
    latest::Union{TelemetryEnvelope,Nothing} = nothing
    while isready(t.telemetry_channel)
        env = take!(t.telemetry_channel)
        if latest === nothing || env.seq >= latest.seq
            latest = env
        end
    end
    return latest
end

function send_control(t::UdpBridgeTransport, seq::Integer, control::ControlState;
                      display=nothing, flight_log=nothing, activate_stage::Bool=false,
                      time_warp_mode=nothing, heading_lock_mode=nothing,
                      heading_lock_vector=nothing, attitude_target=nothing,
                      activation_group=nothing, target_burn_node::Bool=false,
                      pid_gains_pitch=nothing, pid_gains_roll=nothing, messages=nothing)
    t.command_socket === nothing && error("Command socket is not open.")
    payload = build_control_payload(
        seq, control;
        display=display, flight_log=flight_log, activate_stage=activate_stage,
        time_warp_mode=time_warp_mode, heading_lock_mode=heading_lock_mode,
        heading_lock_vector=heading_lock_vector, attitude_target=attitude_target,
        activation_group=activation_group, target_burn_node=target_burn_node,
        pid_gains_pitch=pid_gains_pitch, pid_gains_roll=pid_gains_roll,
        messages=messages,
    )
    Sockets.send(t.command_socket, t.command_address[1], t.command_address[2], payload)
    return nothing
end

function call_rpc(t::UdpBridgeTransport, method::AbstractString, args=nothing; timeout::Real=1.0)::Dict{String,Any}
    open_rpc!(t)
    (t.rpc_request_socket === nothing || t.rpc_response_socket === nothing) &&
        throw(JunoRpcError("RPC sockets are not open."))

    request_id = t.next_rpc_id
    t.next_rpc_id += 1

    payload = build_rpc_request_payload(request_id, method, args)
    Sockets.send(t.rpc_request_socket, t.rpc_request_address[1], t.rpc_request_address[2], payload)

    deadline = time() + max(0.0, Float64(timeout))
    while true
        remaining = deadline - time()
        remaining <= 0.0 && throw(JunoRpcError("RPC request timed out: $method"))
        if !isready(t.rpc_channel)
            timedwait(() -> isready(t.rpc_channel), remaining; pollint=0.005) === :ok ||
                throw(JunoRpcError("RPC request timed out: $method"))
        end
        response = take!(t.rpc_channel)
        get(response, "id", nothing) == request_id || continue
        if !Bool(get(response, "ok", false))
            err = get(response, "error", nothing)
            if err isa AbstractDict
                msg = get(err, "message", nothing)
                if msg isa AbstractString && !isempty(msg)
                    throw(JunoRpcError(String(msg)))
                end
            end
            throw(JunoRpcError("RPC request failed: $method"))
        end
        result = get(response, "result", nothing)
        return result isa AbstractDict ?
            Dict{String,Any}(String(k) => v for (k, v) in result) :
            Dict{String,Any}()
    end
end
