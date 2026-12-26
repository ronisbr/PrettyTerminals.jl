## Description #############################################################################
#
# Entry point of the package and the `Base.show` methods of the elements.
#
############################################################################################

export pretty_terminal

"""
    pretty_terminal(el; kwargs...) -> Nothing
    pretty_terminal(io::IO, el; kwargs...) -> Nothing
    pretty_terminal(String, el; kwargs...) -> String

Show `el` on the terminal. `el` is an element or anything that [`element`](@ref) can
convert, such as a string. The output goes to `io`, which defaults to `stdout`; if the
first argument is `String`, the output is returned as a string instead.

Sizes are resolved at this moment against the available width. Escape sequences are
emitted only when colors are enabled, so output sent to a file or a pipe is clean text.

While a live region is active on `io`, the output is written above it and stays in the
scrollback.

# Keywords

- `display_size::Union{Nothing, Tuple{Int, Int}}`: Number of lines and columns available.
    `nothing` uses `displaysize(io)`.
    (**Default**: `nothing`)
- `color::Union{Nothing, Bool, Symbol}`: Color support: `true`, `false`, or one of
    `:none`, `:ansi16`, `:ansi256`, and `:truecolor`. `nothing` detects it from `io` and
    from the environment.
    (**Default**: `nothing`)
- `unicode::Union{Nothing, Bool}`: Whether non-ASCII characters can be used for shapes. If
    `false`, every format falls back to its ASCII counterpart. `nothing` detects it from
    the environment.
    (**Default**: `nothing`)
- `theme::Union{Nothing, Theme}`: Theme to use. `nothing` uses the theme set by
    [`with_theme`](@ref), if any.
    (**Default**: `nothing`)
- `graphics::Union{Nothing, Symbol}`: How images are drawn: `:kitty`, `:iterm2`,
    `:blocks`, or `:none`. `nothing` detects it from the environment if `io` is a
    terminal; any other output uses `:blocks`. While a live region is active, `:kitty`
    and `:iterm2` are replaced by `:blocks`.
    (**Default**: `nothing`)

# Extended help

## Examples

```julia
using PrettyTerminals
import PrettyTerminals as PT

pretty_terminal(PT.Panel("Hello"; title = "Greeting"))

str = pretty_terminal(String, PT.Rule("Orbit"); display_size = (24, 40), color = false)
```
"""
function pretty_terminal(
    @nospecialize(io::IO),
    @nospecialize(el);
    display_size::Union{Nothing, Tuple{Integer, Integer}} = nothing,
    color::Union{Nothing, Bool, Symbol} = nothing,
    unicode::Union{Nothing, Bool} = nothing,
    theme::Union{Nothing, Theme} = nothing,
    graphics::Union{Nothing, Symbol} = nothing,
)
    # NOTE: `@nospecialize` lets the code that is precompiled with a buffer be used with any
    # other stream, such as a terminal, which cannot be used during the precompilation. The
    # stream is accessed only a few times for each output; hence, this has no cost.
    region = _live__active_region(io)

    if isnothing(region)
        ctx = RenderContext(io; display_size, color, unicode, theme, graphics)
        _print_element(io, element(el), ctx; trailing_newline = true)
        return nothing
    end

    # While a live region is active, the output is rendered for the stream of the region
    # and written permanently above it.
    ctx = RenderContext(
        region._io;
        display_size = something(display_size, Some(region._display_size)),
        color = something(color, Some(region._color)),
        unicode = something(unicode, Some(region._unicode)),
        theme = something(theme, _SCOPED_THEME[], Some(region._theme)),
        graphics = graphics in (nothing, :kitty, :iterm2) ? :blocks : graphics,
    )

    buf = IOBuffer()
    _print_element(buf, element(el), ctx; trailing_newline = true)
    _live__print_above(region, take!(buf))

    return nothing
end

pretty_terminal(@nospecialize(el); kwargs...) = pretty_terminal(stdout, el; kwargs...)

function pretty_terminal(::Type{String}, @nospecialize(el); kwargs...)
    io = IOBuffer()
    pretty_terminal(io, el; kwargs...)
    return String(take!(io))
end

"""
    show(io::IO, el::AbstractElement) -> Nothing

Print a compact one-line summary of the element `el` to `io`, such as
`Panel(TextBlock("Hello"))`. Use `display`, `print`, or [`pretty_terminal`](@ref) to
render the element.
"""
function Base.show(@nospecialize(io::IO), @nospecialize(el::AbstractElement))
    print(io, nameof(typeof(el)), "(")
    _show_compact_content(io, el.content)
    print(io, ")")
    return nothing
end

"""
    show(io::IO, ::MIME"text/plain", el::AbstractElement) -> Nothing

Render the element `el` to `io`, taking the display size and the color support from the
properties of `io`. This is what `display` calls.
"""
function Base.show(
    @nospecialize(io::IO), ::MIME"text/plain", @nospecialize(el::AbstractElement)
)
    _print_element(io, el, RenderContext(io); trailing_newline = false)
    return nothing
end

"""
    print(io::IO, el::AbstractElement) -> Nothing

Render the element `el` to `io` without a trailing line break, taking the display size and
the color support from the properties of `io`.
"""
function Base.print(@nospecialize(io::IO), @nospecialize(el::AbstractElement))
    _print_element(io, el, RenderContext(io); trailing_newline = false)
    return nothing
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _render_lines(el::AbstractElement, ctx::RenderContext; kwargs...) -> Vector{StyledLine}

Render the element `el` at the display width of the context `ctx` and return its lines
without unstyled trailing spaces.

# Keywords

- `height::Union{Nothing, Int}`: Definite height offered to the element, used only if its
    layout height is `Fill` or `Fraction`.
    (**Default**: `nothing`)
"""
function _render_lines(
    @nospecialize(el::AbstractElement),
    ctx::RenderContext;
    height::Union{Nothing, Int} = nothing,
)
    # The mathematical expressions that must be typeset are collected while the element is
    # rendered. If there are any, they are typeset together and the element is rendered
    # again.
    gather = !isnothing(_MATH_ENGINE[]) && ctx.graphics in (:kitty, :iterm2)
    gather && (ctx._cache[_MATH_PENDING] = _MathJob[])

    block = render(el, ctx, ctx.display_size[2]; height)

    if gather
        pending = ctx._cache[_MATH_PENDING]::Vector{_MathJob}
        empty!(ctx._cache)

        if !isempty(pending)
            _math__typeset(pending)
            block = render(el, ctx, ctx.display_size[2]; height)
        end
    end

    return StyledLine[_rstrip_unstyled(l) for l in block.lines]
end

"""
    _print_element(io::IO, el::AbstractElement, ctx::RenderContext; kwargs...) -> Nothing

Render the element `el` with the context `ctx` and write it to `io`.

# Keywords

- `trailing_newline::Bool`: Whether a line break is written after the last line.
    (**Default**: `true`)
"""
function _print_element(
    @nospecialize(io::IO),
    @nospecialize(el::AbstractElement),
    ctx::RenderContext;
    trailing_newline::Bool = true,
)
    lines = _render_lines(el, ctx)

    # The output is assembled first so that it reaches `io` in a single write.
    buf = IOBuffer()

    for (i, l) in enumerate(lines)
        _write_line(buf, l, ctx.color)
        (trailing_newline || i < length(lines)) && print(buf, '\n')
    end

    write(io, take!(buf))

    return nothing
end
