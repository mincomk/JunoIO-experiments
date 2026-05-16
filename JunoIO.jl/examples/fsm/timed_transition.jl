using JunoIO

mutable struct TimedTransitionProgram <: JunoIO.AbstractJunoProgram end

function JunoIO.on_start(::TimedTransitionProgram, juno::JunoIO.JunoFacade)
    JunoIO.set_mode!(juno, :prelaunch)
end

function JunoIO.mode_dispatch(::TimedTransitionProgram, ::Val{:prelaunch}, juno::JunoIO.JunoFacade)
    if JunoIO.mode_just_entered(juno)
        println("[fsm] entered prelaunch")
        JunoIO.display!(juno, "Entered prelaunch"; duration=2.0)
    end
    juno.control.throttle = 0.0
    if JunoIO.wait_seconds_done(juno, 3.0)
        println("[fsm] transition: prelaunch -> ascent")
        JunoIO.display!(juno, "Transition: prelaunch -> ascent"; duration=2.0)
        JunoIO.set_mode!(juno, :ascent)
    end
end

function JunoIO.mode_dispatch(::TimedTransitionProgram, ::Val{:ascent}, juno::JunoIO.JunoFacade)
    if JunoIO.mode_just_entered(juno)
        println("[fsm] entered ascent")
        JunoIO.display!(juno, "Entered ascent"; duration=2.0)
    end
    juno.control.throttle = 0.0
end
