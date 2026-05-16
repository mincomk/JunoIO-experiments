struct JunoRpcError <: Exception
    msg::String
end

struct JunoCraftAmbiguityError <: Exception
    msg::String
end

Base.showerror(io::IO, e::JunoRpcError) = print(io, "JunoRpcError: ", e.msg)
Base.showerror(io::IO, e::JunoCraftAmbiguityError) = print(io, "JunoCraftAmbiguityError: ", e.msg)
