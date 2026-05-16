abstract type AbstractJunoFacade end

const _STATE_VECTOR_ALIASES = let
    base = Dict{Symbol,NTuple{3,Symbol}}()
    fields_set = SNAPSHOT_FIELD_NAMES
    for f in fieldnames(Snapshot)
        s = String(f)
        if endswith(s, "_x")
            prefix = s[1:end-2]
            y_sym = Symbol(prefix * "_y")
            z_sym = Symbol(prefix * "_z")
            if y_sym in fields_set && z_sym in fields_set
                base[Symbol(prefix)] = (f, y_sym, z_sym)
            end
        end
    end

    excluded = (:velocity, :surface_velocity, :target_velocity)
    colliding = Dict{Symbol,NTuple{3,Symbol}}()
    for (alias, comps) in base
        if alias in fields_set
            colliding[alias] = comps
        end
    end

    result = Dict{Symbol,NTuple{3,Symbol}}()
    for (alias, comps) in base
        alias in excluded && continue
        alias in fields_set && continue
        result[alias] = comps
    end
    haskey(base, :velocity) && (result[:velocity_orbit] = base[:velocity])
    haskey(base, :surface_velocity) && (result[:velocity_surface] = base[:surface_velocity])
    haskey(base, :target_velocity) && (result[:velocity_target] = base[:target_velocity])
    for (alias, comps) in colliding
        result[Symbol(String(alias) * "_vector")] = comps
    end
    result
end

mutable struct StateView
    snapshot::Snapshot
end

StateView() = StateView(Snapshot())

function Base.getproperty(s::StateView, name::Symbol)
    if name === :snapshot
        return getfield(s, :snapshot)
    end
    snap = getfield(s, :snapshot)
    if name in SNAPSHOT_FIELD_NAMES
        return getfield(snap, name)
    end
    components = get(_STATE_VECTOR_ALIASES, name, nothing)
    if components !== nothing
        return Float64[
            getfield(snap, components[1]),
            getfield(snap, components[2]),
            getfield(snap, components[3]),
        ]
    end
    return getfield(snap, name)
end

Base.propertynames(s::StateView) =
    Tuple(union(fieldnames(Snapshot), keys(_STATE_VECTOR_ALIASES)))

function _replace!(s::StateView, snap::Snapshot)
    setfield!(s, :snapshot, snap)
    return s
end

function _normalize_craft_id(craft_id)::String
    if craft_id isa Integer
        return "craft_$(Int(craft_id))"
    end
    text = strip(String(craft_id))
    startswith(text, "craft_") && return String(text)
    if all(isdigit, text) && !isempty(text)
        return "craft_$text"
    end
    return String(text)
end

_vector3_to_array(::Nothing) = nothing
_vector3_to_array(v::TelemetryVector3) = Float64[v.x, v.y, v.z]

struct BodyRefView
    body_id::String
    name::String
end

BodyRefView(ref::TelemetryBodyRef) = BodyRefView(ref.body_id, ref.name)

Base.show(io::IO, b::BodyRefView) =
    print(io, "BodyRefView(body_id=", repr(b.body_id), ", name=", repr(b.name), ")")

struct BodyView
    payload::Dict{String,Any}
end

function _maybe_float(payload::Dict{String,Any}, key::String)
    v = get(payload, key, nothing)
    return v isa Real ? Float64(v) : nothing
end

function _maybe_str(payload::Dict{String,Any}, key::String)
    v = get(payload, key, nothing)
    return v isa AbstractString ? String(v) : nothing
end

function _body_parent_ref(payload::Dict{String,Any})::Union{BodyRefView,Nothing}
    bid = get(payload, "parent_body_id", nothing)
    bname = get(payload, "parent_body_name", nothing)
    if !(bid isa AbstractString) && !(bname isa AbstractString)
        return nothing
    end
    return BodyRefView(
        bid isa AbstractString ? String(bid) : "",
        bname isa AbstractString ? String(bname) : "",
    )
end

