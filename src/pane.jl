## Description #############################################################################
#
# Panes: separate regions of a terminal multiplexer, such as the blocks of rex, in which the
# output of the package can be shown while the work continues in the current terminal.
#
############################################################################################

public Pane

# Valid blocks beside which a pane is opened, besides the labels: the current terminal, or
# what is at a position relative to it.
const _PANE_ANCHORS = (:current, :right, :left, :above, :below)

# Valid sides of the anchor in which a pane is opened, besides a new tab.
const _PANE_SIDES = (:auto, :right, :left, :above, :below, :tab)

# Anchor of a pane, which is a position or a label, and the side of it.
const _PaneAnchor = Pair{Union{Symbol, String}, Symbol}

# Valid ways of updating a pane that already has content.
const _PANE_UPDATES = (:replace, :append)

# Sequences written before the content of a pane that is replaced: hide the cursor, delete
# the images of the kitty protocol, and clear the screen and the scrollback.
const _PANE_CLEAR = "\e[?25l\e_Ga=d,d=A,q=2\e\\\e[H\e[2J\e[3J"

"""
    abstract type _PaneBackend

Terminal multiplexer that can open panes. A backend implements [`_pane_open`](@ref),
[`_pane_find`](@ref), [`_pane_size`](@ref), [`_pane_refresh`](@ref),
[`_pane_close`](@ref), and [`_pane_key`](@ref).
"""
abstract type _PaneBackend end

"""
    struct _RexBackend <: _PaneBackend

Backend for the multiplexer rex, in which the panes are blocks.

# Fields

- `session::String`: Identifier of the session of rex.
- `anchor::String`: Identifier of the block of the current terminal, beside which the
    panes are opened by default. If it is empty, the focused block is used.
"""
struct _RexBackend <: _PaneBackend
    session::String
    anchor::String
end

# Backend of the panes: `:detect` to detect it from the environment, `nothing` for none, or
# a backend. A backend that is detected is stored here.
const _PANE_BACKEND = Ref{Any}(:detect)

# Directory with the files through which the content is sent to the panes. If it is
# `nothing`, a directory in the temporary directory of the system is used.
const _PANE_DIRECTORY = Ref{Union{Nothing, String}}(nothing)

"""
    mutable struct Pane

Region of a terminal multiplexer, separate from the current terminal, in which output is
shown. Hence, the output stays visible while the work continues in the current terminal:
a figure, the documentation of a function, or the state of a computation.

    Pane(name::AbstractString; kwargs...) -> Pane

Return the pane with the `name`. A pane is unique by its name: the first call creates it,
and every other call with the same name returns the same pane, which is how a pane that is
already open is reused. The keywords that are passed replace the options of an existing
pane.

The pane is opened in the multiplexer when something is first shown in it with
[`pretty_terminal`](@ref), and it is opened again if it was closed. A pane that was left
open by a previous session of Julia is reused. Pressing `q` in the pane, after focusing it,
closes it.

The focus stays in the current terminal, unless the pane is opened in a new tab, which is
then shown.

The supported multiplexer is **rex**. Anywhere else, what is sent to a pane is printed in
the current terminal instead.

!!! note

    The `name` can have only letters, digits, spaces, and the characters `_`, `-`, and
    `.`. It is the label of the pane in the multiplexer.

!!! note

    The application of rex shows a new tab only if **Remote Control** is turned on in its
    settings, under **General**. Otherwise, the tab is opened in the background and must be
    selected by hand.

# Keywords

- `anchor::Union{Pair, AbstractVector}`: Where the pane is opened: a pair `anchor => side`,
    or a vector of pairs in order of preference. The first one whose anchor exists when the
    pane is opened is used.
    (**Default**: `:current => :auto`)
    - The anchor is what is divided to open the pane: `:current` for the current terminal;
        `:right`, `:left`, `:above`, or `:below` for what is at that position of the current
        terminal; or a string for the block of the multiplexer with that label, which can be
        the name of another pane. If no anchor exists, `:current => :auto` is used.
    - The side is that of the anchor in which the pane is opened: `:right`, `:left`,
        `:above`, `:below`, or `:auto`, which selects the best fit: to the right if the
        anchor is wider than it is tall, in pixels, and above otherwise. With `:tab`, the
        anchor is not divided: the pane takes a new tab.
- `ratio::Integer`: Percentage of the anchor that the pane takes, from 1 to 99. It has no
    effect in a new tab. It is used when the pane is opened.
    (**Default**: `40`)
- `update::Symbol`: What happens to the content of the pane when something else is shown:
    `:replace` clears the pane first, and `:append` keeps the content, as in a terminal.
    (**Default**: `:replace`)
- `pager::Bool`: If `true`, the content is shown by a pager: it starts at the top, and it
    is scrolled with the keys of the pager after focusing the pane. The pager is
    **TerminalPager.jl** if that package is loaded when the pane is opened, running in
    another process of Julia, and `less` otherwise. A pane with a pager draws the images
    with half blocks. It is used when the pane is opened.
    (**Default**: `false`)

# Extended help

## Throws

- `ArgumentError`: If the `name`, the `anchor`, the `ratio`, or the `update` is not valid.

## Examples

```julia
using PrettyTerminals
import PrettyTerminals as PT

pane = PT.Pane("status"; anchor = :current => :below, ratio = 30)

pretty_terminal(pane, PT.Panel("Running"))
pretty_terminal(pane, PT.Panel("Done"))      # Replaces the content.

isopen(pane)
close(pane)

# To the right of the editor that is above the current terminal.
PT.Pane("figures"; anchor = :above => :right)

# Below the pane of the documentation if it is open, and beside the editor otherwise.
PT.Pane("figures"; anchor = ["docs" => :below, :above => :right])

# In a new tab.
PT.Pane("figures"; anchor = :current => :tab)
```
"""
mutable struct Pane
    const name::String

    # Where the pane is opened, in order of preference.
    anchor::Vector{_PaneAnchor}

    ratio::Int
    update::Symbol
    pager::Bool

    # Identifier of the pane in the multiplexer, or `nothing` if it was not opened.
    _id::Union{Nothing, String}

    # Whether the open pane has a pager.
    _paged::Bool

    # Whether the last line written to the pane was left without its line break.
    _unfinished::Bool
