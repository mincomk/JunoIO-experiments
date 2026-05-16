const VALID_HEADING_LOCK_MODES = Set(["none", "prograde", "retrograde", "target", "burnnode", "current"])

mutable struct JunoFacade <: AbstractJunoFacade
    state::StateView
    control::ControlState
    target_view::Union{AbstractTargetView,Nothing}
    active_craft_id::Union{String,Nothing}
    connected::Bool
    pending_display::Union{Tuple{String,Float64,Int},Nothing}
    pending_flight_log::Union{Tuple{String,Bool},Nothing}
    pending_stage_activation::Bool
    pending_time_warp_mode::Union{Int,Nothing}
    pending_heading_lock_mode::Union{String,Nothing}
    pending_heading_lock_vector::Union{Vector{Float64},Nothing}
    pending_attitude_target::Union{Dict{String,Float64},Nothing}
    pending_activation_group::Union{Tuple{Int,Bool},Nothing}
    pending_target_burn_node::Bool
    pending_pid_gains_pitch::Union{Tuple{Float64,Float64,Float64},Nothing}
    pending_pid_gains_roll::Union{Tuple{Float64,Float64,Float64},Nothing}
    pending_messages::Vector{Dict{String,Any}}
    rpc_caller::Any
    craft_views::Dict{String,CraftView}
    body_views::Dict{String,BodyView}
    tracked_craft_ids::Set{String}
    event_queue::Vector{AbstractEventView}
    message_queue::Vector{MessageReceivedEventView}
    mode::Union{Symbol,Nothing}
    mode_entry_time::Union{Float64,Nothing}
    mode_just_entered::Bool
    script_task::Any
    script_waiter::Any
    script_resume::Base.Condition
    script_started::Bool
    script_completed::Bool
end

function JunoFacade()
    return JunoFacade(
        StateView(),
        ControlState(),
        nothing,
        nothing,
        false,
        nothing,
        nothing,
        false,
        nothing,
        nothing,
        nothing,
        nothing,
        nothing,
        false,
        nothing,
        nothing,
        Dict{String,Any}[],
        nothing,
        Dict{String,CraftView}(),
        Dict{String,BodyView}(),
        Set{String}(),
        AbstractEventView[],
        MessageReceivedEventView[],
        nothing,
        nothing,
        false,
        nothing,
        nothing,
        Base.Condition(),
        false,
        false,
    )
end

function Base.getproperty(j::JunoFacade, sym::Symbol)
    if sym === :active_craft
        if getfield(j, :active_craft_id) === nothing && getfield(j, :rpc_caller) !== nothing
            _discover_crafts!(j)
        end
        aid = getfield(j, :active_craft_id)
        aid === nothing && return nothing
        return get(getfield(j, :craft_views), aid, nothing)
    elseif sym === :target
        return getfield(j, :target_view)
    elseif sym === :crafts
        return CraftCollectionView(j)
    elseif sym === :crafts_by_name
        return CraftsByNameCollectionView(j)
    elseif sym === :bodies
        return BodiesCollectionView(j)
    elseif sym === :parts
        return PartsCollectionView(j)
    end
    return getfield(j, sym)
end

_rpc_caller(j::JunoFacade) = getfield(j, :rpc_caller)

function _rpc_call(j::JunoFacade, method::AbstractString, args)::Dict{String,Any}
    caller = _rpc_caller(j)
    caller === nothing && throw(JunoRpcError("RPC transport is not available."))
    result = caller(String(method), args)
    return result isa AbstractDict ?
        Dict{String,Any}(String(k) => v for (k, v) in result) :
        Dict{String,Any}()
end

function _set_rpc_caller!(j::JunoFacade, caller)
    setfield!(j, :rpc_caller, caller)
    return j
end

function _set_connected!(j::JunoFacade, connected::Bool)
    setfield!(j, :connected, connected)
    return j
end

function _vector_payload(values, argument_name::AbstractString)::Dict{String,Float64}
    vec = collect(Float64, values)
    length(vec) == 3 || throw(ArgumentError("$argument_name must have exactly 3 components."))
    return Dict("x" => vec[1], "y" => vec[2], "z" => vec[3])
