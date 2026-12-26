## Description #############################################################################
#
# Render context and detection of the terminal capabilities.
#
############################################################################################

public RenderContext, themed_format, themed_style

"""
    struct RenderContext

Everything an element may need to know about where it is being rendered. Capabilities are
read once per rendering into the context; elements never query the environment.

    RenderContext(io::IO; kwargs...) -> RenderContext

Create a context for the output `io`. Each keyword left as `nothing` is detected.

# Keywords

- `display_size::Union{Nothing, Tuple{Int, Int}}`: Number of lines and columns available.
    It is detected from `displaysize(io)`.
    (**Default**: `nothing`)
- `color::Union{Nothing, Bool, Symbol}`: Color support: `:none`, `:ansi16`, `:ansi256`,
    or `:truecolor`. `true` selects the detected depth and `false` is the same as `:none`.
    It is detected from the `:color` property of `io` and from the environment variables
    `NO_COLOR`, `COLORTERM`, and `TERM`.
    (**Default**: `nothing`)
- `unicode::Union{Nothing, Bool}`: Whether non-ASCII characters can be used for shapes. It
    is detected from the locale environment variables.
    (**Default**: `nothing`)
- `interactive::Union{Nothing, Bool}`: Whether `io` is a terminal that supports cursor
    movement. It is detected from the type of `io` and from the environment.
    (**Default**: `nothing`)
- `theme::Union{Nothing, Theme}`: Theme in effect. `nothing` selects the theme set by
    [`with_theme`](@ref), if any.
    (**Default**: `nothing`)
- `graphics::Union{Nothing, Symbol}`: How images are drawn: `:kitty`, `:iterm2`,
    `:blocks`, or `:none`. It is detected from the environment if `io` is an interactive
    terminal; any other output uses `:blocks`. Without colors it is always `:none`, and
    `:blocks` also needs Unicode.
    (**Default**: `nothing`)

# Fields

- `display_size::Tuple{Int, Int}`: Number of lines and columns available.
- `color::Symbol`: Color support: `:none`, `:ansi16`, `:ansi256`, or `:truecolor`.
- `unicode::Bool`: Whether non-ASCII characters can be used for shapes.
- `interactive::Bool`: Whether the output is a terminal that supports cursor movement.
- `theme::Theme`: Theme in effect.
- `graphics::Symbol`: How images are drawn: `:kitty`, `:iterm2`, `:blocks`, or `:none`.
"""
struct RenderContext
    display_size::Tuple{Int, Int}
    color::Symbol
    unicode::Bool
    interactive::Bool
    theme::Theme
    graphics::Symbol

    # == Private Fields ====================================================================

    # Results that are expensive to compute and valid only for this context, keyed by
    # element.
    _cache::IdDict{Any, Any}

    # == Constructors ======================================================================

    function RenderContext(
        display_size::Tuple{Integer, Integer},
        color::Symbol,
        unicode::Bool,
        interactive::Bool,
        theme::Theme,
        graphics::Symbol = :blocks,
    )
        _check_symbol(:color, color, _COLOR_DEPTHS)
        _check_symbol(:graphics, graphics, _GRAPHICS)

        size = (max(Int(display_size[1]), 1), max(Int(display_size[2]), 1))

        # Images are escape sequences or colored characters; hence, there are none without
        # colors, and the half blocks need Unicode.
        if color === :none || (graphics === :blocks && !unicode)
            graphics = :none
        end

        return new(size, color, unicode, interactive, theme, graphics, IdDict{Any, Any}())
    end
end

function RenderContext(
    @nospecialize(io::IO);
    display_size::Union{Nothing, Tuple{Integer, Integer}} = nothing,
    color::Union{Nothing, Bool, Symbol} = nothing,
    unicode::Union{Nothing, Bool} = nothing,
    interactive::Union{Nothing, Bool} = nothing,
    theme::Union{Nothing, Theme} = nothing,
    graphics::Union{Nothing, Symbol} = nothing,
)
    interactive = something(interactive, _context__detect_interactive(io))

    return RenderContext(
        something(display_size, displaysize(io)),
        _context__color(io, color),
        something(unicode, _context__detect_unicode()),
        interactive,
        something(theme, _SCOPED_THEME[], _EMPTY_THEME),
        something(graphics, _context__detect_graphics(interactive)),
    )
end