end

# Function that returns the command of the pager of a pane from the path of the file with
# its content. It is set by the extension of TerminalPager.jl; `nothing` selects `less`.
const _PANE_PAGER = Ref{Any}(nothing)

# Suffix of the file that marks that the pager of a pane quits to load new content. If the
# pager quits without this file, the user quitted it, and the pane is closed.
const _PANE_RELOAD = ".reload"

# Panes by name, and the lock that protects them and what is written to them.
const _PANES      = Dict{String, Pane}()
const _PANES_LOCK = ReentrantLock()

function Pane(
    name::AbstractString;
    anchor::Any = nothing,
    ratio::Union{Nothing, Integer} = nothing,
    update::Union{Nothing, Symbol} = nothing,
    pager::Union{Nothing, Bool} = nothing,
)
    if isnothing(match(r"^[A-Za-z0-9_.\- ]+$", name))
        throw(
            ArgumentError(
                "the name of a pane can have only letters, digits, spaces, `_`, `-`, " *
                "and `.`, got $(repr(name)).",
            ),
        )
    end

    _check_symbol(:update, update, _PANE_UPDATES)

    anchors = isnothing(anchor) ? nothing : _pane__anchors(anchor)

    if !isnothing(ratio) && !(1 <= ratio <= 99)
        throw(ArgumentError("`ratio` must be between 1 and 99, got $ratio."))
    end

    return @lock _PANES_LOCK begin
        pane = get!(_PANES, String(name)) do
            Pane(
                String(name),
                [:current => :auto],
                40,
                :replace,
                false,
                nothing,
                false,
                false,
            )
        end

        isnothing(anchors) || (pane.anchor = anchors)
        isnothing(ratio) || (pane.ratio = Int(ratio))
        isnothing(update) || (pane.update = update)
        isnothing(pager) || (pane.pager = pager)

        pane
    end
end

function Base.show(io::IO, pane::Pane)
    anchors = join(("$(repr(x.first)) => $(repr(x.second))" for x in pane.anchor), ", ")

    length(pane.anchor) == 1 || (anchors = "[$anchors]")

    print(io, "Pane(", repr(pane.name), ", ", anchors, ", ", pane.ratio, "%")
    pane.update === :append && print(io, ", append")
    pane.pager && print(io, ", pager")
    print(io, ")")

    return nothing
end

"""
    isopen(pane::Pane) -> Bool

Return whether the `pane` is open in the multiplexer.
"""
function Base.isopen(pane::Pane)
    return @lock _PANES_LOCK begin
        backend = _pane__backend()

        !isnothing(backend) &&
            !isnothing(pane._id) &&
            !isnothing(_pane_size(backend, pane._id))
    end
