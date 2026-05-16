using JunoIO

mutable struct TimedConditionalTransitionProgram <: JunoIO.AbstractJunoProgram
    altitude_threshold::Float64
    counter::Int
end

TimedConditionalTransitionProgram() = TimedConditionalTransitionProgram(30.0, 0)

function JunoIO.on_start(p::TimedConditionalTransitionProgram, juno::JunoIO.JunoFacade)
    p.altitude_threshold = 30.0
    p.counter = 0
    JunoIO.set_mode!(juno, :prelaunch)
end

function JunoIO.mode_dispatch(::TimedConditionalTransitionProgram, ::Val{:prelaunch}, juno::JunoIO.JunoFacade)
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

function JunoIO.mode_dispatch(p::TimedConditionalTransitionProgram, ::Val{:ascent}, juno::JunoIO.JunoFacade)
    if JunoIO.mode_just_entered(juno)
        p.counter = 0
        println("[fsm] entered ascent")
        JunoIO.display!(juno, "Entered ascent"; duration=2.0)
    end
    p.counter += 1
    juno.control.throttle = 1.0
    if p.counter % 20 == 0
        println("[fsm] ascent ticks=", p.counter, " altitude_agl=", round(juno.state.altitude_agl; digits=2))
    end
    threshold = p.altitude_threshold
    if JunoIO.wait_until_done(juno, state -> state.altitude_agl > threshold)
        println("[fsm] transition: ascent -> done")
        JunoIO.display!(juno, "Transition: ascent -> done"; duration=2.0)
        JunoIO.set_mode!(juno, :done)
    end
end

function JunoIO.mode_dispatch(::TimedConditionalTransitionProgram, ::Val{:done}, juno::JunoIO.JunoFacade)
    if JunoIO.mode_just_entered(juno)
        println("[fsm] entered done")
        JunoIO.display!(juno, "Entered done"; duration=2.0)
    end
    juno.control.throttle = 0.0
end