end

function _rpc_world_vector_result(j::JunoFacade, method::AbstractString; kwargs...)::Vector{Float64}
    payload = Dict{String,Any}()
    for (k, v) in pairs(kwargs)
        payload[String(k)] = v
    end
    if haskey(payload, "position")
        payload["position"] = _vector_payload(payload["position"], "position")
    end
    if get(payload, "body", nothing) !== nothing
        payload["body"] = String(payload["body"])
    end
    result = _rpc_call(j, method, payload)
    vec = get(result, "vector", nothing)
    vec isa AbstractDict || throw(JunoRpcError("$method returned an invalid vector result."))
    x = get(vec, "x", nothing); y = get(vec, "y", nothing); z = get(vec, "z", nothing)
    (x isa Real && y isa Real && z isa Real) ||
        throw(JunoRpcError("$method returned an invalid vector result."))
    return Float64[Float64(x), Float64(y), Float64(z)]
end

function _rpc_part_vector_result(j::JunoFacade, method::AbstractString, part_id::Integer,
                                  vec, craft_id::Union{String,Nothing})::Vector{Float64}
    payload = Dict{String,Any}(
        "part_id" => Int(part_id),
        "craft_id" => craft_id,
        "vector" => _vector_payload(vec, "vector"),
    )
    result = _rpc_call(j, method, payload)
    v = get(result, "vector", nothing)
    v isa AbstractDict || throw(JunoRpcError("$method returned an invalid vector result."))
    return Float64[
        Float64(get(v, "x", 0.0)),
        Float64(get(v, "y", 0.0)),
        Float64(get(v, "z", 0.0)),
    ]
end

function display!(juno::JunoFacade, message::AbstractString; duration::Real=2.0)
    setfield!(juno, :pending_display, (String(message), max(0.0, Float64(duration)), 5))
    return nothing
end

function flight_log!(juno::JunoFacade, message::AbstractString; replace::Bool=false)
    setfield!(juno, :pending_flight_log, (String(message), replace))
    return nothing
end

function activate_stage!(juno::JunoFacade)
    setfield!(juno, :pending_stage_activation, true)
    return nothing
end

function set_time_warp!(juno::JunoFacade, level::Integer)
    setfield!(juno, :pending_time_warp_mode, max(0, Int(level)))
    return nothing
end

function set_heading_lock!(juno::JunoFacade, mode)
    normalized = lowercase(strip(String(mode)))
    normalized in VALID_HEADING_LOCK_MODES ||
        throw(ArgumentError("set_heading_lock!(mode) must be one of: none, prograde, retrograde, target, burnnode, current."))
    setfield!(juno, :pending_heading_lock_mode, normalized)
    return nothing
end

function lock_heading_vector!(juno::JunoFacade, vec)
    values = collect(Float64, vec)
    length(values) == 3 ||
        throw(ArgumentError("lock_heading_vector!(vector) requires exactly 3 components."))
    setfield!(juno, :pending_heading_lock_vector, values)
    return nothing
end

function set_attitude_target!(juno::JunoFacade;
                              heading_deg::Union{Real,Nothing}=nothing,
                              pitch_deg::Union{Real,Nothing}=nothing)
    payload = Dict{String,Float64}()
    heading_deg === nothing || (payload["heading_deg"] = Float64(heading_deg))
    pitch_deg === nothing || (payload["pitch_deg"] = Float64(pitch_deg))
    isempty(payload) &&
        throw(ArgumentError("set_attitude_target!(...) requires heading_deg and/or pitch_deg."))
    setfield!(juno, :pending_attitude_target, payload)
    return nothing
end

function set_activation_group!(juno::JunoFacade, group::Integer; enabled::Bool=true)
    group_number = Int(group)
    group_number >= 1 || throw(ArgumentError("Activation groups start at 1."))
    setfield!(juno, :pending_activation_group, (group_number, enabled))
    return nothing
end