function _body_orbit_dict(payload::Dict{String,Any})::Dict{String,Union{Float64,Nothing}}
    keys_list = (
        "apoapsis", "periapsis", "period", "inclination_rad", "eccentricity",
        "semi_major_axis", "semi_minor_axis", "true_anomaly", "mean_anomaly",
        "periapsis_argument", "right_ascension",
    )
    out = Dict{String,Union{Float64,Nothing}}()
    for k in keys_list
        out[k] = _maybe_float(payload, "orbit_$k")
    end
    return out
end

function Base.getproperty(b::BodyView, sym::Symbol)
    sym === :payload && return getfield(b, :payload)
    payload = getfield(b, :payload)
    if sym === :body_id
        return String(get(payload, "body_id", ""))
    elseif sym === :name
        return String(get(payload, "name", ""))
    elseif sym === :parent_body
        return _body_parent_ref(payload)
    elseif sym === :child_body_ids
        raw = get(payload, "child_body_ids", nothing)
        raw isa AbstractVector || return String[]
        return String[String(v) for v in raw if v isa AbstractString]
    elseif sym === :craft_ids
        raw = get(payload, "craft_ids", nothing)
        raw isa AbstractVector || return String[]
        return String[String(v) for v in raw if v isa AbstractString]
    elseif sym === :mass
        return _maybe_float(payload, "mass")
    elseif sym === :radius
        return _maybe_float(payload, "radius")
    elseif sym === :surface_gravity
        return _maybe_float(payload, "surface_gravity")
    elseif sym === :sphere_of_influence
        return _maybe_float(payload, "sphere_of_influence")
    elseif sym === :angular_velocity
        return _maybe_float(payload, "angular_velocity")
    elseif sym === :has_water
        return Bool(get(payload, "has_water", false))
    elseif sym === :has_terrain_physics
        return Bool(get(payload, "has_terrain_physics", false))
    elseif sym === :orbit
        return _body_orbit_dict(payload)
    end
    return getfield(b, sym)
end

Base.show(io::IO, b::BodyView) =
    print(io, "BodyView(body_id=", repr(b.body_id), ", name=", repr(b.name), ")")

struct PartView
    facade::AbstractJunoFacade
    payload::Dict{String,Any}
end

function Base.getproperty(p::PartView, name::Symbol)
    if name === :facade || name === :payload
        return getfield(p, name)
    end
    payload = getfield(p, :payload)
    if name === :part_id
        return Int(get(payload, "part_id", 0))
    elseif name === :name
        return String(get(payload, "name", ""))
    elseif name === :craft_id
        return String(get(payload, "craft_id", ""))
    elseif name === :craft_name
        return String(get(payload, "craft_name", ""))
    elseif name === :part_type
        return String(get(payload, "part_type", ""))
    elseif name === :mass
        return _maybe_float(payload, "mass")
    elseif name === :drag_scale
        return _maybe_float(payload, "drag_scale")
    elseif name === :temperature
        return _maybe_float(payload, "temperature")
    elseif name === :activated
        return Bool(get(payload, "activated", false))
    elseif name === :enabled
        return Bool(get(payload, "enabled", false))
    elseif name === :destroyed
        return Bool(get(payload, "destroyed", false))
    elseif name === :position
        return _dict_xyz(get(payload, "position", nothing))
    elseif name === :local_position
        return _dict_xyz(get(payload, "local_position", nothing))
    end
    return getfield(p, name)
end

function _dict_xyz(value)::Union{Vector{Float64},Nothing}
    value isa AbstractDict || return nothing
    x = get(value, "x", nothing); y = get(value, "y", nothing); z = get(value, "z", nothing)
    (x isa Real && y isa Real && z isa Real) || return nothing
    return Float64[Float64(x), Float64(y), Float64(z)]
end

Base.show(io::IO, p::PartView) = print(
    io,
    "PartView(part_id=", p.part_id,
    ", name=", repr(p.name),
    ", craft_id=", repr(p.craft_id), ")",
)

struct RaycastHitView
    facade::AbstractJunoFacade
    payload::Dict{String,Any}
end

