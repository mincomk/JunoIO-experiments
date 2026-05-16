using JunoIO

mutable struct ConditionalWaitProgram <: JunoIO.AbstractJunoProgram end

function JunoIO.script(::ConditionalWaitProgram, juno::JunoIO.JunoFacade)
    juno.control.throttle = 1.0
    JunoIO.wait_until(juno, state -> state.altitude_asl >= 1000.0)
    juno.control.throttle = 0.0
    JunoIO.display!(juno, "Altitude threshold reached"; duration=2.0)
end
