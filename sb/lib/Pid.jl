mutable struct Pid
    Kp::Float64
    Ki::Float64
    Kd::Float64

    integral::Float64
    prev_error::Float64
    prev_time::Union{Float64,Nothing}

    function Pid(Kp::Float64, Ki::Float64, Kd::Float64)
        new(Kp, Ki, Kd, 0.0, 0.0, nothing)
    end
end

function update!(pid::Pid, error::Float64, current_time::Float64)
    if isnothing(pid.prev_time)
        pid.prev_time = current_time
        return 0.0
    end

    dt = current_time - pid.prev_time
    pid.prev_time = current_time

    pid.integral += error * dt
    derivative = (error - pid.prev_error) / dt

    output = pid.Kp * error + pid.Ki * pid.integral + pid.Kd * derivative
    pid.prev_error = error

    return output
end

function update!(pid::Pid, measurement::Float64, setpoint::Float64, current_time::Float64)
    error = setpoint - measurement
    return update!(pid, error, current_time)
end

function reset!(pid::Pid)
    pid.integral = 0.0
    pid.prev_error = 0.0
    pid.prev_time = nothing
end
