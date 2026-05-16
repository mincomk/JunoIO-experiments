using InteractiveUtils: subtypes

const _HELP_TEXT = """
Usage: julia --project=JunoIO.jl -e 'using JunoIO; JunoIO.main(ARGS)' -- <command> [options]

Commands:
  run <script.jl>            Run a Julia flight-computer script.
  listen [--host H] [--port P] [--count N]
                             Listen for raw telemetry packets.
"""

function _all_program_subtypes()::Vector{DataType}
    out = DataType[]
    stack = DataType[AbstractJunoProgram]
    while !isempty(stack)
        t = pop!(stack)
        for s in subtypes(t)
            s in out && continue
            push!(out, s)
            push!(stack, s)
        end
    end
    return out
end

function _instantiate_program(t::Type)::AbstractJunoProgram
    if applicable(t)
        return t()
    end
    throw(ErrorException(
        "User script's $(t) must be constructible with no arguments to use `JunoIO.main run`.",
    ))
end

function _run_subcommand(script_path::AbstractString)
    abspath_path = abspath(String(script_path))
    isfile(abspath_path) || throw(ErrorException("Script not found: $abspath_path"))
    before = Set(_all_program_subtypes())
    Base.include(Main, abspath_path)
    after = _all_program_subtypes()
    new_types = [t for t in after if !(t in before)]
    if isempty(new_types)
        throw(ErrorException(
            "User script must define at least one subtype of JunoIO.AbstractJunoProgram: $abspath_path",
        ))
    end
    if length(new_types) > 1
        names = join(string.(new_types), ", ")
        throw(ErrorException(
            "User script must define exactly one AbstractJunoProgram subtype, found: $names",
        ))
    end
    program = _instantiate_program(new_types[1])
    run!(program)
    return 0
end

function _listen_subcommand(host::AbstractString, port::Integer, count::Integer)
    limit = max(0, Int(count))
    printed = 0
    sock = UDPSocket()
    bind(sock, IPv4(String(host)), Int(port))
    println("Listening on $host:$port")
    try
        while limit == 0 || printed < limit
            bytes = recv(sock)
            println(String(copy(bytes)))
            printed += 1
        end
    finally
        close(sock)
    end
    return 0
end

function main(args::Vector{<:AbstractString}=String[])
    if isempty(args)
        print(_HELP_TEXT)
        return 1
    end
    cmd = String(args[1])
    rest = String.(args[2:end])

    if cmd == "run"
        isempty(rest) && (println(stderr, "run requires a script path"); return 2)
        return _run_subcommand(rest[1])
    elseif cmd == "listen"
        host = DEFAULT_HOST
        port = DEFAULT_TELEMETRY_PORT
        count = 0
        i = 1
        while i <= length(rest)
            arg = rest[i]
            if arg == "--host" && i < length(rest)
                host = rest[i+1]; i += 2
            elseif arg == "--port" && i < length(rest)
                port = parse(Int, rest[i+1]); i += 2
            elseif arg == "--count" && i < length(rest)
                count = parse(Int, rest[i+1]); i += 2
            else
                println(stderr, "Unknown argument: $arg")
                return 2
            end
        end
        return _listen_subcommand(host, port, count)
    elseif cmd == "--help" || cmd == "-h" || cmd == "help"
        print(_HELP_TEXT)
        return 0
    end
    println(stderr, "Unsupported command: $cmd")
    print(stderr, _HELP_TEXT)
    return 2
end
