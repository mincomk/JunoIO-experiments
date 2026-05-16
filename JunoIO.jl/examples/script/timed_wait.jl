using JunoIO

mutable struct TimedWaitProgram <: JunoIO.AbstractJunoProgram end

function JunoIO.script(::TimedWaitProgram, juno::JunoIO.JunoFacade)
    JunoIO.display!(juno, "Starting timed script"; duration=1.0)
    JunoIO.wait_seconds(juno, 3.0)
    juno.control.throttle = 0.5
    JunoIO.display!(juno, "Throttle set after 3 seconds"; duration=2.0)
end
