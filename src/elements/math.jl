## Description #############################################################################
#
# Math element: a mathematical expression written in LaTeX, shown as Unicode text or as a
# typeset image.
#
############################################################################################

public Math, MathFormat, MathStyle, clear_math_cache!

# Valid values of the format field `render`.
const _MATH_RENDERS = (:auto, :image, :unicode, :source)

# Size, in pixels, of a cell of the images of the expressions, and of their font when the
# scale of the format is 1. The terminal scales each image to the cells that it takes;
# hence, these values only set the resolution, and their proportions set the size of the
# text with respect to the cells.
const _MATH_CELL_WIDTH  = 24
const _MATH_CELL_HEIGHT = 48
const _MATH_FONT_SIZE   = 40

# Expression to typeset: the LaTeX source, its color as `0xRRGGBB`, and the size of its
# font in pixels.
const _MathJob = Tuple{String, UInt32, Int}

# Color of the expressions drawn as images when the style has none, as `0xRRGGBB`. It is
# visible over dark and light backgrounds.
const _MATH_INK = 0x808080

# Engine that typesets expressions as image files, or `nothing` if none is loaded. It is a
# named tuple with the fields `id`, a text that identifies the engine and its version, and
# `typeset`, a function. It is set by the extension that is loaded with NodeJS_22_jll and
# resvg_jll.
const _MATH_ENGINE = Ref{Any}(nothing)

# Whether the engine failed in this session for a reason other than an invalid expression,
# such as a download that was not possible. In this case, it is not tried again.
const _MATH_ENGINE_FAILED = Ref(false)

# Directory with the images of the expressions. If it is `nothing`, the scratch space of
# the package is used.
const _MATH_CACHE_DIRECTORY = Ref{Union{Nothing, String}}(nothing)

# Key of the context cache with the expressions that must be typeset, which are collected
# while an element is rendered for the first time.
const _MATH_PENDING = :prettyterminals_math_pending

"""
    struct MathFormat <: _ElementOptions

Options of a [`Math`](@ref). Unset fields are taken from the theme.

    MathFormat(; kwargs...) -> MathFormat

# Keywords

- `render::Union{Nothing, Symbol}`: How the expression is shown:
    - `:auto`: as an image if possible, and as Unicode text otherwise;
    - `:image`: the same as `:auto`;
    - `:unicode`: always as Unicode text;
    - `:source`: the LaTeX source.

    Without Unicode support, the source is always shown.

    An image is possible if the output draws images with a protocol of the terminal, see
    [`RenderContext`](@ref), if **NodeJS_22_jll.jl** and **resvg_jll.jl** are loaded, if
    the expression is valid, and if the image fits in the available width.
    (**Default**: `nothing`)
- `scale::Union{Nothing, Real}`: Size of the font of the expression drawn as an image with
    respect to the text of the terminal: with `1`, a simple expression takes one line of
    the terminal, and with `2`, two lines. The image is as tall as what it shows; hence, a
    fraction takes more lines. It must be positive. The expression shown as text is not
    affected.
    (**Default**: `nothing`)
"""
@kwdef struct MathFormat <: _ElementOptions
    render::Union{Nothing, Symbol} = nothing
    scale::Union{Nothing, Real}    = nothing

    # == Constructors ======================================================================

    function MathFormat(render, scale)
        _check_symbol(:render, render, _MATH_RENDERS)

        if !isnothing(scale) && !(isfinite(scale) && scale > 0)
            throw(ArgumentError("The `scale` must be positive; got `$scale`."))
        end

        return new(render, scale)
    end
end

"""
    struct MathStyle <: _ElementOptions

Faces of a [`Math`](@ref). Unset fields are taken from the theme.

    MathStyle(; kwargs...) -> MathStyle

# Keywords

- `text::Union{Nothing, Face}`: Face of the expression. Its foreground color is also the
    color of the expression drawn as an image; without one, a gray is used.
    (**Default**: `nothing`)
"""
@kwdef struct MathStyle <: _ElementOptions
    text::Union{Nothing, Face} = nothing
end

default_element_theme(::Type{MathFormat}) = MathFormat(; render = :auto, scale = 2)

function default_element_theme(::Type{MathStyle})
    return MathStyle(; text = _face(; foreground = :cyan))
