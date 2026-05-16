module SB

using JunoIO

include("lib/Pid.jl")
include("lib/plot.jl")

mutable struct SuicideBurnProgram <: JunoIO.AbstractJunoProgram
    vspeed_pid::Pid
end

include("modes/idle.jl")
include("modes/falling.jl")
include("modes/landing.jl")

JunoIO.on_start(::SuicideBurnProgram, juno::JunoIO.JunoFacade) = JunoIO.set_mode!(juno, :idle)
JunoIO.run!(SuicideBurnProgram(Pid(0.5, 0.01, 0.1)))

end
