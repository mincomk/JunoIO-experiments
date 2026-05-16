abstract type AbstractJunoProgram end

on_start(::AbstractJunoProgram, ::JunoFacade) = nothing
on_event(::AbstractJunoProgram, ::JunoFacade, ::AbstractEventView) = nothing
on_message(::AbstractJunoProgram, ::JunoFacade, ::MessageReceivedEventView) = nothing

function mode_dispatch(p::AbstractJunoProgram, ::Val{M}, ::JunoFacade) where {M}
    throw(ErrorException(
        "Active mode :$M has no handler. Define JunoIO.mode_dispatch(p::$(typeof(p)), ::Val{:$M}, juno).",
    ))
end

script(::AbstractJunoProgram, ::JunoFacade) = nothing

_has_user_script(p::AbstractJunoProgram, juno::JunoFacade)::Bool =
    which(script, (typeof(p), JunoFacade)) !== which(script, (AbstractJunoProgram, JunoFacade))

mutable struct WaitForSeconds
    seconds::Float64
    start_time::Union{Float64,Nothing}
    start_seq::Union{Int,Nothing}
end

WaitForSeconds(seconds::Real) = WaitForSeconds(max(0.0, Float64(seconds)), nothing, nothing)

function _is_ready(w::WaitForSeconds, juno::JunoFacade)::Bool
    current_time = Float64(juno.state.time)
    current_seq = Int(juno.state.seq)
    if w.start_time === nothing
        w.start_time = current_time
        w.start_seq = current_seq
        return false
    end
    if w.seconds == 0.0
        return w.start_seq !== nothing && current_seq > w.start_seq
    end
    return current_time - w.start_time >= w.seconds
end

struct WaitUntilCond
    condition::Any
end

function _evaluate_condition(cond, juno::JunoFacade)::Bool
    state = juno.state
    if applicable(cond, state)
        return Bool(cond(state))
    elseif applicable(cond)
        return Bool(cond())
    end
    return Bool(cond(state))
end

_is_ready(w::WaitUntilCond, juno::JunoFacade)::Bool = _evaluate_condition(w.condition, juno)

function wait_seconds(juno::JunoFacade, seconds::Real)
    setfield!(juno, :script_waiter, WaitForSeconds(seconds))
    wait(getfield(juno, :script_resume))
    return nothing
end

next_tick(juno::JunoFacade) = wait_seconds(juno, 0.0)

function wait_until(juno::JunoFacade, condition)
    applicable(condition) || applicable(condition, juno.state) ||
        throw(ArgumentError("wait_until(juno, condition) requires a callable."))
    setfield!(juno, :script_waiter, WaitUntilCond(condition))
    wait(getfield(juno, :script_resume))
    return nothing
end

function set_mode!(juno::JunoFacade, name)
    setfield!(juno, :mode, Symbol(name))
    setfield!(
        juno,
        :mode_entry_time,
        getfield(juno, :connected) ? Float64(juno.state.time) : nothing,
    )
    setfield!(juno, :mode_just_entered, true)
    return nothing
end

mode_just_entered(juno::JunoFacade)::Bool = getfield(juno, :mode_just_entered)

function mode_elapsed_time(juno::JunoFacade)::Float64
    t = getfield(juno, :mode_entry_time)
    t === nothing && return 0.0
    return max(0.0, Float64(juno.state.time) - t)
end

wait_seconds_done(juno::JunoFacade, seconds::Real)::Bool =
    mode_elapsed_time(juno) >= max(0.0, Float64(seconds))

wait_until_done(juno::JunoFacade, condition)::Bool = _evaluate_condition(condition, juno)

function _dispatch_mode!(p::AbstractJunoProgram, juno::JunoFacade)
    m = getfield(juno, :mode)
    m === nothing && throw(ErrorException(
        "No active mode is set. Call set_mode!(juno, :name) in on_start before dispatching.",
    ))
    if getfield(juno, :mode_entry_time) === nothing
        setfield!(juno, :mode_entry_time, Float64(juno.state.time))
    end
    just_entered = getfield(juno, :mode_just_entered)
    try
        mode_dispatch(p, Val(m), juno)
    finally
        if just_entered && getfield(juno, :mode_just_entered) && getfield(juno, :mode) !== nothing
            setfield!(juno, :mode_just_entered, false)
        end
    end
    return nothing
end

function _ensure_script_task!(p::AbstractJunoProgram, juno::JunoFacade)
    if getfield(juno, :script_completed) || getfield(juno, :script_started)
        return nothing
    end
    _has_user_script(p, juno) || return nothing
    setfield!(juno, :script_started, true)
    task = @async begin
        try
            script(p, juno)
        catch e
            if !(e isa InterruptException)
                @error "Script task failed" exception=(e, catch_backtrace())
            end
        finally
            setfield!(juno, :script_completed, true)
            setfield!(juno, :script_waiter, nothing)
            try
                notify(getfield(juno, :script_resume))
            catch
            end
        end
    end
    setfield!(juno, :script_task, task)
    yield()
    return nothing
end

function _step_script!(p::AbstractJunoProgram, juno::JunoFacade)
    _ensure_script_task!(p, juno)
    getfield(juno, :script_started) || return nothing
    getfield(juno, :script_completed) && return nothing

    while true
        waiter = getfield(juno, :script_waiter)
        waiter === nothing && return nothing
        _is_ready(waiter, juno) || return nothing
        setfield!(juno, :script_waiter, nothing)
        notify(getfield(juno, :script_resume))
        yield()
        getfield(juno, :script_completed) && return nothing
    end
end

function loop(p::AbstractJunoProgram, juno::JunoFacade)
    if getfield(juno, :mode) !== nothing
        _dispatch_mode!(p, juno)
        return nothing
    end
    if _has_user_script(p, juno) || getfield(juno, :script_started)
        _step_script!(p, juno)
        return nothing
    end
    return nothing
end