end

"""
    close(pane::Pane) -> Nothing

Close the `pane` in the multiplexer. It is opened again if something is shown in it.
"""
function Base.close(pane::Pane)
    @lock _PANES_LOCK begin
        backend = _pane__backend()

        if !isnothing(backend) && !isnothing(pane._id)
            _pane_close(backend, pane._id)
            path = _pane__path(backend, pane.name, pane._paged)

            rm(path; force = true)
            rm(path * _PANE_RELOAD; force = true)
        end

        pane._id = nothing
    end

    return nothing
end

"""
    displaysize(pane::Pane) -> Tuple{Int, Int}

Return the number of lines and columns of the `pane`, which is opened if necessary. If
there is no multiplexer, the size of `stdout` is returned.
"""
function Base.displaysize(pane::Pane)
    return @lock _PANES_LOCK begin
        target = _pane__open!(pane)
        isnothing(target) ? displaysize(stdout) : last(target)
    end
end

"""
    pretty_terminal(pane::Pane, el; kwargs...) -> Nothing

Show `el` in the `pane`, see [`Pane`](@ref), which is opened if necessary. The size is that
of the pane, and the images are drawn with the graphics of the multiplexer. The keywords
are those of the other methods and replace these values.

If there is no multiplexer, `el` is shown in `stdout`.
"""
function pretty_terminal(
    pane::Pane,
    @nospecialize(el);
    display_size::Union{Nothing, Tuple{Integer, Integer}} = nothing,
    color::Union{Nothing, Bool} = nothing,
    graphics::Union{Nothing, Symbol} = nothing,
    kwargs...,
)
    @lock _PANES_LOCK begin
        target = _pane__open!(pane)

        if isnothing(target)
            pretty_terminal(stdout, el; display_size, color, graphics, kwargs...)
            return nothing
        end

        backend, size = target

        # A pager does not pass the sequences of the graphics of the terminal.
        buf = IOBuffer()

        pretty_terminal(
            buf,
            el;
            display_size = something(display_size, Some(size)),
            color        = something(color, Some(_pane__color())),
            graphics     = something(graphics, Some(pane._paged ? :blocks : :kitty)),
            kwargs...,
        )

        _pane__write(backend, pane, take!(buf))
    end

    return nothing
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _pane__anchors(anchor) -> Vector{_PaneAnchor}

Return where a pane is opened, in order of preference, from the keyword `anchor`: a pair
with the anchor and its side, or a vector of pairs. An `ArgumentError` is thrown if there is
none or if one of them is not valid.
"""
function _pane__anchors(@nospecialize(anchor))
    anchors = _PaneAnchor[]

    for value in (anchor isa AbstractVector ? anchor : (anchor,))
        if !(value isa Pair)
            throw(
                ArgumentError(
                    "`anchor` must be a pair `anchor => side`, such as `:above => :right`" *
                    ", or a vector of them, got $(repr(value)).",
                ),
            )
        end

        block, side = value

        if block isa Symbol
            _check_symbol(:anchor, block, _PANE_ANCHORS)
        elseif !(block isa AbstractString) || isempty(block)
            throw(
                ArgumentError(
                    "the anchor of a pane must be a symbol or a label that is not empty, " *
                    "got $(repr(block)).",
                ),
            )
        end

        if !(side isa Symbol)
            throw(ArgumentError("the side of a pane must be a symbol, got $(repr(side))."))
        end

        _check_symbol(:side, side, _PANE_SIDES)

        push!(anchors, (block isa Symbol ? block : String(block)) => side)
    end

    isempty(anchors) && throw(ArgumentError("`anchor` must not be an empty vector."))

    return anchors
end

"""
    _pane__backend() -> Union{Nothing, _PaneBackend}

Return the multiplexer in which the current process runs, or `nothing` if there is none.
"""
function _pane__backend()
    backend = _PANE_BACKEND[]

    backend === :detect || return backend

    # The content is sent through named pipes; hence, Windows is not supported.
    (Sys.iswindows() || isnothing(Sys.which("rex"))) && return nothing

    # rex sets the block of each terminal in the environment. Only its older versions also
    # set the session.
    block   = get(ENV, "REX_BLOCK", "")
    session = get(ENV, "REX_SESSION", "")

    if isempty(session) && !isempty(block)
        output  = _rex__run(`rex block inspect $block --json`)
        session = isnothing(output) ? "" : something(_rex__session(output), "")
    end

    isempty(session) && return nothing

    return _PANE_BACKEND[] = _RexBackend(session, block)
end

"""
    _pane__color() -> Bool

