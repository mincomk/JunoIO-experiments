using JunoIO

function JunoIO.mode_dispatch(p::SuicideBurnProgram, ::Val{:landing}, juno::JunoIO.JunoFacade)
    if JunoIO.mode_just_entered(juno)
        JunoIO.display!(juno, "Entering landing mode"; duration=2.0)
        reset!(p.vspeed_pid)
    end

    dt = juno.state.frame_delta_time / 1000.0
    v = update!(p.vspeed_pid, juno.state.vertical_speed, -1.0, dt)
    juno.control.throttle = clamp(v, 0.0, 1.0)

    if juno.state.grounded
        JunoIO.display!(juno, "Landed!"; duration=5.0)
        juno.control.throttle = 0.0
        JunoIO.set_mode!(juno, :idle)
    end

end