end

"""
    struct Math <: AbstractElement

Element that shows a mathematical expression written in LaTeX.

By default, the expression is converted to Unicode text: symbols become their characters,
subscripts and superscripts use the Unicode ones when they exist, and fractions are
written with `/`. The environments, such as the matrices and `cases`, are arranged in rows
and columns between delimiters as tall as their content.

If the terminal draws images and **NodeJS_22_jll.jl** and **resvg_jll.jl** are loaded, the
expression is typeset with MathJax and shown as an image instead. MathJax is downloaded
when it is used for the first time. The images are kept in a scratch space of the package,
identified by a checksum of the expression, of its color, and of the engine; hence, each
expression is typeset only once. A message is logged whenever expressions are typeset. See
[`clear_math_cache!`](@ref).

    Math(source::AbstractString; kwargs...) -> Math

Create the element for the LaTeX expression `source`, written without delimiters such as
`\$`.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The LaTeX source.                                              |
| `layout`  | Width `Fit()`; overflow `:wrap`.                               |
| `format`  | [`MathFormat`](@ref).                                          |
| `style`   | [`MathStyle`](@ref).                                           |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, MathFormat}`: Options. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::MathStyle`: Faces.
    (**Default**: `MathStyle()`)
- Any field of [`Layout`](@ref) or [`MathFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Math("\\int_0^\\infty e^{-x^2} dx = \\frac{\\sqrt{\\pi}}{2}")
Math("E = mc^2"; render = :source)
```
"""
struct Math <: AbstractElement
    content::String
    layout::Layout
    format::MathFormat
    style::MathStyle
end

function Math(
    source::AbstractString;
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, MathFormat} = nothing,
    style::MathStyle = MathStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(MathFormat, layout, format, kwargs)
    return Math(String(strip(source)), lowered_layout, lowered_format, style)
end

default_overflow(::Math) = :wrap

function measure_content(el::Math, ctx::RenderContext)
    return measure(_math__element(el, ctx, nothing), ctx)
end