function Base.getproperty(h::RaycastHitView, name::Symbol)
    if name === :facade || name === :payload
        return getfield(h, name)
    end
    payload = getfield(h, :payload)
    if name === :hit_type
        return String(get(payload, "hit_type", "unknown"))
    elseif name === :distance
        v = get(payload, "distance", 0.0)
        return v isa Real ? Float64(v) : 0.0
    elseif name === :point
        v = get(payload, "point", Dict{String,Any}())
        return _dict_xyz_default(v)
    elseif name === :normal
        v = get(payload, "normal", Dict{String,Any}())
        return _dict_xyz_default(v)
    elseif name === :part
        part = get(payload, "part", nothing)
        return part isa AbstractDict ?
            PartView(getfield(h, :facade), Dict{String,Any}(string(k) => v for (k, v) in part)) : nothing
    end
    return getfield(h, name)
end

function _dict_xyz_default(value)::Vector{Float64}
    if value isa AbstractDict
        x = get(value, "x", 0.0); y = get(value, "y", 0.0); z = get(value, "z", 0.0)
        return Float64[
            x isa Real ? Float64(x) : 0.0,
            y isa Real ? Float64(y) : 0.0,
            z isa Real ? Float64(z) : 0.0,
        ]
    end
    return Float64[0.0, 0.0, 0.0]
end

Base.show(io::IO, h::RaycastHitView) =
    print(io, "RaycastHitView(hit_type=", repr(h.hit_type), ", distance=", h.distance, ")")

abstract type AbstractTargetView end

struct CraftTargetView <: AbstractTargetView
    facade::AbstractJunoFacade
    target::TelemetryTarget
end

struct BodyTargetView <: AbstractTargetView
    facade::AbstractJunoFacade
    target::TelemetryTarget
end

struct LandmarkTargetView <: AbstractTargetView
    facade::AbstractJunoFacade
    target::TelemetryTarget
end

struct PositionTargetView <: AbstractTargetView
    facade::AbstractJunoFacade
    target::TelemetryTarget
end

struct PartTargetView <: AbstractTargetView
    facade::AbstractJunoFacade
    target::TelemetryTarget
end

struct GenericTargetView <: AbstractTargetView
    facade::AbstractJunoFacade
    target::TelemetryTarget
end

function _target_base(t::AbstractTargetView, name::Symbol)
    tgt = getfield(t, :target)
    if name === :target_type
        return tgt.target_type
    elseif name === :target_id
        return tgt.target_id
    elseif name === :name
        return tgt.name
    elseif name === :parent_body
        pb = tgt.parent_body
        return pb === nothing ? nothing : BodyRefView(pb)
    elseif name === :position
        return _vector3_to_array(tgt.position)
    elseif name === :velocity
        return _vector3_to_array(tgt.velocity)
    end
    return nothing
end

function Base.getproperty(t::CraftTargetView, name::Symbol)
    name === :facade && return getfield(t, :facade)
    name === :target && return getfield(t, :target)
    base = _target_base(t, name)
    base === nothing || return base
    tgt = getfield(t, :target)
    if name === :craft_id
        return tgt.craft_id !== nothing ? tgt.craft_id :
               !isempty(tgt.target_id) ? tgt.target_id : nothing
    elseif name === :craft
        cid = (tgt.craft_id !== nothing && !isempty(tgt.craft_id)) ? tgt.craft_id :
              !isempty(tgt.target_id) ? tgt.target_id : nothing
        return cid === nothing ? nothing : get_craft(getfield(t, :facade), cid)
    elseif name === :state
        c = getproperty(t, :craft)
        return c === nothing ? nothing : c.state
    end
    return getfield(t, name)
end

function Base.getproperty(t::BodyTargetView, name::Symbol)
    name === :facade && return getfield(t, :facade)
    name === :target && return getfield(t, :target)
    base = _target_base(t, name)
    base === nothing || return base
    tgt = getfield(t, :target)
    if name === :body_id
        return tgt.body_id !== nothing ? tgt.body_id :
               !isempty(tgt.target_id) ? tgt.target_id : nothing
    elseif name === :radius
        return tgt.radius
    elseif name === :mass
        return tgt.mass
    elseif name === :mu
        return tgt.mu
    elseif name === :angular_velocity
        return tgt.angular_velocity
    end
    return getfield(t, name)
end