Return whether colors are used in the panes, which is detected from the environment as for
a terminal.
"""
_pane__color() = _context__color(IOContext(devnull, :color => true), nothing)

"""
    _pane__path(backend::_PaneBackend, name::String, paged::Bool) -> String

Return the path of the file through which the content is sent to the pane with the `name`
in the `backend`: a named pipe, or a regular file if the pane is `paged`.
"""
function _pane__path(backend::_PaneBackend, name::String, paged::Bool)
    root = something(
        _PANE_DIRECTORY[], joinpath(tempdir(), "prettyterminals-panes-$(Libc.getuid())")
    )

    file = replace(name, ' ' => '+') * (paged ? ".txt" : ".fifo")

    return joinpath(root, _pane_key(backend), file)
end

"""
    _pane__quote(path::String) -> String

Return the `path` quoted for the shell.
"""
_pane__quote(path::String) = "'" * replace(path, "'" => "'\\''") * "'"

"""
    _pane__pager_command(path::String) -> Cmd

Return the command that shows the file `path` in a pager. The pager is that of the
extension of TerminalPager.jl, if it is loaded, and `less` otherwise.

The command waits until the file has content and opens the pager. When the pager quits,
the file is shown again if the file `path * _PANE_RELOAD` exists, which is how new content
is loaded, and that file is removed. Otherwise, the user quitted the pager; hence, the
command ends, which closes the pane.
"""
function _pane__pager_command(path::String)
    pager = _PANE_PAGER[]

    isnothing(pager) || return pager(path)::Cmd

    quoted = _pane__quote(path)

    reload = _pane__quote(path * _PANE_RELOAD)

    script =
        "while :; do while [ ! -s $quoted ]; do sleep 0.1; done; clear; " *
        "LESS= less -R -c $quoted || sleep 1; [ -e $reload ] || exit 0; " *
        "rm -f $reload; done"

    return `sh -c $script`
end

"""
    _pane__viewer_command(path::String) -> Cmd

Return the command that shows what is written to the named pipe `path` in a pane without a
pager. The command ends, which closes the pane, when the user presses `q` or `Ctrl+C`. The
other keys are ignored and are not shown over the content.
"""
function _pane__viewer_command(path::String)
    # The pipe is opened for reading and writing; hence, it never reaches its end. It is
    # read in the background while the shell waits for the keys, one at a time. The dot
    # keeps the line break of the key Enter, which the shell would remove, and is alone only
    # if the terminal was closed.
    script =
        "stty -icanon -echo min 1 time 0; " *
        "trap 'kill \$! 2>/dev/null' EXIT; trap 'exit 0' INT TERM HUP; " *
        "cat <> $(_pane__quote(path)) & " *
        "while key=\$(dd bs=1 count=1 2>/dev/null; echo .); do " *
        "case \$key in q.|.) exit 0;; esac; done"

    return `sh -c $script`
end

"""
    _pane__open!(pane::Pane) -> Union{Nothing, Tuple{_PaneBackend, Tuple{Int, Int}}}

Make sure that the `pane` is open, and return the multiplexer with the number of lines and
columns of the pane. Return `nothing` if there is no multiplexer or if the pane cannot be
opened; in the second case, a warning is shown.
"""
function _pane__open!(pane::Pane)
    backend = _pane__backend()

    isnothing(backend) && return nothing

    # The pane is opened again if its kind changed.
    if !isnothing(pane._id) && pane._paged != pane.pager
        _pane_close(backend, pane._id)
        pane._id = nothing
    end

    if !isnothing(pane._id)
        size = _pane_size(backend, pane._id)

        isnothing(size) || return backend, size
    end

    path = _pane__path(backend, pane.name, pane.pager)

    # A pane left open by another session of Julia has its file and its label.
    id = ispath(path) ? _pane_find(backend, pane.name) : nothing

    if isnothing(id)
        mkpath(dirname(path); mode = 0o700)
        rm(path; force = true)
        rm(path * _PANE_RELOAD; force = true)

        if pane.pager
            touch(path)
        elseif ccall(:mkfifo, Cint, (Cstring, Cuint), path, 0o600) != 0
            @warn "The pane $(repr(pane.name)) could not be opened: no named pipe."
            return nothing
        end

        id = _pane_open(backend, pane, path)
    end

    size = isnothing(id) ? nothing : _pane_size(backend, id)

    if isnothing(size)
        @warn "The pane $(repr(pane.name)) could not be opened." maxlog = 1
        pane._id = nothing
        return nothing
    end

    pane._unfinished = pane._unfinished && pane._id == id

    pane._id    = id
    pane._paged = pane.pager

    return backend, size
end

"""
    _pane__write(backend::_PaneBackend, pane::Pane, bytes::Vector{UInt8}) -> Nothing

