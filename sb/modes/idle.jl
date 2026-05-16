using JunoIO

function JunoIO.mode_dispatch(::SuicideBurnProgram, ::Val{:idle}, juno::JunoIO.JunoFacade)
    if JunoIO.mode_just_entered(juno)
        JunoIO.display!(juno, "Hello"; duration=2.0)
    end

    if JunoIO.wait_until_done(juno, s -> s.vertical_speed < -1.0)
        JunoIO.set_mode!(juno, :falling)
    end
end