function Base.getproperty(t::LandmarkTargetView, name::Symbol)
    name === :facade && return getfield(t, :facade)
    name === :target && return getfield(t, :target)
    base = _target_base(t, name)
    base === nothing || return base
    tgt = getfield(t, :target)
    if name === :landmark_id
        return tgt.landmark_id !== nothing ? tgt.landmark_id :
               !isempty(tgt.target_id) ? tgt.target_id : nothing
    elseif name === :latitude_deg
        return tgt.latitude_deg
    elseif name === :longitude_deg
        return tgt.longitude_deg
    end
    return getfield(t, name)
end

function Base.getproperty(t::PositionTargetView, name::Symbol)
    name === :facade && return getfield(t, :facade)
    name === :target && return getfield(t, :target)
    base = _target_base(t, name)
    base === nothing || return base
    return getfield(t, name)
end

function Base.getproperty(t::PartTargetView, name::Symbol)
    name === :facade && return getfield(t, :facade)
    name === :target && return getfield(t, :target)
    base = _target_base(t, name)
    base === nothing || return base
    tgt = getfield(t, :target)
    if name === :part_id
        return tgt.part_id
    elseif name === :part_name
        return tgt.part_name
    elseif name === :parent_craft_id
        return tgt.parent_craft_id
    elseif name === :parent_craft_name
        return tgt.parent_craft_name
    end
    return getfield(t, name)
end

function Base.getproperty(t::GenericTargetView, name::Symbol)
    name === :facade && return getfield(t, :facade)
    name === :target && return getfield(t, :target)
    base = _target_base(t, name)
    base === nothing || return base
    return getfield(t, name)
end

function _build_target_view(facade::AbstractJunoFacade, target::Union{TelemetryTarget,Nothing})
    target === nothing && return nothing
    t = target.target_type
    if t == "craft"
        return CraftTargetView(facade, target)
    elseif t == "body"
        return BodyTargetView(facade, target)
    elseif t == "landmark"
        return LandmarkTargetView(facade, target)
    elseif t == "part"
        return PartTargetView(facade, target)
    elseif t == "position"
        return PositionTargetView(facade, target)
    end
    return GenericTargetView(facade, target)
end

abstract type AbstractEventView end

struct BaseEventView <: AbstractEventView
    event::TelemetryEvent
end

struct CollisionEventView <: AbstractEventView
    event::TelemetryEvent
end

struct PartExplodedEventView <: AbstractEventView
    event::TelemetryEvent
end

struct CraftDockedEventView <: AbstractEventView
    event::TelemetryEvent
end

struct EnteredSoiEventView <: AbstractEventView
    event::TelemetryEvent
end

struct MessageReceivedEventView <: AbstractEventView
    event::TelemetryEvent
end

event_type(ev::AbstractEventView) = ev.event.event_type
event_id(ev::AbstractEventView) = ev.event.event_id
event_time(ev::AbstractEventView) = ev.event.time

function Base.getproperty(ev::BaseEventView, name::Symbol)
    name === :event && return getfield(ev, :event)
    e = getfield(ev, :event)
    name === :event_type && return e.event_type
    name === :event_id && return e.event_id
    name === :time && return e.time
    name === :craft_id && return e.craft_id
    name === :craft_name && return e.craft_name
    name === :parent_body && return e.parent_body === nothing ? nothing : BodyRefView(e.parent_body)
    return getfield(ev, name)
end

function Base.getproperty(ev::CollisionEventView, name::Symbol)
    name === :event && return getfield(ev, :event)
    e = getfield(ev, :event)
    if name === :event_type
        return e.event_type
    elseif name === :event_id
        return e.event_id
    elseif name === :time
        return e.time
    elseif name === :craft_id
        return e.craft_id
    elseif name === :craft_name
        return e.craft_name
    elseif name === :parent_body
        return e.parent_body === nothing ? nothing : BodyRefView(e.parent_body)
    elseif name === :part_id
        return e.part_id
    elseif name === :part_name
        return e.part_name
    elseif name === :other_part_id
        return e.other_part_id
    elseif name === :other_part_name
        return e.other_part_name
    elseif name === :other_craft_id
        return e.other_craft_id
    elseif name === :other_craft_name
        return e.other_craft_name
    elseif name === :relative_velocity
        return e.relative_velocity
    elseif name === :impulse
        return e.impulse
    elseif name === :is_ground_collision
        return e.is_ground_collision
    elseif name === :point
        return _vector3_to_array(e.point)
    elseif name === :normal
        return _vector3_to_array(e.normal)
    end
    return getfield(ev, name)