Send the `bytes` of rendered output to the `pane`, which must be open in the `backend`,
according to how the pane is updated.
"""
function _pane__write(backend::_PaneBackend, pane::Pane, bytes::Vector{UInt8})
    path = _pane__path(backend, pane.name, pane._paged)
    clear = pane.update === :replace

    if pane._paged
        open(io -> write(io, bytes), path, clear ? "w" : "a")

        # The pager quits only once for each time that it is started; hence, nothing is
        # sent if it has not loaded the previous content yet. Otherwise, the second quit
        # would close the pane.
        reload  = path * _PANE_RELOAD
        pending = isfile(reload)

        touch(reload)
        pending || _pane_refresh(backend, pane._id::String)

        return nothing
    end

    # Without the last line break, content with the height of the pane does not scroll.
    # That line is finished if something is appended afterward.
    unfinished = clear && !isempty(bytes) && last(bytes) == UInt8('\n')

    unfinished && pop!(bytes)

    open(path, "w") do io
        if clear
            write(io, _PANE_CLEAR)
        elseif pane._unfinished
            write(io, "\n")
        end

        return write(io, bytes)
    end

    pane._unfinished = unfinished

    return nothing
end

"""
    _pane_key(backend::_PaneBackend) -> String

Return a name, valid as the name of a directory, for the session of the `backend`.
"""
_pane_key(backend::_RexBackend) = replace(backend.session, r"[^A-Za-z0-9_.-]" => "_")

"""
    _pane_open(backend::_PaneBackend, pane::Pane, path::String) -> Union{Nothing, String}

Open the `pane` in the `backend`, showing what is written to the file `path`, and return
its identifier, or `nothing` if it could not be opened.
"""
function _pane_open(backend::_RexBackend, pane::Pane, path::String)
    program = pane.pager ? _pane__pager_command(path) : _pane__viewer_command(path)

    anchor, side = _rex__anchor(backend, pane)

    # The best fit divides the longer dimension of the block that is split.
    if side === :auto
        output = isempty(anchor) ? nothing : _rex__run(`rex block call -b $anchor size`)
        side   = isnothing(output) ? :right : _rex__best_side(output)
    end

    command = if side === :tab
        `rex run --focus=true -s $(backend.session)`
    else
        `rex split --split=$side --ratio $(pane.ratio) --focus=false`
    end

    command = `$command --label $(pane.name) --json`

    (side === :tab || isempty(anchor)) || (command = `$command -b $anchor`)

    output = _rex__run(`$command -- $program`)
    id     = isnothing(output) ? nothing : _rex__created(output)

    isnothing(id) && return nothing

    # The application gives a block its size only when it shows the block. Hence, the size
    # of a block in a tab that is not shown is set here.
    (side !== :tab && _rex__wait_size(id)) || _rex__set_size(backend, id)

    side === :tab && _rex__show_tab(backend, id)

    return id
end

"""
    _pane_find(backend::_PaneBackend, name::String) -> Union{Nothing, String}

Return the identifier of the open pane with the label `name` in the `backend`, or
`nothing` if there is none.
"""
function _pane_find(backend::_RexBackend, name::String)
    output = _rex__run(`rex block ls --json -s $(backend.session)`)

    return isnothing(output) ? nothing : _rex__labeled(output, name)
end

"""
    _pane_size(backend::_PaneBackend, id::String) -> Union{Nothing, Tuple{Int, Int}}

Return the number of lines and columns of the pane with the identifier `id` in the
`backend`, or `nothing` if the pane is not open.
"""
function _pane_size(::_RexBackend, id::String)
    output = _rex__run(`rex block call -b $id size`)

    return isnothing(output) ? nothing : _rex__size(output)
end

"""
    _pane_refresh(backend::_PaneBackend, id::String) -> Nothing

Make the pager of the pane with the identifier `id` in the `backend` load its content
again.
"""
function _pane_refresh(::_RexBackend, id::String)
    # The pager quits and is started again by the script of the pane.
    _rex__run(`rex send-key -b $id q`)

    return nothing
end

"""
    _pane_close(backend::_PaneBackend, id::String) -> Nothing

