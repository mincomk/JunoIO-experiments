@kwdef struct Snapshot
    seq::Int = -1
    time::Float64 = 0.0
    altitude_asl::Float64 = 0.0
    altitude_agl::Float64 = 0.0
    altitude_terrain::Float64 = 0.0
    mass::Float64 = 0.0
    fuel_mass_scaled::Float64 = 0.0
    remaining_fuel_in_stage_fraction::Float64 = 0.0
    remaining_monopropellant_fraction::Float64 = 0.0
    remaining_battery_fraction::Float64 = 0.0
    surface_speed::Float64 = 0.0
    horizontal_speed::Float64 = 0.0
    vertical_speed::Float64 = 0.0
    orbital_speed::Float64 = 0.0
    pitch::Float64 = 0.0
    bank_angle::Float64 = 0.0
    heading::Float64 = 0.0
    angle_of_attack::Float64 = 0.0
    side_slip::Float64 = 0.0
    latitude_deg::Float64 = 0.0
    longitude_deg::Float64 = 0.0
    distance_from_center::Float64 = 0.0
    acceleration::Float64 = 0.0
    drag_acceleration::Float64 = 0.0
    g_force::Float64 = 0.0
    angular_speed::Float64 = 0.0
    current_engine_thrust::Float64 = 0.0
    current_rcs_thrust_scaled::Float64 = 0.0
    active_engine_count::Int = 0
    active_rcs_count::Int = 0
    grounded::Bool = false
    in_water::Bool = false
    supports_warp_burn::Bool = false
    mach_number::Float64 = 0.0
    current_isp::Float64 = 0.0
    delta_v_stage::Float64 = 0.0
    thrust_to_weight_ratio::Float64 = 0.0
    remaining_burn_time::Float64 = 0.0
    fuel_all_stages_fraction::Float64 = 0.0
    weighted_throttle_response::Float64 = 0.0
    weighted_throttle_response_time::Float64 = 0.0
    planet_name::String = ""
    planet_radius::Float64 = 0.0
    planet_surface_gravity::Float64 = 0.0
    position_x::Float64 = 0.0
    position_y::Float64 = 0.0
    position_z::Float64 = 0.0
    velocity_x::Float64 = 0.0
    velocity_y::Float64 = 0.0
    velocity_z::Float64 = 0.0
    surface_velocity_x::Float64 = 0.0
    surface_velocity_y::Float64 = 0.0
    surface_velocity_z::Float64 = 0.0
    target_velocity_x::Float64 = 0.0
    target_velocity_y::Float64 = 0.0
    target_velocity_z::Float64 = 0.0
    acceleration_x::Float64 = 0.0
    acceleration_y::Float64 = 0.0
    acceleration_z::Float64 = 0.0
    angular_velocity_x::Float64 = 0.0
    angular_velocity_y::Float64 = 0.0
    angular_velocity_z::Float64 = 0.0
    craft_forward_x::Float64 = 0.0
    craft_forward_y::Float64 = 0.0
    craft_forward_z::Float64 = 0.0
    craft_right_x::Float64 = 0.0
    craft_right_y::Float64 = 0.0
    craft_right_z::Float64 = 0.0
    craft_up_x::Float64 = 0.0
    craft_up_y::Float64 = 0.0
    craft_up_z::Float64 = 0.0
    nav_north_x::Float64 = 0.0
    nav_north_y::Float64 = 0.0
    nav_north_z::Float64 = 0.0
    nav_east_x::Float64 = 0.0
    nav_east_y::Float64 = 0.0
    nav_east_z::Float64 = 0.0
    nav_up_x::Float64 = 0.0
    nav_up_y::Float64 = 0.0
    nav_up_z::Float64 = 0.0
    nav_craft_roll_axis_x::Float64 = 0.0
    nav_craft_roll_axis_y::Float64 = 0.0
    nav_craft_roll_axis_z::Float64 = 0.0
    nav_craft_pitch_axis_x::Float64 = 0.0
    nav_craft_pitch_axis_y::Float64 = 0.0
    nav_craft_pitch_axis_z::Float64 = 0.0
    nav_craft_yaw_axis_x::Float64 = 0.0
    nav_craft_yaw_axis_y::Float64 = 0.0
    nav_craft_yaw_axis_z::Float64 = 0.0
    body_velocity_forward::Float64 = 0.0
    body_velocity_right::Float64 = 0.0
    body_velocity_up::Float64 = 0.0
    surface_body_velocity_forward::Float64 = 0.0
    surface_body_velocity_right::Float64 = 0.0
    surface_body_velocity_up::Float64 = 0.0
    control_throttle::Float64 = 0.0
    control_pitch::Float64 = 0.0
    control_roll::Float64 = 0.0
    control_yaw::Float64 = 0.0
    control_brake::Float64 = 0.0
    control_translate_forward::Float64 = 0.0
    control_translate_right::Float64 = 0.0
    control_translate_up::Float64 = 0.0
    control_slider_1::Float64 = 0.0
    control_slider_2::Float64 = 0.0
    control_slider_3::Float64 = 0.0
    control_slider_4::Float64 = 0.0
    control_translation_mode_enabled::Bool = false
    control_pitch_input_received::Bool = false
    control_roll_input_received::Bool = false
    control_yaw_input_received::Bool = false
    environment_air_density::Float64 = 0.0
    environment_air_pressure::Float64 = 0.0
    environment_temperature::Float64 = 0.0
    environment_speed_of_sound::Float64 = 0.0
    environment_atmosphere_height::Float64 = 0.0
    environment_sample_altitude::Float64 = 0.0
    environment_surface_air_density::Float64 = 0.0
    max_engine_thrust::Float64 = 0.0
    gravity_acceleration::Float64 = 0.0
    gravity_acceleration_x::Float64 = 0.0
    gravity_acceleration_y::Float64 = 0.0
    gravity_acceleration_z::Float64 = 0.0
    engine_force_x::Float64 = 0.0
    engine_force_y::Float64 = 0.0
    engine_force_z::Float64 = 0.0
    lift_force_x::Float64 = 0.0
    lift_force_y::Float64 = 0.0
    lift_force_z::Float64 = 0.0
    drag_force_x::Float64 = 0.0
    drag_force_y::Float64 = 0.0
    drag_force_z::Float64 = 0.0
    solar_radiation_intensity::Float64 = 0.0
    orbit_apoapsis_altitude::Float64 = 0.0
    orbit_apoapsis_time::Float64 = 0.0
    orbit_periapsis_altitude::Float64 = 0.0
    orbit_periapsis_time::Float64 = 0.0
    orbit_eccentricity::Float64 = 0.0
    orbit_inclination_rad::Float64 = 0.0
    orbit_period::Float64 = 0.0
    frame_delta_time::Float64 = 0.0
    time_since_launch::Float64 = 0.0
    total_time::Float64 = 0.0
    warp_amount::Float64 = 0.0
    real_time::Float64 = 0.0