end

function Base.getproperty(ev::PartExplodedEventView, name::Symbol)
    name === :event && return getfield(ev, :event)
    e = getfield(ev, :event)
    if name === :event_type
        return e.event_type
    elseif name === :event_id
        return e.event_id
    elseif name === :time
        return e.time
    elseif name === :craft_id
        return e.craft_id
    elseif name === :craft_name
        return e.craft_name
    elseif name === :parent_body
        return e.parent_body === nothing ? nothing : BodyRefView(e.parent_body)
    elseif name === :part_id
        return e.part_id
    elseif name === :part_name
        return e.part_name
    end
    return getfield(ev, name)
end

function Base.getproperty(ev::CraftDockedEventView, name::Symbol)
    name === :event && return getfield(ev, :event)
    e = getfield(ev, :event)
    if name === :event_type
        return e.event_type
    elseif name === :event_id
        return e.event_id
    elseif name === :time
        return e.time
    elseif name === :craft_id
        return e.craft_id
    elseif name === :craft_name
        return e.craft_name
    elseif name === :parent_body
        return e.parent_body === nothing ? nothing : BodyRefView(e.parent_body)
    elseif name === :other_craft_id
        return e.other_craft_id
    elseif name === :other_craft_name
        return e.other_craft_name
    end
    return getfield(ev, name)
end

function Base.getproperty(ev::EnteredSoiEventView, name::Symbol)
    name === :event && return getfield(ev, :event)
    e = getfield(ev, :event)
    if name === :event_type
        return e.event_type
    elseif name === :event_id
        return e.event_id
    elseif name === :time
        return e.time
    elseif name === :craft_id
        return e.craft_id
    elseif name === :craft_name
        return e.craft_name
    elseif name === :parent_body
        return e.parent_body === nothing ? nothing : BodyRefView(e.parent_body)
    elseif name === :new_parent_body
        return e.new_parent_body === nothing ? nothing : BodyRefView(e.new_parent_body)
    end
    return getfield(ev, name)
end

function Base.getproperty(ev::MessageReceivedEventView, name::Symbol)
    name === :event && return getfield(ev, :event)
    e = getfield(ev, :event)
    if name === :event_type
        return e.event_type
    elseif name === :event_id
        return e.event_id
    elseif name === :time
        return e.time
    elseif name === :craft_id
        return e.craft_id
    elseif name === :craft_name
        return e.craft_name
    elseif name === :parent_body
        return e.parent_body === nothing ? nothing : BodyRefView(e.parent_body)
    elseif name === :message
        return e.message_name
    elseif name === :data
        return e.message_data
    elseif name === :sender_craft_id
        return e.sender_craft_id
    elseif name === :sender_craft_name
        return e.sender_craft_name
    elseif name === :delivery_scope
        return e.delivery_scope
    end
    return getfield(ev, name)
end

function _build_event_view(event::TelemetryEvent)
    et = event.event_type
    if et == "collision"
        return CollisionEventView(event)
    elseif et == "part_exploded"
        return PartExplodedEventView(event)
    elseif et == "craft_docked"
        return CraftDockedEventView(event)
    elseif et == "entered_soi"
        return EnteredSoiEventView(event)
    elseif et == "message_received"
        return MessageReceivedEventView(event)
    end
    return BaseEventView(event)
end

mutable struct CraftView
    facade::AbstractJunoFacade
    craft_id::String
    name::String
    is_active::Bool
    state_view::Union{StateView,Nothing}
end

CraftView(facade::AbstractJunoFacade, craft_id::AbstractString, name::AbstractString;
          is_active::Bool=false, state_view::Union{StateView,Nothing}=nothing) =
    CraftView(facade, _normalize_craft_id(craft_id), String(name), is_active, state_view)