Close the pane with the identifier `id` in the `backend`.
"""
function _pane_close(::_RexBackend, id::String)
    _rex__run(`rex block close $id`)

    return nothing
end

"""
    _rex__run(command::Cmd) -> Union{Nothing, String}

Run the `command` of rex and return its output, or `nothing` if it failed.
"""
function _rex__run(command::Cmd)
    buf = IOBuffer()

    try
        process = run(pipeline(ignorestatus(command); stdout = buf, stderr = devnull))
        return success(process) ? String(take!(buf)) : nothing
    catch
        return nothing
    end
end

"""
    _rex__anchor(backend::_RexBackend, pane::Pane) -> Tuple{String, Symbol}

Return the identifier of the block beside which the `pane` is opened in the `backend` and
the side of it. They are those of the first anchor of the pane that exists, or the current
terminal with the best fit if there is none. The identifier is empty if the focused block
must be used.
"""
function _rex__anchor(backend::_RexBackend, pane::Pane)
    for (anchor, side) in pane.anchor
        id = if anchor isa String
            _pane_find(backend, anchor)
        elseif anchor === :current
            backend.anchor
        else
            _rex__at_position(backend, anchor)
        end

        isnothing(id) || return id, side
    end

    return backend.anchor, :auto
end

"""
    _rex__at_position(backend::_RexBackend, position::Symbol) -> Union{Nothing, String}

Return the identifier of the block at the `position` (`:right`, `:left`, `:above`, or
`:below`) of the current terminal in the `backend`, or `nothing` if there is none.
"""
function _rex__at_position(backend::_RexBackend, position::Symbol)
    isempty(backend.anchor) && return nothing

    # Without an argument, the window is that of the current terminal.
    output = _rex__run(`rex window inspect --json`)

    isnothing(output) && return nothing

    panes = String[p._id for p in values(_PANES) if !isnothing(p._id)]

    return _rex__neighbor(output, backend.anchor, position, panes)
end

"""
    _rex__created(output::AbstractString) -> Union{Nothing, String}

Return the identifier of the block created by rex from the JSON `output` of the command
that created it, or `nothing` if there is none.
"""
function _rex__created(output::AbstractString)
    found = match(r"\"block_ids\":\s*\[\s*\"([^\"]+)\"", output)

    return isnothing(found) ? nothing : String(found[1])
end

"""
    _rex__hidden_size(output::AbstractString, current::Vector{Pair{String, Vector{Float64}}}, anchor::String, rects::Vector{Pair{String, Vector{Float64}}}, id::String) -> Union{Nothing, Tuple{Int, Int}}

Return the number of lines and columns of the block `id`, which is not shown, or `nothing`
if they cannot be obtained. The JSON `output` is that of the command of rex that reports the
size of the block `anchor`, and `current` and `rects` are the rectangles in the tabs of the
blocks `anchor` and `id`, see [`_rex__rectangles`](@ref).

The size is rounded down, because content larger than the real block would be cut.
"""
function _rex__hidden_size(
    output::AbstractString,
    current::Vector{Pair{String, Vector{Float64}}},
    anchor::String,
    rects::Vector{Pair{String, Vector{Float64}}},
    id::String,
)
    size = _rex__size(output)
    i    = findfirst(x -> first(x) == anchor, current)
    j    = findfirst(x -> first(x) == id, rects)

    (isnothing(size) || isnothing(i) || isnothing(j)) && return nothing

    # A block that does not take the whole dimension of its tab loses at most two cells to
    # the borders.
    function cells(n, whole, part)
        whole > 0 || return n
        return max(floor(Int, n / whole * part + 1e-6) - (part < 1 ? 2 : 0), 1)
    end

    _, _, wa, ha = last(current[i])
    _, _, wb, hb = last(rects[j])

    return cells(first(size), ha, hb), cells(last(size), wa, wb)
end

"""
    _rex__labeled(output::AbstractString, label::AbstractString) -> Union{Nothing, String}

Return the identifier of the first block with the `label` in the JSON `output` of the
command of rex that lists the blocks, or `nothing` if there is none.
"""
function _rex__labeled(output::AbstractString, label::AbstractString)
    for object in eachmatch(r"\{[^{}]*\}", output)
        id    = match(r"\"block_id\":\s*\"([^\"]+)\"", object.match)
        found = match(r"\"label\":\s*\"([^\"]*)\"", object.match)

        if !isnothing(id) && !isnothing(found) && found[1] == label
            return String(id[1])
        end
    end

    return nothing
end

"""
    _rex__neighbor(output::AbstractString, id::AbstractString, position::Symbol, panes::Vector{String}) -> Union{Nothing, String}