"""
    themed_format(el::AbstractElement, ctx::RenderContext) -> Any

Return the format of the element `el` with every unset field filled from the theme levels
described in [`Theme`](@ref). If the context `ctx` reports no Unicode support, the ASCII
preset of the format is applied. Return `nothing` for elements without a format.
"""
function themed_format(el::AbstractElement, ctx::RenderContext)
    return _theme__resolve(el.format, ctx.theme, ctx.unicode)
end

"""
    themed_style(el::AbstractElement, ctx::RenderContext) -> Any

Return the style of the element `el` with every unset face filled from the theme levels
described in [`Theme`](@ref). Return `nothing` for elements without a style.
"""
function themed_style(el::AbstractElement, ctx::RenderContext)
    return _theme__resolve(el.style, ctx.theme, true)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

# Valid color depths.
const _COLOR_DEPTHS = (:none, :ansi16, :ansi256, :truecolor)

# Valid ways of drawing images. The first two send the pixels to the terminal.
const _GRAPHICS = (:kitty, :iterm2, :blocks, :none)

# Theme used when none is in effect.
const _EMPTY_THEME = Theme()

"""
    _ellipsis(ctx::RenderContext) -> String

Return the continuation mark for cropped content in the context `ctx`.
"""
_ellipsis(ctx::RenderContext) = ctx.unicode ? "…" : "..."

"""
    _context__color(io::IO, color::Union{Nothing, Bool, Symbol}) -> Symbol

Return the color depth for `io` given the user request `color`, detecting what was not
specified.
"""
function _context__color(@nospecialize(io::IO), color::Union{Nothing, Bool, Symbol})
    color isa Symbol && return color
    color === false && return :none
    color === true && return _context__detect_color_depth()

    # An explicit `:color` property wins over the environment.
    explicit = io isa IOContext && haskey(io, :color)
    !explicit && !isempty(get(ENV, "NO_COLOR", "")) && return :none

    return get(io, :color, false)::Bool ? _context__detect_color_depth() : :none
end

"""
    _context__detect_color_depth() -> Symbol

Return the color depth announced by the environment variables `COLORTERM` and `TERM`.
"""
function _context__detect_color_depth()
    colorterm = lowercase(get(ENV, "COLORTERM", ""))
    (occursin("truecolor", colorterm) || occursin("24bit", colorterm)) && return :truecolor
    occursin("256", get(ENV, "TERM", "")) && return :ansi256
    return :ansi16
end

"""
    _context__detect_unicode() -> Bool

Return whether the locale announced by the environment supports Unicode. When no locale
variable is set, Unicode is assumed, except on the Linux virtual console.
"""
function _context__detect_unicode()
    for var in ("LC_ALL", "LC_CTYPE", "LANG")
        value = get(ENV, var, "")
        isempty(value) && continue
        normalized = replace(lowercase(value), "-" => "")
        return occursin("utf8", normalized)
    end

    return get(ENV, "TERM", "") != "linux"
end

"""
    _context__detect_graphics(interactive::Bool) -> Symbol

Return how images are drawn according to the environment: `:kitty` for terminals with the
kitty graphics protocol and Unicode placeholders (kitty, Ghostty, and rex), `:iterm2` for
those with the inline images of iTerm2, and `:blocks` otherwise. An output that is not an
`interactive` terminal, and a terminal inside tmux, always use `:blocks`.
"""
function _context__detect_graphics(interactive::Bool)
    interactive || return :blocks
    haskey(ENV, "TMUX") && return :blocks

    term    = get(ENV, "TERM", "")
    program = get(ENV, "TERM_PROGRAM", "")

    haskey(ENV, "KITTY_WINDOW_ID") && return :kitty
    (occursin("kitty", term) || occursin("ghostty", term)) && return :kitty
    program == "ghostty" && return :kitty

    # rex is built with the library of Ghostty; hence, it has the same graphics.
    (program == "rex" || term == "xterm-rex") && return :kitty

    program in ("iTerm.app", "WezTerm", "vscode") && return :iterm2
    get(ENV, "LC_TERMINAL", "") == "iTerm2" && return :iterm2

    return :blocks
end

"""
    _context__detect_interactive(io::IO) -> Bool

Return whether `io` is a terminal in which the cursor can be moved. Dumb terminals and
continuous-integration environments are not interactive.
"""
function _context__detect_interactive(@nospecialize(io::IO))
    raw = io isa IOContext ? io.io : io
    raw isa Base.TTY || return false
    get(ENV, "TERM", "") == "dumb" && return false
    haskey(ENV, "CI") && return false
    return true
end
