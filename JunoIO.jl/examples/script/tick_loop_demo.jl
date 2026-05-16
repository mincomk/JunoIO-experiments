using JunoIO

mutable struct TickLoopDemoProgram <: JunoIO.AbstractJunoProgram end

function JunoIO.script(::TickLoopDemoProgram, juno::JunoIO.JunoFacade)
    same_tick_values = Int[]
    for index in 0:2
        push!(same_tick_values, index)
    end
    println("same tick: ", same_tick_values)

    for index in 0:2
        println("cross tick: ", index, " time: ", juno.state.time)
        JunoIO.next_tick(juno)
    end

    counter = 0
    while counter < 3
        println("while tick: ", counter, " time: ", juno.state.time)
        counter += 1
        JunoIO.next_tick(juno)
    end
end