function render_content(
    el::Math, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    return render(_math__element(el, ctx, width), ctx, width)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _math__element(el::Math, ctx::RenderContext, width::Union{Nothing, Int}) -> AbstractElement

Return the element that shows the expression `el` in the context `ctx`: an image, if it is
wanted and possible, or text. If `width` is not `nothing`, an image wider than that number
of columns is replaced by the text.
"""
function _math__element(el::Math, ctx::RenderContext, width::Union{Nothing, Int})
    fmt = themed_format(el, ctx)
    sty = themed_style(el, ctx)

    # Without Unicode, the only text that can be shown is the source.
    if fmt.render === :source || !ctx.unicode
        return TextBlock(_apply_face(el.content, sty.text))
    end

    if fmt.render in (:auto, :image) && ctx.graphics in (:kitty, :iterm2)
        image = _math__image(el, ctx, fmt, sty)

        if !isnothing(image)
            columns = (image.layout.width::Fixed).value
            (isnothing(width) || columns <= width) && return image
        end
    end

    text = _latex_to_unicode(el.content)

    # An expression with several lines, such as a matrix, is cut if it does not fit,
    # because wrapping its lines would destroy its arrangement.
    overflow = occursin('\n', text) ? :crop : :wrap

    return TextBlock(_apply_face(text, sty.text); overflow)
end

"""
    _math__image(el::Math, ctx::RenderContext, fmt::MathFormat, sty::MathStyle) -> Union{Nothing, Image}

Return the expression `el` typeset as an image with the scale of the resolved format `fmt`
and the color of the resolved style `sty`, or `nothing` if no engine is loaded, if the
expression is not valid, or if its image is not available yet.

The image is read from the cache. If it is not there, the expression is recorded in the
context `ctx` when expressions are being collected, see [`_render_lines`](@ref), and
`nothing` is returned; otherwise, it is typeset at once.
"""
function _math__image(el::Math, ctx::RenderContext, fmt::MathFormat, sty::MathStyle)
    engine = _MATH_ENGINE[]

    (isnothing(engine) || _MATH_ENGINE_FAILED[]) && return nothing
    haskey(ctx._cache, el) && return ctx._cache[el]::Union{Nothing, Image}

    ink   = something(_face_foreground(sty.text), UInt32(_MATH_INK))
    font  = max(round(Int, _MATH_FONT_SIZE * fmt.scale), 1)
    job   = (el.content, ink, font)
    bytes = _math__read_cache(job)

    if isnothing(bytes)
        pending = get(ctx._cache, _MATH_PENDING, nothing)

        if !isnothing(pending)
            push!(pending::Vector{_MathJob}, job)
            return nothing
        end

        _math__typeset([job])
        bytes = _math__read_cache(job)
    end

    # An empty file marks an expression that the engine could not typeset.
    image = if isnothing(bytes) || isempty(bytes)
        nothing
    else
        _, dimensions = _image__probe(bytes)
        columns       = max(cld(dimensions[2], _MATH_CELL_WIDTH), 1)

        Image(bytes; alt = _latex_to_unicode(el.content), width = Fixed(columns))
    end

    ctx._cache[el] = image

    return image
end

"""
    _math__cache_path(job::_MathJob) -> String

Return the path of the image of the `job`, which is a LaTeX expression, its color, and the
size of its font. The
name of the file is a checksum of the expression, of the color, of the size of the image,
and of the engine.
"""
function _math__cache_path(job::_MathJob)
    directory = something(_MATH_CACHE_DIRECTORY[], Some(nothing))
    isnothing(directory) && (directory = Scratch.@get_scratch!("math"))

    engine = _MATH_ENGINE[]
    id     = isnothing(engine) ? "" : engine.id::String

    key = string(
        id,
        '\n',
        job[3],
        ' ',
        _MATH_CELL_WIDTH,
        ' ',
        _MATH_CELL_HEIGHT,
        '\n',
        string(job[2]; base = 16),
        '\n',
        job[1],
    )

    return joinpath(directory, bytes2hex(SHA.sha256(key)) * ".png")
end

"""
    _math__read_cache(job::_MathJob) -> Union{Nothing, Vector{UInt8}}

Return the content of the image of the `job`, see [`_math__cache_path`](@ref), or `nothing`
if it is not in the cache. An empty content marks an expression that could not be typeset.
"""
function _math__read_cache(job::_MathJob)
    path = _math__cache_path(job)
    return isfile(path) ? read(path) : nothing
end

"""
    _math__typeset(jobs::Vector{_MathJob}) -> Nothing

Typeset the `jobs`, each a LaTeX expression, its color, and the size of its font, and store
their images in the cache. A message is logged before the engine is called. An expression
that is not valid is stored as an empty file, so that it is not tried again. If the engine
fails for another reason, a warning is logged and the engine is not used anymore in this
session.
"""
function _math__typeset(jobs::Vector{_MathJob})
    engine = _MATH_ENGINE[]
    jobs   = unique(jobs)

    (isnothing(engine) || isempty(jobs)) && return nothing

    n = length(jobs)
    @info "Typesetting $n equation$(n == 1 ? "" : "s")..."

    try
        # The engine typesets expressions with the same size of font at once.
        for font in unique(job[3] for job in jobs)
            group = filter(job -> job[3] == font, jobs)
            paths = String[_math__cache_path(job) for job in group]

            done = Base.invokelatest(
                engine.typeset,
                String[job[1] for job in group],
                UInt32[job[2] for job in group],
                paths,
                font,
                _MATH_CELL_WIDTH,
                _MATH_CELL_HEIGHT,
            )::Vector{Bool}

            for (path, ok) in zip(paths, done)
                ok || write(path, UInt8[])
            end
        end
    catch err
        err isa InterruptException && rethrow()

        _MATH_ENGINE_FAILED[] = true

        @warn "The equations could not be typeset; they are shown as text." exception = err
    end

    return nothing
end

"""
    clear_math_cache!() -> Nothing

Remove every image of the mathematical expressions that were typeset, see [`Math`](@ref).
The expressions are typeset again when they are shown.
"""
function clear_math_cache!()
    directory = something(_MATH_CACHE_DIRECTORY[], Some(nothing))
    isnothing(directory) && (directory = Scratch.@get_scratch!("math"))

    for file in readdir(directory; join = true)
        endswith(file, ".png") && rm(file; force = true)
    end

    return nothing
end