end

const SNAPSHOT_FIELD_NAMES = Set(fieldnames(Snapshot))

_as_float(value, default::Float64=0.0) =
    value isa Real ? Float64(value) : default

_as_int(value, default::Int=0) =
    value isa Bool ? Int(value) :
    value isa Integer ? Int(value) :
    value isa Real ? Int(value) :
    default

_as_bool(value, default::Bool=false) =
    value isa Bool ? value : default

_as_str(value, default::String="") =
    value isa AbstractString ? String(value) : default

function build_snapshot(seq::Integer, time_value::Real, state)::Snapshot
    kwargs = Dict{Symbol,Any}(:seq => Int(seq), :time => Float64(time_value))
    for name in SNAPSHOT_FIELD_NAMES
        name === :seq && continue
        name === :time && continue
        key = String(name)
        if haskey(state, key)
            ftype = fieldtype(Snapshot, name)
            raw = state[key]
            if ftype === Float64
                kwargs[name] = _as_float(raw)
            elseif ftype === Int
                kwargs[name] = _as_int(raw)
            elseif ftype === Bool
                kwargs[name] = _as_bool(raw)
            elseif ftype === String
                kwargs[name] = _as_str(raw)
            else
                kwargs[name] = raw
            end
        end
    end
    return Snapshot(; kwargs...)
end