function target_burn_node!(juno::JunoFacade)
    setfield!(juno, :pending_target_burn_node, true)
    return nothing
end

function set_pid_gains_pitch!(juno::JunoFacade, p::Real, i::Real, d::Real)
    setfield!(juno, :pending_pid_gains_pitch, (Float64(p), Float64(i), Float64(d)))
    return nothing
end

function set_pid_gains_roll!(juno::JunoFacade, p::Real, i::Real, d::Real)
    setfield!(juno, :pending_pid_gains_roll, (Float64(p), Float64(i), Float64(d)))
    return nothing
end

function _enqueue_message!(juno::JunoFacade, scope::AbstractString, message::AbstractString;
                           data=nothing, craft_id=nothing, radius=nothing)
    text = String(message)
    isempty(text) && throw(ArgumentError("message must not be empty."))
    payload = Dict{String,Any}("scope" => String(scope), "message" => text, "data" => data)
    craft_id === nothing || (payload["craft_id"] = String(craft_id))
    radius === nothing || (payload["radius"] = Float64(radius))
    push!(getfield(juno, :pending_messages), payload)
    return nothing
end

broadcast!(juno::JunoFacade, message::AbstractString; data=nothing) =
    _enqueue_message!(juno, "broadcast", message; data=data)

function broadcast_to_craft!(juno::JunoFacade, craft_id, message::AbstractString; data=nothing)
    _enqueue_message!(juno, "craft", message; data=data, craft_id=_normalize_craft_id(craft_id))
end

function broadcast_to_nearby!(juno::JunoFacade, message::AbstractString;
                              data=nothing, radius::Union{Real,Nothing}=nothing)
    radius === nothing || Float64(radius) > 0.0 ||
        throw(ArgumentError("broadcast_to_nearby!(..., radius=...) must be positive."))
    _enqueue_message!(juno, "nearby", message; data=data, radius=radius)
end

function list_crafts(juno::JunoFacade)::Vector{CraftView}
    _discover_crafts!(juno)
    return collect(values(getfield(juno, :craft_views)))
end

list_craft_names(juno::JunoFacade)::Vector{String} = [c.name for c in list_crafts(juno)]
list_craft_ids(juno::JunoFacade)::Vector{String} = [c.craft_id for c in list_crafts(juno)]

function get_craft(juno::JunoFacade, craft_id)::Union{CraftView,Nothing}
    normalized = _normalize_craft_id(craft_id)
    views = getfield(juno, :craft_views)
    haskey(views, normalized) && return views[normalized]
    _discover_crafts!(juno)
    return get(views, normalized, nothing)
end

function get_craft_name(juno::JunoFacade, craft_id)::Union{String,Nothing}
    c = get_craft(juno, craft_id)
    c === nothing ? nothing : c.name
end

function get_crafts_by_name(juno::JunoFacade, name::AbstractString)::Vector{CraftView}
    _discover_crafts!(juno)
    return copy(get(_crafts_by_name(juno), String(name), CraftView[]))
end

function get_craft_by_name(juno::JunoFacade, name::AbstractString)::Union{CraftView,Nothing}
    matches = get_crafts_by_name(juno, name)
    isempty(matches) && return nothing
    if length(matches) > 1
        throw(JunoCraftAmbiguityError("Craft name '$name' is ambiguous. Use craft_id instead."))
    end
    return matches[1]
end

function set_tracked_crafts!(juno::JunoFacade, craft_ids)::Vector{String}
    caller = _rpc_caller(juno)
    caller === nothing && throw(JunoRpcError("RPC transport is not available."))
    normalized_ids = [_normalize_craft_id(cid) for cid in craft_ids]
    result = caller("set_tracked_crafts", Dict("craft_ids" => normalized_ids))
    accepted = result isa AbstractDict ? get(result, "craft_ids", nothing) : nothing
    if !(accepted isa AbstractVector)
        empty!(getfield(juno, :tracked_craft_ids))
        return String[]
    end
    tracked = getfield(juno, :tracked_craft_ids)
    empty!(tracked)
    for cid in accepted
        cid isa AbstractString && push!(tracked, String(cid))
    end
    _discover_crafts!(juno)
    return sort(collect(tracked))
