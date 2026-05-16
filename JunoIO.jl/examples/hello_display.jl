using JunoIO

mutable struct HelloDisplayProgram <: JunoIO.AbstractJunoProgram end

function JunoIO.on_start(::HelloDisplayProgram, juno::JunoIO.JunoFacade)
    JunoIO.display!(juno, "Hello from JunoIO"; duration=5.0)
end

function JunoIO.loop(::HelloDisplayProgram, juno::JunoIO.JunoFacade)
    JunoIO.display!(juno, "Hello from JunoIO"; duration=5.0)
end

JunoIO.run!(HelloDisplayProgram())
