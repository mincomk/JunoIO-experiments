using JunoIO

mutable struct SuicideBurnProgram <: JunoIO.AbstractJunoProgram end

JunoIO.on_start(::SuicideBurnProgram, juno) = JunoIO.set_mode!(juno, :idle)

function JunoIO.mode_dispatch(::SuicideBurnProgram, ::Val{:idle}, juno::JunoIO.JunoFacade)
    JunoIO.wait_until_done(juno, juno.state.vertical_speed < -1.0) && JunoIO.set_mode!(juno, :falling)
end

function JunoIO.mode_dispatch(::SuicideBurnProgram, ::Val{:falling}, juno::JunoIO.JunoFacade)
    floor_agl = 10.0
    p = calculate_p(floor_agl, juno)

    if p <= 0.0
        juno.state.throttle = 1.0
    end

    if juno.state.vertical_speed >= -1.0
        JunoIO.set_mode!(juno, :landing)
    end
end

function calculate_p(floor_agl::Float64, juno::JunoIO.JunoFacade)
    A = (juno.state.max_engine_thrust / juno.state.mass) - juno.state.gravity_acceleration
    t = -(juno.state.vertical_speed / A)
    p = (juno.state.altitude_agl - floor_agl) + (juno.state.vertical_speed * t) + (0.5 * A * t^2)

    return p
end