end

function list_bodies(juno::JunoFacade)::Vector{BodyView}
    return collect(values(_body_cache(juno)))
end

function get_body(juno::JunoFacade, body)::Union{BodyView,Nothing}
    normalized = strip(String(body))
    isempty(normalized) && return nothing
    body_views = getfield(juno, :body_views)
    haskey(body_views, normalized) && return body_views[normalized]
    _discover_bodies!(juno)
    haskey(body_views, normalized) && return body_views[normalized]
    result = _rpc_call(juno, "get_body", Dict("body" => normalized))
    payload = get(result, "body", nothing)
    payload isa AbstractDict || return nothing
    payload_dict = Dict{String,Any}(String(k) => v for (k, v) in payload)
    bview = BodyView(payload_dict)
    body_views[bview.body_id] = bview
    body_views[bview.name] = bview
    return bview
end

function list_parts(juno::JunoFacade; craft_id=nothing)::Vector{PartView}
    args = Dict{String,Any}()
    craft_id === nothing || (args["craft_id"] = _normalize_craft_id(craft_id))
    result = _rpc_call(juno, "list_parts", args)
    parts = get(result, "parts", nothing)
    parts isa AbstractVector || return PartView[]
    out = PartView[]
    for p in parts
        p isa AbstractDict || continue
        push!(out, PartView(juno, Dict{String,Any}(String(k) => v for (k, v) in p)))
    end
    return out
end

function get_part(juno::JunoFacade, part_id::Integer; craft_id=nothing)::Union{PartView,Nothing}
    args = Dict{String,Any}("part_id" => Int(part_id))
    craft_id === nothing || (args["craft_id"] = _normalize_craft_id(craft_id))
    result = _rpc_call(juno, "get_part", args)
    p = get(result, "part", nothing)
    p isa AbstractDict || return nothing
    return PartView(juno, Dict{String,Any}(String(k) => v for (k, v) in p))
end

function world_to_lat_lon_agl(juno::JunoFacade, position; body=nothing)
    _rpc_world_vector_result(juno, "world_to_lat_lon_agl"; position=position, body=body)
end

function world_to_lat_lon_asl(juno::JunoFacade, position; body=nothing)
    _rpc_world_vector_result(juno, "world_to_lat_lon_asl"; position=position, body=body)
end

function world_to_position(juno::JunoFacade, lat_deg::Real, lon_deg::Real, altitude::Real;
                            body=nothing, reference=:agl)
    ref = lowercase(strip(String(reference)))
    ref in ("agl", "asl") || throw(ArgumentError("reference must be 'agl' or 'asl'."))
    _rpc_world_vector_result(juno, "world_to_position";
        lat_deg=Float64(lat_deg),
        lon_deg=Float64(lon_deg),
        altitude=Float64(altitude),
        body=body,
        reference=ref,
    )
end

function world_terrain_height(juno::JunoFacade, lat_deg::Real, lon_deg::Real; body=nothing)
    args = Dict{String,Any}(
        "lat_deg" => Float64(lat_deg),
        "lon_deg" => Float64(lon_deg),
        "body" => body === nothing ? nothing : String(body),
    )
    result = _rpc_call(juno, "world_get_terrain_height", args)
    h = get(result, "height", nothing)
    return h isa Real ? Float64(h) : nothing
end

function world_cast_ray(juno::JunoFacade, origin, direction; max_distance=nothing)
    args = Dict{String,Any}(
        "origin" => _vector_payload(origin, "origin"),
        "direction" => _vector_payload(direction, "direction"),
        "max_distance" => max_distance === nothing ? nothing : Float64(max_distance),
    )
    result = _rpc_call(juno, "world_cast_ray", args)
    hit = get(result, "hit", nothing)
    hit isa AbstractDict || return nothing
    return RaycastHitView(juno, Dict{String,Any}(String(k) => v for (k, v) in hit))
end

