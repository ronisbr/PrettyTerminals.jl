## Description #############################################################################
#
# Display that shows figures in the terminal: anything that can be shown as a PNG image,
# such as the figures of the plotting packages, is drawn with an `Image` element.
#
############################################################################################

public display_figures!, display_docs!

# Stream in which the figures are shown. If it is `nothing`, `stdout` is used.
const _FIGURE_DISPLAY_IO = Ref{Union{Nothing, IO}}(nothing)

# How the figures are drawn. If it is `nothing`, it is detected from the terminal.
const _FIGURE_DISPLAY_GRAPHICS = Ref{Union{Nothing, Symbol}}(nothing)

# Valid modes of the display of figures.
const _FIGURE_MODES = (:plain, :debug)

"""
    struct _FigureDisplay <: AbstractDisplay

Display of the Julia display stack that shows in the terminal the values that can be shown
as a PNG image. It is installed by [`display_figures!`](@ref).

# Fields

- `mode::Symbol`: What is shown with each value: `:plain` or `:debug`.
- `options::NamedTuple`: Keywords of the [`Image`](@ref) that shows each value.
- `pane::Union{Nothing, Pane}`: Pane in which the values are shown, or `nothing` for the
    current terminal.
"""
struct _FigureDisplay <: AbstractDisplay
    mode::Symbol
    options::NamedTuple
    pane::Union{Nothing, Pane}
end

"""
    struct _DocsDisplay <: AbstractDisplay

Display of the Julia display stack that shows the Markdown documents, such as the
documentation shown by the help mode of the REPL, with a [`MarkdownText`](@ref). It is
installed by [`display_docs!`](@ref).

# Fields

- `pane::Union{Nothing, Pane}`: Pane in which the documents are shown, or `nothing` to
    show them in the current terminal.
- `theme::Theme`: Theme with which the documents are shown.
"""
struct _DocsDisplay <: AbstractDisplay
    pane::Union{Nothing, Pane}
    theme::Theme
end

"""
    struct _FigureBox <: AbstractElement

Element that shows a figure in the debugging mode of the display of figures: a box with
the picture and, under a line that joins its sides, the information about the figure. The
border is that of the [`Panel`](@ref)s of the theme.

# Fields

- `content::Image`: The picture.
- `layout::Layout`: Geometry.
- `format::Nothing`: Unused; the shapes are those of the panels.
- `style::Nothing`: Unused; the faces are those of the panels.
- `title::String`: Title in the top border.
- `details::VStack`: Information shown under the picture.
"""
struct _FigureBox <: AbstractElement
    content::Image
    layout::Layout
    format::Nothing
    style::Nothing
    title::String
    details::VStack
end

function measure_content(el::_FigureBox, ctx::RenderContext)
    fmt, _  = _figure_box__theme(ctx)
    extra   = (fmt.border === :none ? 0 : 2) + 2
    picture = measure(el.content, ctx)
    details = measure(el.details, ctx)

    return Measurement(
        max(picture.minimum, details.minimum) + extra,
        max(picture.maximum, details.maximum) + extra,
    )
end

