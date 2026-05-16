module JunoIO

using Sockets
using JSON3
using Base: @kwdef

const VERSION = v"0.1.0"

include("errors.jl")
include("snapshot.jl")
include("telemetry.jl")
include("control.jl")
include("views.jl")
include("facade.jl")
include("transport.jl")
include("program.jl")
include("runtime.jl")
include("cli.jl")

export AbstractJunoProgram, JunoFacade, JunoRuntime
export JunoRpcError, JunoCraftAmbiguityError
export Snapshot, StateView, ControlState
export CraftView, BodyView, PartView
export run!, main
export on_start, loop, on_event, on_message, script, mode_dispatch
export set_mode!, mode_just_entered, mode_elapsed_time
export wait_seconds, wait_until, next_tick, wait_seconds_done, wait_until_done
export display!, flight_log!, activate_stage!
export set_time_warp!, set_heading_lock!, lock_heading_vector!
export set_attitude_target!, set_activation_group!, target_burn_node!
export set_pid_gains_pitch!, set_pid_gains_roll!
export broadcast!, broadcast_to_craft!, broadcast_to_nearby!
export list_crafts, list_craft_ids, list_craft_names
export get_craft, get_craft_name, get_crafts_by_name, get_craft_by_name
export set_tracked_crafts!
export list_bodies, get_body
export list_parts, get_part
export world_to_lat_lon_agl, world_to_lat_lon_asl, world_to_position
export world_terrain_height, world_cast_ray
export poll_events!, poll_messages!

end # module JunoIO
