using JunoIO

function JunoIO.mode_dispatch(::SuicideBurnProgram, ::Val{:falling}, juno::JunoIO.JunoFacade)
    if JunoIO.mode_just_entered(juno)
        JunoIO.display!(juno, "Falling"; duration=2.0)
    end

    floor_agl = 10.0
    p = calculate_p(floor_agl, juno)

    if p <= 0.0
        juno.control.throttle = 1.0
    end

    if juno.state.vertical_speed >= -1.0
        JunoIO.set_mode!(juno, :landing)
    end
end

calculate_p(floor_agl::Float64, juno::JunoIO.JunoFacade) =
    let
        A = (juno.state.max_engine_thrust / juno.state.mass) - juno.state.gravity_acceleration
        t = -(juno.state.vertical_speed / A)
        (juno.state.altitude_agl - floor_agl) + (juno.state.vertical_speed * t) + (0.5 * A * t^2)
    end
