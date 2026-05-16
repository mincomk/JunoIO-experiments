function _safe_clamp(value, lo::Float64, hi::Float64)::Float64
    v = Float64(value)
    isfinite(v) || return lo
    return clamp(v, lo, hi)
end

const _CONTROL_PROPS_AXES = (
    :pitch, :roll, :yaw,
    :translate_forward, :translate_right, :translate_up,
    :slider_1, :slider_2, :slider_3, :slider_4,
)

const _CONTROL_PROPS_UNIT = (:throttle, :brake)
const _CONTROL_PROPS_ALL = (
    :throttle, :pitch, :roll, :yaw, :brake,
    :translate_forward, :translate_right, :translate_up,
    :slider_1, :slider_2, :slider_3, :slider_4,
    :translation_mode_enabled,
)

mutable struct ControlState
    throttle::Float64
    pitch::Float64
    roll::Float64
    yaw::Float64
    brake::Float64
    translate_forward::Float64
    translate_right::Float64
    translate_up::Float64
    slider_1::Float64
    slider_2::Float64
    slider_3::Float64
    slider_4::Float64
    translation_mode_enabled::Bool
    set_flags::Dict{Symbol,Bool}
end

function ControlState()
    return ControlState(
        0.0, 0.0, 0.0, 0.0, 0.0,
        0.0, 0.0, 0.0,
        0.0, 0.0, 0.0, 0.0,
        false,
        Dict{Symbol,Bool}(),
    )
end

function reset!(c::ControlState)
    c.throttle = 0.0
    c.pitch = 0.0
    c.roll = 0.0
    c.yaw = 0.0
    c.brake = 0.0
    c.translate_forward = 0.0
    c.translate_right = 0.0
    c.translate_up = 0.0
    c.slider_1 = 0.0
    c.slider_2 = 0.0
    c.slider_3 = 0.0
    c.slider_4 = 0.0
    c.translation_mode_enabled = false
    empty!(c.set_flags)
    return c
end

function Base.setproperty!(c::ControlState, name::Symbol, value)
    if name === :throttle || name === :brake
        setfield!(c, name, _safe_clamp(value, 0.0, 1.0))
        getfield(c, :set_flags)[name] = true
        return getfield(c, name)
    elseif name in _CONTROL_PROPS_AXES
        setfield!(c, name, _safe_clamp(value, -1.0, 1.0))
        getfield(c, :set_flags)[name] = true
        return getfield(c, name)
    elseif name === :translation_mode_enabled
        setfield!(c, name, Bool(value))
        getfield(c, :set_flags)[name] = true
        return getfield(c, name)
    else
        setfield!(c, name, value)
        return value
    end
end

function as_dict(c::ControlState)::Dict{String,Any}
    out = Dict{String,Any}()
    flags = getfield(c, :set_flags)
    for name in _CONTROL_PROPS_ALL
        if get(flags, name, false)
            out[String(name)] = getfield(c, name)
        end
    end
    return out
end