function Base.getproperty(c::CraftView, sym::Symbol)
    if sym === :state
        sv = getfield(c, :state_view)
        if sv === nothing && !getfield(c, :is_active)
            _ensure_tracked(getfield(c, :facade), getfield(c, :craft_id))
        end
        return getfield(c, :state_view)
    elseif sym === :parts
        return PartsCollectionView(getfield(c, :facade), getfield(c, :craft_id))
    end
    return getfield(c, sym)
end

Base.show(io::IO, c::CraftView) = print(
    io,
    "CraftView(craft_id=", repr(c.craft_id),
    ", name=", repr(c.name),
    ", is_active=", c.is_active, ")",
)

struct PartsCollectionView <: AbstractDict{Int,PartView}
    facade::AbstractJunoFacade
    craft_id::Union{String,Nothing}
end

PartsCollectionView(facade::AbstractJunoFacade) = PartsCollectionView(facade, nothing)

function Base.getindex(coll::PartsCollectionView, part_id::Integer)
    part = get_part(coll.facade, Int(part_id); craft_id=coll.craft_id)
    part === nothing && throw(KeyError(part_id))
    return part
end

function Base.iterate(coll::PartsCollectionView, state=nothing)
    parts = list_parts(coll.facade; craft_id=coll.craft_id)
    if state === nothing
        isempty(parts) && return nothing
        return (parts[1].part_id => parts[1], 2)
    end
    state > length(parts) && return nothing
    return (parts[state].part_id => parts[state], state + 1)
end

Base.length(coll::PartsCollectionView) = length(list_parts(coll.facade; craft_id=coll.craft_id))

struct BodiesCollectionView <: AbstractDict{String,BodyView}
    facade::AbstractJunoFacade
end

function Base.getindex(coll::BodiesCollectionView, body_id::AbstractString)
    body = get_body(coll.facade, String(body_id))
    body === nothing && throw(KeyError(body_id))
    return body
end

function Base.iterate(coll::BodiesCollectionView, state=nothing)
    cache = _body_cache(coll.facade)
    keys_list = collect(keys(cache))
    if state === nothing
        isempty(keys_list) && return nothing
        return (keys_list[1] => cache[keys_list[1]], 2)
    end
    state > length(keys_list) && return nothing
    return (keys_list[state] => cache[keys_list[state]], state + 1)
end

Base.length(coll::BodiesCollectionView) = length(_body_cache(coll.facade))

struct CraftCollectionView <: AbstractDict{String,CraftView}
    facade::AbstractJunoFacade
end

function Base.getindex(coll::CraftCollectionView, craft_id::AbstractString)
    _discover_crafts!(coll.facade)
    normalized = _normalize_craft_id(craft_id)
    views = _craft_views(coll.facade)
    haskey(views, normalized) || throw(KeyError(craft_id))
    return views[normalized]
end

function Base.iterate(coll::CraftCollectionView, state=nothing)
    _discover_crafts!(coll.facade)
    views = _craft_views(coll.facade)
    keys_list = collect(keys(views))
    if state === nothing
        isempty(keys_list) && return nothing
        return (keys_list[1] => views[keys_list[1]], 2)
    end
    state > length(keys_list) && return nothing
    return (keys_list[state] => views[keys_list[state]], state + 1)
end

function Base.length(coll::CraftCollectionView)
    _discover_crafts!(coll.facade)
    return length(_craft_views(coll.facade))
end

struct CraftsByNameCollectionView <: AbstractDict{String,Vector{CraftView}}
    facade::AbstractJunoFacade
end

function Base.getindex(coll::CraftsByNameCollectionView, name::AbstractString)
    _discover_crafts!(coll.facade)
    by_name = _crafts_by_name(coll.facade)
    return get(by_name, String(name), CraftView[])
end

function Base.iterate(coll::CraftsByNameCollectionView, state=nothing)
    _discover_crafts!(coll.facade)
    by_name = _crafts_by_name(coll.facade)
    keys_list = collect(keys(by_name))
    if state === nothing
        isempty(keys_list) && return nothing
        return (keys_list[1] => by_name[keys_list[1]], 2)
    end
    state > length(keys_list) && return nothing
    return (keys_list[state] => by_name[keys_list[state]], state + 1)
end

function Base.length(coll::CraftsByNameCollectionView)
    _discover_crafts!(coll.facade)
    return length(_crafts_by_name(coll.facade))
end