Return the identifier of the block at the `position` (`:right`, `:left`, `:above`, or
`:below`) of the block `id`, from the JSON `output` of the command of rex that inspects
the window, or `nothing` if there is none.

If there are many, it is the one that shares the longest edge with the block `id`, and the
first one in the layout if they are equal. The blocks in `panes`, which were opened by the
package, are returned only if there is no other block.
"""
function _rex__neighbor(
    output::AbstractString, id::AbstractString, position::Symbol, panes::Vector{String}
)
    rects = _rex__rectangles(output, id)
    index = findfirst(x -> first(x) == id, rects)

    isnothing(index) && return nothing

    neighbor = nothing
    best     = (false, 0.0)

    for (other, rect) in rects
        edge  = _rex__shared_edge(last(rects[index]), rect, position)
        score = (!(other in panes), edge)

        if edge > 0 && (isnothing(neighbor) || score > best)
            neighbor = other
            best     = score
        end
    end

    return neighbor
end

"""
    _rex__rectangles(output::AbstractString, id::AbstractString) -> Vector{Pair{String, Vector{Float64}}}

Return the blocks in the same layer as the block `id` with their rectangles, in the order of
the layout, from the JSON `output` of the command of rex that inspects a window. It is empty
if the block is not there.

A rectangle has the horizontal and vertical coordinates of its top left corner, its width,
and its height, as fractions of the layer.
"""
function _rex__rectangles(output::AbstractString, id::AbstractString)
    pattern = r"\"rect\":\[([^\[\]]+)\],\"block_id\":\"([^\"]+)\""

    # The rectangles are relative to the layer; hence, the layers are not mixed.
    for layer in eachsplit(replace(output, r"\s+" => ""), "\"layer_id\"")
        rects = Pair{String, Vector{Float64}}[
            String(m[2]) => parse.(Float64, split(m[1], ',')) for
            m in eachmatch(pattern, layer)
        ]

        any(x -> first(x) == id, rects) && return rects
    end

    return Pair{String, Vector{Float64}}[]
end

"""
    _rex__session(output::AbstractString) -> Union{Nothing, String}

Return the identifier of the session of a block from the JSON `output` of the command of rex
that inspects the block, or `nothing` if it is not there.
"""
function _rex__session(output::AbstractString)
    found = match(r"\"session_id\":\s*\"([^\"]+)\"", output)

    return isnothing(found) ? nothing : String(found[1])
end

"""
    _rex__set_size(backend::_RexBackend, id::String) -> Nothing

Set the size of the block `id`, which is in a tab that the application does not show, so
that what is drawn there has the right size when the tab is shown. The application replaces
it with the exact size then.

The size is that of the tab of the current terminal in the `backend`, reduced to the part of
its tab that the block takes. Nothing is done if it cannot be obtained.
"""
function _rex__set_size(backend::_RexBackend, id::String)
    isempty(backend.anchor) && return nothing

    output  = _rex__run(`rex block call -b $(backend.anchor) size`)
    current = _rex__run(`rex window inspect --json`)
    block   = _rex__run(`rex block inspect $id --json`)

    any(isnothing, (output, current, block)) && return nothing

    window = match(r"\"window_id\":\s*\"([^\"]+)\"", block)

    isnothing(window) && return nothing

    other = _rex__run(`rex window inspect $(window[1]) --json`)

    isnothing(other) && return nothing

    size = _rex__hidden_size(
        output,
        _rex__rectangles(current, backend.anchor),
        backend.anchor,
        _rex__rectangles(other, id),
        id,
    )

    isnothing(size) && return nothing

    arguments = "\"rows\":$(first(size)),\"columns\":$(last(size))"

    # The size of the cells, in pixels, is the same in every tab.
    width  = match(r"\"cell_width_px\":\s*(\d+)", output)
    height = match(r"\"cell_height_px\":\s*(\d+)", output)

    if !isnothing(width) && !isnothing(height)
        arguments *= ",\"cell_width_px\":$(width[1]),\"cell_height_px\":$(height[1])"
    end

    _rex__run(`rex block call -b $id resize $("{$arguments}")`)

    return nothing
end

"""
    _rex__shared_edge(a::Vector{Float64}, b::Vector{Float64}, position::Symbol) -> Float64

