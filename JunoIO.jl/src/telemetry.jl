struct TelemetryVector3
    x::Float64
    y::Float64
    z::Float64
end

TelemetryVector3() = TelemetryVector3(0.0, 0.0, 0.0)

struct TelemetryBodyRef
    body_id::String
    name::String
end

TelemetryBodyRef() = TelemetryBodyRef("", "")

struct TelemetryCraft
    craft_id::String
    name::String
    state::Snapshot
end

TelemetryCraft() = TelemetryCraft("", "", Snapshot())

@kwdef struct TelemetryTarget
    target_type::String = ""
    target_id::String = ""
    name::String = ""
    parent_body::Union{TelemetryBodyRef,Nothing} = nothing
    position::Union{TelemetryVector3,Nothing} = nothing
    velocity::Union{TelemetryVector3,Nothing} = nothing
    craft_id::Union{String,Nothing} = nothing
    part_id::Union{Int,Nothing} = nothing
    part_name::Union{String,Nothing} = nothing
    parent_craft_id::Union{String,Nothing} = nothing
    parent_craft_name::Union{String,Nothing} = nothing
    body_id::Union{String,Nothing} = nothing
    radius::Union{Float64,Nothing} = nothing
    mass::Union{Float64,Nothing} = nothing
    mu::Union{Float64,Nothing} = nothing
    angular_velocity::Union{Float64,Nothing} = nothing
    landmark_id::Union{String,Nothing} = nothing
    latitude_deg::Union{Float64,Nothing} = nothing
    longitude_deg::Union{Float64,Nothing} = nothing
end

@kwdef struct TelemetryEvent
    event_type::String = ""
    event_id::String = ""
    time::Float64 = 0.0
    craft_id::Union{String,Nothing} = nothing
    craft_name::Union{String,Nothing} = nothing
    sender_craft_id::Union{String,Nothing} = nothing
    sender_craft_name::Union{String,Nothing} = nothing
    other_craft_id::Union{String,Nothing} = nothing
    other_craft_name::Union{String,Nothing} = nothing
    part_id::Union{Int,Nothing} = nothing
    part_name::Union{String,Nothing} = nothing
    other_part_id::Union{Int,Nothing} = nothing
    other_part_name::Union{String,Nothing} = nothing
    message_name::Union{String,Nothing} = nothing
    message_data::Any = nothing
    delivery_scope::Union{String,Nothing} = nothing
    parent_body::Union{TelemetryBodyRef,Nothing} = nothing
    new_parent_body::Union{TelemetryBodyRef,Nothing} = nothing
    relative_velocity::Union{Float64,Nothing} = nothing
    impulse::Union{Float64,Nothing} = nothing
    is_ground_collision::Union{Bool,Nothing} = nothing
    point::Union{TelemetryVector3,Nothing} = nothing
    normal::Union{TelemetryVector3,Nothing} = nothing
end

@kwdef struct TelemetryEnvelope
    seq::Int = -1
    time::Float64 = 0.0
    active_craft_id::String = ""
    crafts::Dict{String,TelemetryCraft} = Dict{String,TelemetryCraft}()
    target::Union{TelemetryTarget,Nothing} = nothing
    events::Vector{TelemetryEvent} = TelemetryEvent[]
end