function poll_events!(juno::JunoFacade)::Vector{AbstractEventView}
    q = getfield(juno, :event_queue)
    out = collect(q)
    empty!(q)
    return out
end

function poll_messages!(juno::JunoFacade)::Vector{MessageReceivedEventView}
    q = getfield(juno, :message_queue)
    out = collect(q)
    empty!(q)
    return out
end

function _discover_crafts!(juno::JunoFacade)
    caller = _rpc_caller(juno)
    caller === nothing && throw(JunoRpcError("RPC transport is not available."))
    result = caller("list_crafts", Dict{String,Any}())
    crafts = result isa AbstractDict ? get(result, "crafts", nothing) : nothing
    crafts isa AbstractVector || (crafts = [])
    _update_craft_metadata!(juno, crafts)
    return nothing
end

function _discover_bodies!(juno::JunoFacade)
    result = _rpc_call(juno, "list_bodies", Dict{String,Any}())
    bodies = get(result, "bodies", nothing)
    bodies isa AbstractVector || return nothing
    body_views = getfield(juno, :body_views)
    for b in bodies
        b isa AbstractDict || continue
        payload = Dict{String,Any}(String(k) => v for (k, v) in b)
        bview = BodyView(payload)
        body_views[bview.body_id] = bview
        body_views[bview.name] = bview
    end
    return nothing
end

function _body_cache(juno::JunoFacade)::Dict{String,BodyView}
    _discover_bodies!(juno)
    body_views = getfield(juno, :body_views)
    out = Dict{String,BodyView}()
    for (k, v) in body_views
        k == v.body_id && (out[k] = v)
    end
    return out
end

function _craft_views(juno::JunoFacade)::Dict{String,CraftView}
    return getfield(juno, :craft_views)
end

function _crafts_by_name(juno::JunoFacade)::Dict{String,Vector{CraftView}}
    out = Dict{String,Vector{CraftView}}()
    for c in values(getfield(juno, :craft_views))
        push!(get!(() -> CraftView[], out, c.name), c)
    end
    return out
end

function _update_craft_metadata!(juno::JunoFacade, records)
    active_id = getfield(juno, :active_craft_id)
    connected = getfield(juno, :connected)
    state_view = getfield(juno, :state)
    views = getfield(juno, :craft_views)

    for rec in records
        rec isa AbstractDict || continue
        cid = get(rec, "craft_id", nothing)
        cname = get(rec, "name", get(rec, "craft_name", nothing))
        (cid isa AbstractString) || continue
        (cname isa AbstractString) || continue
        isempty(cname) && continue

        normalized_id = _normalize_craft_id(cid)
        is_active = Bool(get(rec, "is_active", false))
        if is_active && active_id === nothing
            active_id = normalized_id
        end

        existing = get(views, normalized_id, nothing)
        if existing === nothing
            should_bind_active = connected && normalized_id == active_id
            should_bind_rpc_active = !connected && is_active
            sv = (should_bind_active || should_bind_rpc_active) ? state_view : nothing
            views[normalized_id] = CraftView(
                juno, normalized_id, String(cname);
                is_active=should_bind_active || should_bind_rpc_active,
                state_view=sv,
            )
            continue
        end

        existing.name = String(cname)
        if !connected
            existing.is_active = is_active
            if is_active
                existing.state_view = state_view
            end
        end
        if connected && normalized_id == active_id
            existing.is_active = true
            existing.state_view = state_view
        end
    end

    if getfield(juno, :active_craft_id) === nothing
        setfield!(juno, :active_craft_id, active_id)
    end
    return nothing
end

