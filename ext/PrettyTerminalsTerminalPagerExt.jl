module PrettyTerminalsTerminalPagerExt

using PrettyTerminals
using TerminalPager

# Program of the process that shows the content of a pane. It waits until the file has
# content and opens the pager. When the pager quits, the file is shown again if the file
# that marks new content exists. Otherwise, the user quitted the pager; hence, the process
# ends, which closes the pane.
const _PROGRAM = """
    using TerminalPager

    while true
        while filesize(ARGS[1]) == 0
            sleep(0.1)
        end

        try
            TerminalPager.pager(read(ARGS[1], String))
        catch
            sleep(1)
        end

        isfile(ARGS[2]) || exit()
        rm(ARGS[2]; force = true)
    end
    """

function __init__()
    PrettyTerminals._PANE_PAGER[] = _pager_command
    return nothing
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _pager_command(path::String) -> Cmd

Return the command that shows the file `path` with **TerminalPager.jl** in another process
of Julia, which has the load path and the depots of the current one so that it finds the
same packages. The process ends when the user quits the pager.
"""
function _pager_command(path::String)
    julia     = joinpath(Sys.BINDIR, Base.julia_exename())
    load_path = join(Base.load_path(), ':')
    depots    = join(DEPOT_PATH, ':')

    environment = `env JULIA_LOAD_PATH=$load_path JULIA_DEPOT_PATH=$depots`

    reload = path * PrettyTerminals._PANE_RELOAD

    options = `--startup-file=no --history-file=no`

    return `$environment $julia $options -e $_PROGRAM $path $reload`
end

end # module PrettyTerminalsTerminalPagerExt