Return the length of the edge that the rectangle `a` shares with the rectangle `b` at the
`position` (`:right`, `:left`, `:above`, or `:below`) of `a`, or 0 if `b` is not there. The
rectangles are those of [`_rex__rectangles`](@ref).
"""
function _rex__shared_edge(a::Vector{Float64}, b::Vector{Float64}, position::Symbol)
    xa, ya, wa, ha = a
    xb, yb, wb, hb = b

    gap = if position === :right
        xb - (xa + wa)
    elseif position === :left
        xa - (xb + wb)
    elseif position === :above
        ya - (yb + hb)
    else
        yb - (ya + ha)
    end

    # The fractions have rounding errors.
    abs(gap) < 1e-6 || return 0.0

    edge = if position in (:above, :below)
        min(xa + wa, xb + wb) - max(xa, xb)
    else
        min(ya + ha, yb + hb) - max(ya, yb)
    end

    return max(round(edge; digits = 6), 0.0)
end

"""
    _rex__show_tab(backend::_RexBackend, id::String) -> Nothing

Ask the application that shows the current terminal in the `backend` to show the tab with
the block `id`. The application does not follow the focus of the server; hence, its own
action is used, which it refuses if its remote control is turned off. Nothing happens then.
"""
function _rex__show_tab(backend::_RexBackend, id::String)
    isempty(backend.anchor) && return nothing

    output = _rex__run(`rex block call -b $(backend.anchor) size`)
    tabs   = _rex__run(`rex window ls -s $(backend.session) --json`)

    (isnothing(output) || isnothing(tabs)) && return nothing

    client = match(r"\"owner\":\s*\"([^\"]+)\"", output)
    index  = _rex__tab_index(tabs, id)

    (isnothing(client) || isnothing(index)) && return nothing

    action = `client.tab.goto index=$index`

    _rex__run(`rex -C $(client[1]) do $action -s $(backend.session)`)

    return nothing
end

"""
    _rex__size(output::AbstractString) -> Union{Nothing, Tuple{Int, Int}}

Return the number of lines and columns of a block from the JSON `output` of the command of
rex that reports its size, or `nothing` if they are not there.
"""
function _rex__size(output::AbstractString)
    columns = match(r"\"columns\":\s*(\d+)", output)
    rows    = match(r"\"rows\":\s*(\d+)", output)

    (isnothing(columns) || isnothing(rows)) && return nothing

    return parse(Int, rows[1]), parse(Int, columns[1])
end

"""
    _rex__best_side(output::AbstractString) -> Symbol

Return the side in which a block is best split, from the JSON `output` of the command of
rex that reports its size: `:right` if the block is wider than it is tall, in pixels, and
`:above` otherwise. Without the size of the cells, they are taken as twice as tall as they
are wide.
"""
function _rex__best_side(output::AbstractString)
    size = _rex__size(output)

    isnothing(size) && return :right

    width  = match(r"\"cell_width_px\":\s*(\d+)", output)
    height = match(r"\"cell_height_px\":\s*(\d+)", output)

    cell_width  = isnothing(width) ? 1 : max(parse(Int, width[1]), 1)
    cell_height = isnothing(height) ? 2 * cell_width : max(parse(Int, height[1]), 1)

    return last(size) * cell_width >= first(size) * cell_height ? :right : :above
end

"""
    _rex__tab_index(output::AbstractString, id::AbstractString) -> Union{Nothing, Int}

Return the position, from 1, of the tab with the block `id` from the JSON `output` of the
command of rex that lists the windows, or `nothing` if the block is not there.
"""
function _rex__tab_index(output::AbstractString, id::AbstractString)
    index = 0

    # Each window is followed by its blocks.
    for found in eachmatch(r"\"(window_id|block_id)\":\s*\"([^\"]+)\"", output)
        if found[1] == "window_id"
            index += 1
        elseif found[2] == id
            return index
        end
    end

    return nothing
end

"""
    _rex__wait_size(id::String) -> Bool

Wait until the application gives a size to the new block `id`, which happens after the
layout is updated, and return whether it did. It does not if the block is in a tab that is
not shown.
"""
function _rex__wait_size(id::String)
    for _ in 1:20
        output = _rex__run(`rex block call -b $id size`)

        # The block was closed; hence, there is nothing to wait for.
        isnothing(output) && return true

        occursin(r"\"desired\":\s*\[\s*\{", output) && return true

        sleep(0.05)
    end

    return false
end