function _apply_telemetry!(juno::JunoFacade, telemetry::TelemetryEnvelope)::Vector{AbstractEventView}
    active_id = isempty(telemetry.active_craft_id) ? nothing : telemetry.active_craft_id
    state_view = getfield(juno, :state)
    views = getfield(juno, :craft_views)

    for c in values(views)
        c.is_active = false
        c.state_view = nothing
    end

    for (cid, tcraft) in telemetry.crafts
        existing = get(views, cid, nothing)
        if existing === nothing
            existing = CraftView(juno, cid, tcraft.name)
            views[cid] = existing
        end
        existing.name = tcraft.name
        existing.is_active = (cid == active_id)
        if existing.is_active
            _replace!(state_view, tcraft.state)
            existing.state_view = state_view
        else
            sv = existing.state_view
            if sv === nothing || sv === state_view
                sv = StateView()
                existing.state_view = sv
            end
            _replace!(sv, tcraft.state)
        end
    end

    setfield!(juno, :active_craft_id, active_id)
    setfield!(juno, :target_view, _build_target_view(juno, telemetry.target))

    new_events = AbstractEventView[]
    for ev in telemetry.events
        push!(new_events, _build_event_view(ev))
    end
    append!(getfield(juno, :event_queue), new_events)
    for ev in new_events
        ev isa MessageReceivedEventView && push!(getfield(juno, :message_queue), ev)
    end
    return new_events
end

function _ensure_tracked(juno::JunoFacade, craft_id::AbstractString)
    normalized = _normalize_craft_id(craft_id)
    normalized == getfield(juno, :active_craft_id) && return nothing
    normalized in getfield(juno, :tracked_craft_ids) && return nothing
    _rpc_caller(juno) === nothing && return nothing
    desired = sort(collect(union(getfield(juno, :tracked_craft_ids), Set([normalized]))))
    try
        set_tracked_crafts!(juno, desired)
    catch e
        e isa JunoRpcError || rethrow()
    end
    return nothing
end

function _consume_display!(juno::JunoFacade)
    pending = getfield(juno, :pending_display)
    pending === nothing && return nothing
    text, seconds, remaining = pending
    if remaining <= 1
        setfield!(juno, :pending_display, nothing)
    else
        setfield!(juno, :pending_display, (text, seconds, remaining - 1))
    end
    return (text, seconds)
end

function _consume_flight_log!(juno::JunoFacade)
    p = getfield(juno, :pending_flight_log)
    setfield!(juno, :pending_flight_log, nothing)
    return p
end

function _consume_stage_activation!(juno::JunoFacade)
    p = getfield(juno, :pending_stage_activation)
    setfield!(juno, :pending_stage_activation, false)
    return p
end

function _consume_time_warp_mode!(juno::JunoFacade)
    p = getfield(juno, :pending_time_warp_mode)
    setfield!(juno, :pending_time_warp_mode, nothing)
    return p
end

function _consume_heading_lock_mode!(juno::JunoFacade)
    p = getfield(juno, :pending_heading_lock_mode)
    setfield!(juno, :pending_heading_lock_mode, nothing)
    return p
end

function _consume_heading_lock_vector!(juno::JunoFacade)
    p = getfield(juno, :pending_heading_lock_vector)
    setfield!(juno, :pending_heading_lock_vector, nothing)
    return p
end

function _consume_attitude_target!(juno::JunoFacade)
    p = getfield(juno, :pending_attitude_target)
    setfield!(juno, :pending_attitude_target, nothing)
    return p
end

function _consume_activation_group!(juno::JunoFacade)
    p = getfield(juno, :pending_activation_group)
    setfield!(juno, :pending_activation_group, nothing)
    return p
end

function _consume_target_burn_node!(juno::JunoFacade)
    p = getfield(juno, :pending_target_burn_node)
    setfield!(juno, :pending_target_burn_node, false)
    return p
end

function _consume_pid_gains_pitch!(juno::JunoFacade)
    p = getfield(juno, :pending_pid_gains_pitch)
    setfield!(juno, :pending_pid_gains_pitch, nothing)
    return p
end

function _consume_pid_gains_roll!(juno::JunoFacade)
    p = getfield(juno, :pending_pid_gains_roll)
    setfield!(juno, :pending_pid_gains_roll, nothing)
    return p
end

function _consume_messages!(juno::JunoFacade)::Vector{Dict{String,Any}}
    q = getfield(juno, :pending_messages)
    out = copy(q)
    empty!(q)
    return out
end
