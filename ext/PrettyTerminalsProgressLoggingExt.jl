module PrettyTerminalsProgressLoggingExt

using PrettyTerminals
using ProgressLogging

"""
    _parse_progress(args...; kwargs...) -> Union{Nothing, NamedTuple}

Interpret the arguments of `Logging.handle_message` as a progress record of
**ProgressLogging.jl**. Return `nothing` if they are not one; otherwise return a named
tuple with the fields `id`, `parent_id` (`nothing` at the top level), `fraction` (`nothing`
if unknown), `name`, and `done`.
"""
function _parse_progress(args...; kwargs...)
    progress = ProgressLogging.asprogress(args...; kwargs...)
    isnothing(progress) && return nothing

    is_root = progress.parentid == ProgressLogging.ROOTID

    return (;
        id        = progress.id,
        parent_id = is_root ? nothing : progress.parentid,
        fraction  = progress.fraction,
        name      = progress.name,
        done      = progress.done,
    )
end

function __init__()
    # Tell the logger of PrettyTerminals how to recognize progress records.
    PrettyTerminals._PROGRESS_PARSER[] = _parse_progress
    return nothing
end

end # module PrettyTerminalsProgressLoggingExt