function render_content(
    el::_FigureBox, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt, sty = _figure_box__theme(ctx)
    bordered = fmt.border !== :none
    inner    = max(width - (bordered ? 2 : 0) - 2, 1)

    # The box is as wide as the picture, unless the information needs more columns and
    # they are available.
    picture = render(el.content, ctx, inner)
    span    = max(picture.width, min(measure(el.details, ctx).maximum, inner))
    details = _align_block(render(el.details, ctx, span), span, :l)
    insets  = Insets(; left = 1, right = 1)
    picture = _inset_block(_align_block(picture, span, :c), insets)
    details = _inset_block(details, insets)
    span    += 2

    if !bordered
        line = _apply_face((ctx.unicode ? "─" : "-")^span, sty.border)
        return _vcat_blocks(RenderedBlock[picture, details], StyledLine[line])
    end

    chars = _BORDERS[fmt.border]
    joins = _BORDER_JUNCTIONS[fmt.border]
    side  = _apply_face(string(chars.v), sty.border)
    mark  = _ellipsis(ctx)
    lines = StyledLine[]

    push!(
        lines,
        _concat(
            _apply_face(string(chars.tl), sty.border),
            _titled_line(
                el.title, span, chars.h, fmt.title_alignment, sty.border, sty.title, mark
            ),
            _apply_face(string(chars.tr), sty.border),
        ),
    )

    for l in picture.lines
        push!(lines, _concat(side, l, side))
    end

    push!(lines, _apply_face(string(joins.l, string(chars.h)^span, joins.r), sty.border))

    for l in details.lines
        push!(lines, _concat(side, l, side))
    end

    push!(lines, _apply_face(string(chars.bl, string(chars.h)^span, chars.br), sty.border))

    return RenderedBlock(lines, span + 2)
end

"""
    display_figures!(enable::Bool = true; kwargs...) -> Nothing

Select whether the figures are shown in the terminal. If `enable` is `true`, every value
that can be shown as a PNG image and that is displayed, either by `display` or as the
result of an expression in the REPL, is drawn in the terminal with an [`Image`](@ref).
This includes the figures of **Makie.jl** and of **Plots.jl**, which are then not opened
in a window. If `enable` is `false`, the usual behavior is restored.

With the `mode` `:debug`, each figure is drawn inside a box that also has, under the
picture, information to debug it: the type of the value, the size of the image, and how
long it took to be rendered. If **Makie.jl** is loaded, its figures also show the backend,
the size and the layout of the figure, and the tree of its blocks with their plots.

With a `pane`, the figures are shown in that [`Pane`](@ref) of the terminal multiplexer
instead of in the current terminal, which stays free. Each figure replaces the previous one
if the pane has the default way of updating; hence, the pane always shows the last figure.
A figure fills the pane unless a width or a height is given. Without a multiplexer, the
figures are shown in the current terminal.

In the current terminal, the figures are drawn only with the graphics of kitty or of
iTerm2, see [`RenderContext`](@ref). In any other terminal this function has no effect:
the figures are shown as if it had not been called.

# Keywords

- `mode::Symbol`: What is shown with each figure: `:plain` for the picture alone, or
    `:debug` for the picture in a box with information to debug it.
    (**Default**: `:plain`)
- `pane::Union{Nothing, AbstractString, Pane}`: Pane in which the figures are shown, or
    its name. `nothing` shows them in the current terminal.
    (**Default**: `nothing`)
- Any keyword of [`Image`](@ref), which is applied to every figure. Without keywords, a
    figure has its natural size, reduced to the width of the terminal.

# Extended help

## Throws

- `ArgumentError`: If `mode` is not valid, or if a keyword is not a keyword of
    [`Image`](@ref).

## Examples

```julia
using PrettyTerminals, CairoMakie
import PrettyTerminals as PT

PT.display_figures!()

lines(1:10, rand(10))

PT.display_figures!(; width = PT.Fixed(80), border = :rounded)
PT.display_figures!(; mode = :debug)
PT.display_figures!(; pane = "figures")
PT.display_figures!(false)
```
"""
function display_figures!(
    enable::Bool = true;
    mode::Symbol = :plain,
    pane::Union{Nothing, AbstractString, Pane} = nothing,
    kwargs...,
)
    _check_symbol(:mode, mode, _FIGURE_MODES)

    options = NamedTuple(kwargs)

    # The keywords are checked now instead of when the first figure is shown.
    Image(UInt8[]; options...)

    # A display installed before is replaced.
    for display in filter(d -> d isa _FigureDisplay, Base.Multimedia.displays)
        popdisplay(display)
    end

    target = pane isa AbstractString ? Pane(pane) : pane

    enable && pushdisplay(_FigureDisplay(mode, options, target))

    return nothing
end

"""
    display_docs!(enable::Bool = true; kwargs...) -> Nothing

Select whether the documentation is shown by this package. If `enable` is `true`, every
Markdown document that is displayed is shown in the current terminal with a
[`MarkdownText`](@ref) instead of with the renderer of Julia. This includes what the help
mode of the REPL shows, as in `?sin`, and the result of `@doc`. If `enable` is `false`,
the usual behavior is restored.

# Keywords

- `pane::Union{Nothing, AbstractString, Pane}`: [`Pane`](@ref) of the terminal multiplexer
    in which the documents are shown, or its name, instead of the current terminal. If no
    pane has the name yet, it is created with a pager, so that a long document starts at
    its top and can be scrolled. Without a multiplexer, the documents are shown in the
    current terminal.
    (**Default**: `nothing`)
- `theme::Theme`: Theme with which the documents are shown. The format and the style of
    the [`MarkdownText`](@ref) in the theme select how they look; pass
    [`theme__default`](@ref) for the look of the package.
    (**Default**: `theme__nano()`)

# Extended help

## Examples

```julia
using PrettyTerminals
import PrettyTerminals as PT

PT.display_docs!()

# help?> sin

# In a pane to the side, which is reused by the next document.
PT.display_docs!(; pane = "docs")
PT.display_docs!(; pane = PT.Pane("api"; side = :below, pager = true))
PT.display_docs!(; theme = PT.theme__default)

# A theme that changes the code blocks of a nano one.
format = PT.MarkdownTextFormat(; code = (; line_numbers = true))

PT.display_docs!(; theme = PT.Theme(PT.theme__nano(:wood); markdown_text_format = format))
PT.display_docs!(false)
```
"""
function display_docs!(
    enable::Bool = true;
    pane::Union{Nothing, AbstractString, Pane} = nothing,
    theme::Theme = theme__nano(),
)
    target = _docs__pane(pane)

    # A display installed before is replaced.
    for display in filter(d -> d isa _DocsDisplay, Base.Multimedia.displays)
        popdisplay(display)
    end

    enable && pushdisplay(_DocsDisplay(target, theme))

    return nothing
end

function Base.display(display::_DocsDisplay, document::Markdown.MD)
    # Without a multiplexer, a pane is shown in the current terminal.
    target = something(display.pane, stdout)

    pretty_terminal(target, MarkdownText(document); display.theme)

    return nothing
end

function Base.displayable(display::_FigureDisplay, ::MIME"image/png")
    _figure_display__in_pane(display) && return true
    return _figure_display__context().graphics in (:kitty, :iterm2)
end

function Base.display(display::_FigureDisplay, mime::MIME"image/png", @nospecialize(x))
    # Without the graphics of the terminal, the value is left to the other displays.
    displayable(display, mime) || throw(MethodError(Base.display, (display, mime, x)))

    buf     = IOBuffer()
    seconds = @elapsed show(buf, mime, x)
    bytes   = take!(buf)
    name    = string(nameof(typeof(x)))
    in_pane = _figure_display__in_pane(display)
    options = display.options

    # In a pane, a figure fills the space unless its size is selected.
    if in_pane &&
        display.mode === :plain &&
        !any(in(keys(options)), (:width, :height, :layout))
        rows, columns = displaysize(display.pane::Pane)
        options = (; width = Fixed(columns), height = Fixed(rows), options...)
    end

    image  = Image(bytes; alt = name, options...)
    figure = image

    if display.mode === :debug
        unicode = in_pane ? _context__detect_unicode() : _figure_display__context().unicode
        pixels  = last(_image__probe(bytes))
        info    = (; pixels, bytes = length(bytes), seconds, unicode)
        details = _figure_box__details(x, info)
        figure  = _FigureBox(image, Layout(), nothing, nothing, name, details)
    end

    if in_pane
        pretty_terminal(display.pane::Pane, figure)
        return nothing
    end

    pretty_terminal(
        something(_FIGURE_DISPLAY_IO[], stdout),
        figure;
        graphics = _FIGURE_DISPLAY_GRAPHICS[],
    )

    return nothing
end

function Base.display(display::_FigureDisplay, @nospecialize(x))
    mime = MIME"image/png"()

    # A value that is not an image is left to the other displays.
    if !(showable(mime, x) && displayable(display, mime))
        throw(MethodError(Base.display, (display, x)))
    end

    return Base.display(display, mime, x)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _docs__pane(pane::Union{Nothing, AbstractString, Pane}) -> Union{Nothing, Pane}

Return the pane in which documentation is shown from the keyword `pane`: the pane itself,
the pane with that name, which is created with a pager if it does not exist yet, or
`nothing`.
"""
function _docs__pane(pane::Union{Nothing, AbstractString, Pane})
    pane isa Union{Nothing, Pane} && return pane

    return @lock _PANES_LOCK haskey(_PANES, pane) ? Pane(pane) : Pane(pane; pager = true)
end

"""
    _figure_display__in_pane(display::_FigureDisplay) -> Bool

Return whether the `display` shows the figures in a pane: it has one, the pane draws the
images with the graphics of the terminal, and there is a multiplexer.
"""
function _figure_display__in_pane(display::_FigureDisplay)
    pane = display.pane

    return !isnothing(pane) && !pane.pager && !isnothing(_pane__backend())
end

"""
    _figure_display__context() -> RenderContext

Return the context of the stream in which the figures are shown.
"""
function _figure_display__context()
    io = something(_FIGURE_DISPLAY_IO[], stdout)
    return RenderContext(io; graphics = _FIGURE_DISPLAY_GRAPHICS[])
end

"""
    _figure_details(x, info::NamedTuple) -> Vector{Any}

Return the elements shown under the figure `x` in the debugging mode of the display of
figures, from top to bottom. The `info` has the size of the image in `pixels`, as rows and
columns, its number of `bytes`, the `seconds` taken to render it, and whether the terminal
supports `unicode`.

The extensions add methods for the figures of the plotting packages. The lines about the
image are built with [`_figure_details__image`](@ref) and
[`_figure_details__render`](@ref).
"""
function _figure_details(@nospecialize(x), info::NamedTuple)
    rows = Pair{String, String}[
        "Type" => string(typeof(x)),
        "Image" => _figure_details__image(info),
        "Render" => _figure_details__render(info),
    ]

    return Any[KeyValue(rows)]
end

"""
    _figure_details__image(info::NamedTuple) -> String

Return the description of the image of a figure, with its size in pixels and in bytes,
from the `info` of [`_figure_details`](@ref).
"""
function _figure_details__image(info::NamedTuple)
    rows, columns = info.pixels
    times = info.unicode ? "×" : "x"
    bytes = info.bytes

    size = if bytes < 1024
        "$bytes B"
    elseif bytes < 1024^2
        "$(round(bytes / 1024; digits = 1)) KiB"
    else
        "$(round(bytes / 1024^2; digits = 1)) MiB"
    end

    return "$columns $times $rows px, $size"
end

"""
    _figure_details__render(info::NamedTuple) -> String

Return the time taken to render a figure from the `info` of [`_figure_details`](@ref).
"""
function _figure_details__render(info::NamedTuple)
    seconds = info.seconds

    seconds < 1 && return "$(round(Int, 1000 * seconds)) ms"

    return "$(round(seconds; digits = 2)) s"
end

"""
    _figure_box__details(x, info::NamedTuple) -> VStack

Return the information shown under the figure `x` in the debugging mode, see
[`_figure_details`](@ref). If the information of a plotting package cannot be obtained,
which can happen with a version that changed its internals, the general one is shown with
the error.
"""
function _figure_box__details(@nospecialize(x), info::NamedTuple)
    details = try
        _figure_details(x, info)
    catch err
        general = invoke(_figure_details, Tuple{Any, NamedTuple}, x, info)
        push!(general, "Details unavailable: $(nameof(typeof(err)))")
    end

    return VStack(details...)
end

"""
    _figure_box__theme(ctx::RenderContext) -> PanelFormat, PanelStyle

Return the format and the style of the box of a figure, which are those of the panels in
the theme of the context `ctx`.
"""
function _figure_box__theme(ctx::RenderContext)
    format = _theme__resolve(PanelFormat(), ctx.theme, ctx.unicode)
    style  = _theme__resolve(PanelStyle(), ctx.theme, true)

    return format, style
end
