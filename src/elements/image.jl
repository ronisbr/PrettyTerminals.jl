## Description #############################################################################
#
# Image element: a picture drawn with the graphics protocol of the terminal, with half
# blocks, or replaced by its alternative text.
#
## References ##############################################################################
#
# [1] Kitty terminal graphics protocol, section "Unicode placeholders".
#     https://sw.kovidgoyal.net/kitty/graphics-protocol/
#
# [2] iTerm2 inline images protocol.
#     https://iterm2.com/documentation-images.html
#
# [3] W3C. Portable Network Graphics (PNG) Specification (Third Edition).
#
############################################################################################

public Image, ImageFormat, ImageStyle

# Valid values of the format field `graphics`.
const _IMAGE_GRAPHICS = (:auto, _GRAPHICS...)

# Valid values of the format field `fit`.
const _IMAGE_FITS = (:contain, :natural, :stretch)

# Assumed size of a cell of the terminal [px].
const _IMAGE_CELL_WIDTH  = 8
const _IMAGE_CELL_HEIGHT = 16

# Function that decodes the bytes of an image file to a matrix of pixels, or `nothing` if
# no image package is loaded. It is set by the extension that is loaded with FileIO.
const _IMAGE_DECODER = Ref{Any}(nothing)

# Character that kitty replaces by a cell of an image [1].
const _KITTY_PLACEHOLDER = '\U10EEEE'

#! format: off
# Code points of the combining characters that encode the numbers of the rows and of the
# columns of the placeholders [1]. The entry `n + 1` encodes the number `n`.
const _KITTY_DIACRITICS = UInt32[
    0x00305, 0x0030d, 0x0030e, 0x00310, 0x00312, 0x0033d, 0x0033e, 0x0033f, 0x00346,
    0x0034a, 0x0034b, 0x0034c, 0x00350, 0x00351, 0x00352, 0x00357, 0x0035b, 0x00363,
    0x00364, 0x00365, 0x00366, 0x00367, 0x00368, 0x00369, 0x0036a, 0x0036b, 0x0036c,
    0x0036d, 0x0036e, 0x0036f, 0x00483, 0x00484, 0x00485, 0x00486, 0x00487, 0x00592,
    0x00593, 0x00594, 0x00595, 0x00597, 0x00598, 0x00599, 0x0059c, 0x0059d, 0x0059e,
    0x0059f, 0x005a0, 0x005a1, 0x005a8, 0x005a9, 0x005ab, 0x005ac, 0x005af, 0x005c4,
    0x00610, 0x00611, 0x00612, 0x00613, 0x00614, 0x00615, 0x00616, 0x00617, 0x00657,
    0x00658, 0x00659, 0x0065a, 0x0065b, 0x0065d, 0x0065e, 0x006d6, 0x006d7, 0x006d8,
    0x006d9, 0x006da, 0x006db, 0x006dc, 0x006df, 0x006e0, 0x006e1, 0x006e2, 0x006e4,
    0x006e7, 0x006e8, 0x006eb, 0x006ec, 0x00730, 0x00732, 0x00733, 0x00735, 0x00736,
    0x0073a, 0x0073d, 0x0073f, 0x00740, 0x00741, 0x00743, 0x00745, 0x00747, 0x00749,
    0x0074a, 0x007eb, 0x007ec, 0x007ed, 0x007ee, 0x007ef, 0x007f0, 0x007f1, 0x007f3,
    0x00816, 0x00817, 0x00818, 0x00819, 0x0081b, 0x0081c, 0x0081d, 0x0081e, 0x0081f,
    0x00820, 0x00821, 0x00822, 0x00823, 0x00825, 0x00826, 0x00827, 0x00829, 0x0082a,
    0x0082b, 0x0082c, 0x0082d, 0x00951, 0x00953, 0x00954, 0x00f82, 0x00f83, 0x00f86,
    0x00f87, 0x0135d, 0x0135e, 0x0135f, 0x017dd, 0x0193a, 0x01a17, 0x01a75, 0x01a76,
    0x01a77, 0x01a78, 0x01a79, 0x01a7a, 0x01a7b, 0x01a7c, 0x01b6b, 0x01b6d, 0x01b6e,
    0x01b6f, 0x01b70, 0x01b71, 0x01b72, 0x01b73, 0x01cd0, 0x01cd1, 0x01cd2, 0x01cda,
    0x01cdb, 0x01ce0, 0x01dc0, 0x01dc1, 0x01dc3, 0x01dc4, 0x01dc5, 0x01dc6, 0x01dc7,
    0x01dc8, 0x01dc9, 0x01dcb, 0x01dcc, 0x01dd1, 0x01dd2, 0x01dd3, 0x01dd4, 0x01dd5,
    0x01dd6, 0x01dd7, 0x01dd8, 0x01dd9, 0x01dda, 0x01ddb, 0x01ddc, 0x01ddd, 0x01dde,
    0x01ddf, 0x01de0, 0x01de1, 0x01de2, 0x01de3, 0x01de4, 0x01de5, 0x01de6, 0x01dfe,
    0x020d0, 0x020d1, 0x020d4, 0x020d5, 0x020d6, 0x020d7, 0x020db, 0x020dc, 0x020e1,
    0x020e7, 0x020e9, 0x020f0, 0x02cef, 0x02cf0, 0x02cf1, 0x02de0, 0x02de1, 0x02de2,
    0x02de3, 0x02de4, 0x02de5, 0x02de6, 0x02de7, 0x02de8, 0x02de9, 0x02dea, 0x02deb,
    0x02dec, 0x02ded, 0x02dee, 0x02def, 0x02df0, 0x02df1, 0x02df2, 0x02df3, 0x02df4,
    0x02df5, 0x02df6, 0x02df7, 0x02df8, 0x02df9, 0x02dfa, 0x02dfb, 0x02dfc, 0x02dfd,
    0x02dfe, 0x02dff, 0x0a66f, 0x0a67c, 0x0a67d, 0x0a6f0, 0x0a6f1, 0x0a8e0, 0x0a8e1,
    0x0a8e2, 0x0a8e3, 0x0a8e4, 0x0a8e5, 0x0a8e6, 0x0a8e7, 0x0a8e8, 0x0a8e9, 0x0a8ea,
    0x0a8eb, 0x0a8ec, 0x0a8ed, 0x0a8ee, 0x0a8ef, 0x0a8f0, 0x0a8f1, 0x0aab0, 0x0aab2,
    0x0aab3, 0x0aab7, 0x0aab8, 0x0aabe, 0x0aabf, 0x0aac1, 0x0fe20, 0x0fe21, 0x0fe22,
    0x0fe23, 0x0fe24, 0x0fe25, 0x0fe26, 0x10a0f, 0x10a38, 0x1d185, 0x1d186, 0x1d187,
    0x1d188, 0x1d189, 0x1d1aa, 0x1d1ab, 0x1d1ac, 0x1d1ad, 0x1d242, 0x1d243, 0x1d244,
]
#! format: on

"""
    struct ImageFormat

Options of an [`Image`](@ref). Unset fields are taken from the theme.

    ImageFormat(; kwargs...) -> ImageFormat

# Keywords

- `graphics::Union{Nothing, Symbol}`: How the image is drawn: `:auto`, `:kitty`, `:iterm2`,
    `:blocks`, or `:none`. `:auto` uses the value of the context, see
    [`RenderContext`](@ref). `:kitty` and `:iterm2` are used only if the context also
    draws images with a protocol of the terminal; otherwise, `:blocks` is used.
    (**Default**: `nothing`)
- `fit::Union{Nothing, Symbol}`: Size of the picture inside the region of the element:
    - `:contain`: as large as the region allows, keeping its proportions;
    - `:natural`: its own size, reduced only if it does not fit in the region;
    - `:stretch`: the whole region, without keeping its proportions. If the region has no
        definite height, it is the same as `:contain`.

    (**Default**: `nothing`)
- `border::Union{Nothing, Symbol}`: Border around the region: `:none`, `:rounded`,
    `:single`, `:double`, `:thick`, or `:ascii`. Without Unicode, every border is drawn as
    `:ascii`.
    (**Default**: `nothing`)
"""
@kwdef struct ImageFormat
    graphics::Union{Nothing, Symbol} = nothing
    fit::Union{Nothing, Symbol}      = nothing
    border::Union{Nothing, Symbol}   = nothing

    # == Constructors ======================================================================

    function ImageFormat(graphics, fit, border)
        _check_symbol(:graphics, graphics, _IMAGE_GRAPHICS)
        _check_symbol(:fit, fit, _IMAGE_FITS)
        _check_symbol(:border, border, _BORDER_SHAPES)

        return new(graphics, fit, border)
    end
end

"""
    struct ImageStyle

Faces of an [`Image`](@ref). Unset fields are taken from the theme.

    ImageStyle(; kwargs...) -> ImageStyle

# Keywords

- `alt::Union{Nothing, Face}`: Face of the alternative text, which is shown when the image
    cannot be drawn.
    (**Default**: `nothing`)
- `border::Union{Nothing, Face}`: Face of the border.
    (**Default**: `nothing`)
- `caption::Union{Nothing, Face}`: Face of the caption.
    (**Default**: `nothing`)
"""
@kwdef struct ImageStyle
    alt::Union{Nothing, Face}     = nothing
    border::Union{Nothing, Face}  = nothing
    caption::Union{Nothing, Face} = nothing
end

function default_element_theme(::Type{ImageFormat})
    return ImageFormat(; graphics = :auto, fit = :contain, border = :none)
end

function default_element_theme(::Type{ImageStyle})
    return ImageStyle(;
        alt     = _face(; foreground = :bright_black),
        border  = _face(; foreground = :bright_black),
        caption = _face(; foreground = :bright_black, slant = :italic),
    )
end

"""
    struct _ImageSource

Image shown by an [`Image`](@ref).

# Fields

- `bytes::Union{Nothing, Vector{UInt8}}`: Content of the image file, if the image comes
    from one.
- `kind::Symbol`: `:png`, `:jpeg`, `:gif`, or `:unknown` for a file; `:pixels` for a matrix
    of pixels; and `:missing` for a file that could not be read.
- `pixels::Union{Nothing, Matrix{UInt32}}`: Pixels as `0xTTRRGGBB`, where `TT` is the
    transparency, if the image comes from a matrix.
- `size::Tuple{Int, Int}`: Number of rows and of columns of pixels, which is `(0, 0)` if
    it is not known.
- `name::String`: Name of the file, which can be empty.
"""
struct _ImageSource
    bytes::Union{Nothing, Vector{UInt8}}
    kind::Symbol
    pixels::Union{Nothing, Matrix{UInt32}}
    size::Tuple{Int, Int}
    name::String
end

"""
    struct Image <: AbstractElement

Element that shows an image inside a region. The layout sets the size of the region, and
its fields `alignment` and `vertical_alignment` place the picture in it. The format field
`fit` sets the size of the picture inside the region, and `border` draws a border around
the region. A caption is shown under the picture, or in the bottom border if there is one.

The picture is drawn in one of four ways, selected by the format field `graphics` and by
the context:

- `:kitty`: the graphics protocol of kitty, with one placeholder character per cell;
- `:iterm2`: the inline images of iTerm2, also supported by WezTerm and VS Code;
- `:blocks`: half blocks with two colors, which gives two pixels per cell;
- `:none`: the alternative text, as `[image: <alt>]`.

The protocols of the terminals receive the file as it is. The half blocks need the
pixels; hence, for a file, they are available only if **FileIO.jl** and a package that
reads the format, such as **ImageIO.jl**, are loaded. An image that cannot be drawn,
including a file that does not exist, is replaced by its alternative text.

    Image(path::AbstractString; kwargs...) -> Image
    Image(bytes::AbstractVector{UInt8}; kwargs...) -> Image
    Image(pixels::AbstractMatrix{<:Integer}; kwargs...) -> Image

Create an image from the file in `path`, from the `bytes` of an image file, or from a
matrix of `pixels` given as `0xRRGGBB`, in which the first row is the top of the image.
With **ColorTypes.jl** loaded, a matrix of colors is also accepted.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The image.                                                     |
| `layout`  | Size of the region. Width `Fit()`: the natural size of the picture. |
| `format`  | [`ImageFormat`](@ref).                                         |
| `style`   | [`ImageStyle`](@ref).                                          |

The natural size of a file assumes cells of 8 × 16 pixels, and that of a matrix is one
column for each column of pixels. A region is never wider than the available width.

# Keywords

- `alt::Union{Nothing, AbstractString}`: Alternative text. If it is `nothing`, the name of
    the file is used, if any.
    (**Default**: `nothing`)
- `caption::Union{Nothing, AbstractString}`: Text shown under the picture, centered on it,
    or embedded in the bottom border if the region has one.
    (**Default**: `nothing`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, ImageFormat}`: Options. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::ImageStyle`: Faces.
    (**Default**: `ImageStyle()`)
- Any field of [`Layout`](@ref) or [`ImageFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Image("ground_track.png"; alt = "Ground track", width = Fixed(40))
Image("ground_track.png"; width = Fill(), fit = :natural, alignment = :c)
Image("ground_track.png"; border = :rounded, caption = "Ground track of the satellite")
Image([0xff0000 0x00ff00; 0x0000ff 0xffffff]; graphics = :blocks)
```
"""
struct Image <: AbstractElement
    content::_ImageSource
    layout::Layout
    format::ImageFormat
    style::ImageStyle
    alt::String
    caption::Union{Nothing, StyledLine}
end

function Image(path::AbstractString; kwargs...)
    name  = basename(path)
    bytes = isfile(path) ? read(path) : nothing
    return _image__create(_image__source(bytes, name); kwargs...)
end

function Image(bytes::AbstractVector{UInt8}; kwargs...)
    return _image__create(_image__source(Vector{UInt8}(bytes), ""); kwargs...)
end

function Image(pixels::AbstractMatrix{<:Integer}; kwargs...)
    # The upper byte is the transparency; hence, it is cleared.
    matrix = UInt32[UInt32(p) & 0x00ffffff for p in pixels]
    return _image__from_pixels(matrix; kwargs...)
end

default_overflow(::Image) = :wrap

function measure_content(el::Image, ctx::RenderContext)
    fmt     = themed_format(el, ctx)
    plan    = _image__plan(el, ctx)
    caption = isnothing(el.caption) ? 0 : textwidth(el.caption)

    if fmt.border !== :none
        # A bordered region should be wide enough to show its caption when it is not
        # limited.
        natural = max(_image__natural_columns(el, ctx, plan), caption + 4)
        return Measurement(3, natural + 2)
    end

    return Measurement(1, max(_image__natural_columns(el, ctx, plan), caption))
end

function render_content(
    el::Image, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt      = themed_format(el, ctx)
    sty      = themed_style(el, ctx)
    plan     = _image__plan(el, ctx)
    bordered = fmt.border !== :none && width >= 3

    # Space of the region that is left for the picture.
    inner_width = max(width - (bordered ? 2 : 0), 1)
    label       = nothing

    if !bordered && !isnothing(el.caption)
        text  = TextBlock(_apply_face(el.caption, sty.caption); alignment = :c)
        label = render(text, ctx, inner_width)
    end

    inner_height = nothing

    if !isnothing(height)
        used         = (bordered ? 2 : 0) + (isnothing(label) ? 0 : _block_height(label))
        inner_height = max(height - used, 1)
    end

    block = if plan.renderer === :none
        # The alternative text is wrapped if the region is too small for it.
        render(TextBlock(_apply_face(_image__alt(el), sty.alt)), ctx, inner_width)
    else
        natural = _image__natural_columns(el, ctx, plan)

        columns, rows = _image__cells(
            plan.size, natural, fmt.fit, inner_width, inner_height
        )

        if plan.renderer === :kitty
            _image__render_kitty(plan.bytes, columns, rows)
        elseif plan.renderer === :iterm2
            _image__render_iterm2(plan.bytes, columns, rows)
        else
            _image__render_blocks(plan.pixels, columns, rows)
        end
    end

    # The caption is centered under the picture.
    if !isnothing(label)
        span  = max(block.width, label.width)
        parts = RenderedBlock[_align_block(block, span, :c), _align_block(label, span, :c)]
        block = _vcat_blocks(parts, StyledLine[])
    end

    bordered || return block

    # The picture is placed inside the border here, because the generic renderer only
    # sees the bordered region.
    block = _align_block(block, inner_width, el.layout.alignment)

    if !isnothing(inner_height)
        block = _valign_block(block, inner_height, el.layout.vertical_alignment)
    end

    chars = _BORDERS[ctx.unicode ? fmt.border : :ascii]
    side  = _apply_face(string(chars.v), sty.border)
    mark  = _ellipsis(ctx)
    lines = StyledLine[]

    push!(
        lines,
        _concat(
            _apply_face(string(chars.tl), sty.border),
            _titled_line(nothing, inner_width, chars.h, :c, sty.border, nothing, mark),
            _apply_face(string(chars.tr), sty.border),
        ),
    )

    for l in block.lines
        push!(lines, _concat(side, l, side))
    end

    push!(
        lines,
        _concat(
            _apply_face(string(chars.bl), sty.border),
            _titled_line(
                el.caption, inner_width, chars.h, :c, sty.border, sty.caption, mark
            ),
            _apply_face(string(chars.br), sty.border),
        ),
    )

    return RenderedBlock(lines, inner_width + 2)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _image__create(source::_ImageSource; kwargs...) -> Image

Create an [`Image`](@ref) for the `source` from the keywords of its constructors.
"""
function _image__create(
    source::_ImageSource;
    alt::Union{Nothing, AbstractString} = nothing,
    caption::Union{Nothing, AbstractString} = nothing,
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, ImageFormat} = nothing,
    style::ImageStyle = ImageStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(ImageFormat, layout, format, kwargs)
    text = isnothing(alt) ? source.name : String(alt)

    label = (isnothing(caption) || isempty(caption)) ? nothing : _styled(caption)

    return Image(source, lowered_layout, lowered_format, style, text, label)
end

"""
    _image__from_pixels(pixels::Matrix{UInt32}; kwargs...) -> Image

Create an [`Image`](@ref) from the matrix of `pixels`, each of which is `0xTTRRGGBB`, where
`TT` is the transparency: 0 for an opaque pixel and 255 for an invisible one. The keywords
are those of the constructors of the element.
"""
function _image__from_pixels(pixels::Matrix{UInt32}; kwargs...)
    return _image__create(
        _ImageSource(nothing, :pixels, pixels, size(pixels), ""); kwargs...
    )
end

"""
    _image__source(bytes::Union{Nothing, Vector{UInt8}}, name::String) -> _ImageSource

Create the source of an image from the `bytes` of its file, which has the `name`. `nothing`
stands for a file that could not be read.
"""
function _image__source(bytes::Union{Nothing, Vector{UInt8}}, name::String)
    isnothing(bytes) && return _ImageSource(nothing, :missing, nothing, (0, 0), name)

    kind, dimensions = _image__probe(bytes)

    return _ImageSource(bytes, kind, nothing, dimensions, name)
end

"""
    _image__alt(el::Image) -> String

Return the line shown in place of the image `el` when it cannot be drawn.
"""
_image__alt(el::Image) = isempty(el.alt) ? "[image]" : "[image: $(el.alt)]"

"""
    _image__probe(bytes::Vector{UInt8}) -> Symbol, Tuple{Int, Int}

Return the kind of the image file with the `bytes` (`:png`, `:jpeg`, `:gif`, or
`:unknown`) and its size as the number of rows and columns of pixels, which is `(0, 0)` if
it cannot be read from the header.
"""
function _image__probe(bytes::Vector{UInt8})
    n = length(bytes)

    # PNG: the size is in the header chunk, which is the first one [3].
    if n >= 24 && view(bytes, 1:8) == _PNG_SIGNATURE
        width  = _image__be32(bytes, 17)
        height = _image__be32(bytes, 21)
        return :png, (height, width)
    end

    if n >= 10 && bytes[1:3] == b"GIF"
        width  = Int(bytes[7]) | Int(bytes[8]) << 8
        height = Int(bytes[9]) | Int(bytes[10]) << 8
        return :gif, (height, width)
    end

    # JPEG: the size is in the first start-of-frame segment.
    if n >= 4 && bytes[1] == 0xff && bytes[2] == 0xd8
        i = 3

        while i + 8 <= n
            if bytes[i] != 0xff
                i += 1
                continue
            end

            marker = bytes[i + 1]

            # Fill bytes and markers without a length.
            if marker == 0xff
                i += 1
                continue
            elseif marker == 0x01 || 0xd0 <= marker <= 0xd8
                i += 2
                continue
            end

            if 0xc0 <= marker <= 0xcf && marker ∉ (0xc4, 0xc8, 0xcc)
                height = Int(bytes[i + 5]) << 8 | Int(bytes[i + 6])
                width  = Int(bytes[i + 7]) << 8 | Int(bytes[i + 8])
                return :jpeg, (height, width)
            end

            i += 2 + (Int(bytes[i + 2]) << 8 | Int(bytes[i + 3]))
        end

        return :jpeg, (0, 0)
    end

    return :unknown, (0, 0)
end

"""
    _image__be32(bytes::Vector{UInt8}, i::Int) -> Int

Return the 32-bit big-endian unsigned integer that starts at the index `i` of `bytes`.
"""
function _image__be32(bytes::Vector{UInt8}, i::Int)
    return Int(bytes[i]) << 24 | Int(bytes[i + 1]) << 16 | Int(bytes[i + 2]) << 8 |
           Int(bytes[i + 3])
end

"""
    _image__pixels(el::Image, ctx::RenderContext) -> Union{Nothing, Matrix{UInt32}}

Return the pixels of the image `el`, each as `0xTTRRGGBB`, or `nothing` if they are not
available. A file is decoded only if an image package is loaded, and the result is cached
in the context `ctx`.
"""
function _image__pixels(el::Image, ctx::RenderContext)
    source = el.content

    isnothing(source.pixels) || return source.pixels
    isnothing(source.bytes) && return nothing

    decoder = _IMAGE_DECODER[]
    isnothing(decoder) && return nothing

    return get!(ctx._cache, source) do
        # A file that the image packages cannot read is not an error: the alternative text
        # is shown.
        try
            Base.invokelatest(
                decoder, source.bytes
            )::Union{Nothing, Matrix{UInt32}}
        catch
            nothing
        end
    end::Union{Nothing, Matrix{UInt32}}
end

"""
    _image__plan(el::Image, ctx::RenderContext) -> NamedTuple

Decide how the image `el` is drawn in the context `ctx`. Return a named tuple with the
`renderer` (`:kitty`, `:iterm2`, `:blocks`, or `:none`), the `bytes` of the file to send to
the terminal, the `pixels` for the half blocks, and the `size` of the image as its number
of rows and of columns of pixels. The bytes and the pixels are `nothing` when the renderer
does not use them.
"""
function _image__plan(el::Image, ctx::RenderContext)
    none   = (; renderer = :none, bytes = nothing, pixels = nothing, size = (0, 0))
    source = el.content

    ctx.graphics === :none && return none
    source.kind === :missing && return none

    fmt      = themed_format(el, ctx)
    renderer = fmt.graphics === :auto ? ctx.graphics : fmt.graphics

    renderer === :none && return none

    # An image asks for a protocol of the terminal in vain if the output is not a terminal
    # that has one.
    if renderer in (:kitty, :iterm2) && ctx.graphics ∉ (:kitty, :iterm2)
        renderer = :blocks
    end

    # A file with a header that we cannot read has its size taken from its pixels.
    dimensions = source.size

    if any(==(0), dimensions)
        pixels = _image__pixels(el, ctx)
        isnothing(pixels) && return none

        dimensions = size(pixels)
        any(==(0), dimensions) && return none
    end

    return (; _image__select(el, ctx, renderer)..., size = dimensions)
end

"""
    _image__select(el::Image, ctx::RenderContext, renderer::Symbol) -> NamedTuple

Decide how the image `el`, which has a known size, is drawn in the context `ctx` when the
`renderer` is wanted. If the image cannot be sent to the terminal, the half blocks are
tried; if its pixels are not available, the alternative text is shown.
"""
function _image__select(el::Image, ctx::RenderContext, renderer::Symbol)
    source = el.content

    if renderer in (:kitty, :iterm2)
        # kitty reads only PNG files, whereas iTerm2 reads every usual format.
        direct =
            renderer === :kitty ? source.kind === :png : source.kind in (:png, :jpeg, :gif)

        direct && return (; renderer, bytes = source.bytes, pixels = nothing)

        pixels = _image__pixels(el, ctx)

        if !isnothing(pixels)
            return (; renderer, bytes = _image__encode_png(pixels), pixels = nothing)
        end
    end

    if ctx.unicode
        pixels = _image__pixels(el, ctx)
        isnothing(pixels) || return (; renderer = :blocks, bytes = nothing, pixels)
    end

    return (; renderer = :none, bytes = nothing, pixels = nothing)
end

"""
    _image__natural_columns(el::Image, ctx::RenderContext, plan::NamedTuple) -> Int

Return the number of columns of the image `el` at its natural size, given how it is drawn
according to `plan`, see [`_image__plan`](@ref). For an image that is replaced by its
alternative text, it is the width of that text.
"""
function _image__natural_columns(el::Image, ctx::RenderContext, plan::NamedTuple)
    plan.renderer === :none && return measure(TextBlock(_image__alt(el)), ctx).maximum

    # A matrix of pixels has one pixel per half block, whereas the size of a file is
    # divided by the assumed size of a cell.
    width = plan.size[2]

    return max(el.content.kind === :pixels ? width : cld(width, _IMAGE_CELL_WIDTH), 1)
end

"""
    _image__cells(dimensions::Tuple{Int, Int}, natural::Int, fit::Symbol, width::Int, height::Union{Nothing, Int}) -> Int, Int

Return the number of columns and rows of cells of a picture with the `dimensions` (rows
and columns of pixels) and `natural` columns at its own size, drawn according to `fit` in
a region with `width` columns and `height` rows. If `height` is `nothing`, the region is
as tall as needed. A cell is assumed to be twice as tall as it is wide.
"""
function _image__cells(
    dimensions::Tuple{Int, Int},
    natural::Int,
    fit::Symbol,
    width::Int,
    height::Union{Nothing, Int},
)
    ratio   = dimensions[1] / dimensions[2]
    columns = fit === :natural ? clamp(natural, 1, max(width, 1)) : max(width, 1)
    rows    = max(round(Int, columns * ratio / 2), 1)

    isnothing(height) && return columns, rows

    # The whole region is used without keeping the proportions.
    fit === :stretch && return columns, max(height, 1)

    if rows > max(height, 1)
        rows    = max(height, 1)
        columns = clamp(round(Int, 2 * rows / ratio), 1, columns)
    end

    return columns, rows
end

# == Half Blocks ===========================================================================

"""
    _image__render_blocks(pixels::Matrix{UInt32}, columns::Int, rows::Int) -> RenderedBlock

Draw the `pixels` in `columns` × `rows` cells with half blocks: the upper pixel of a cell
is the foreground color and the lower one is the background color. Transparent pixels are
not colored.
"""
function _image__render_blocks(pixels::Matrix{UInt32}, columns::Int, rows::Int)
    scaled = _image__resize(pixels, 2 * rows, columns)
    lines  = StyledLine[]

    # Character, foreground color, and background color of each cell of a line.
    Tcell = Tuple{Char, Union{Nothing, UInt32}, Union{Nothing, UInt32}}
    cells = Vector{Tcell}(undef, columns)

    for r in 1:rows
        for c in 1:columns
            top    = scaled[2r - 1, c]
            bottom = scaled[2r, c]

            top_visible    = (top >> 24) < 0x80
            bottom_visible = (bottom >> 24) < 0x80

            cells[c] = if top_visible && bottom_visible
                ('▀', top & 0x00ffffff, bottom & 0x00ffffff)
            elseif top_visible
                ('▀', top & 0x00ffffff, nothing)
            elseif bottom_visible
                ('▄', bottom & 0x00ffffff, nothing)
            else
                (' ', nothing, nothing)
            end
        end

        push!(lines, _colored_cells(cells))
    end

    return RenderedBlock(lines, columns, Val(:trusted))
end

"""
    _image__resize(pixels::Matrix{UInt32}, rows::Int, columns::Int) -> Matrix{UInt32}

Resample the `pixels` to a matrix with `rows` × `columns` pixels. Each new pixel is the
mean of the pixels that it covers, weighted by their opacity.
"""
function _image__resize(pixels::Matrix{UInt32}, rows::Int, columns::Int)
    height, width = size(pixels)
    output = Matrix{UInt32}(undef, rows, columns)

    for c in 1:columns
        c₀ = fld((c - 1) * width, columns) + 1
        c₁ = max(cld(c * width, columns), c₀)

        for r in 1:rows
            r₀ = fld((r - 1) * height, rows) + 1
            r₁ = max(cld(r * height, rows), r₀)

            red = green = blue = opacity = 0

            for j in c₀:c₁, i in r₀:r₁
                p = pixels[i, j]
                a = 255 - Int(p >> 24)

                red     += a * Int((p >> 16) & 0xff)
                green   += a * Int((p >> 8) & 0xff)
                blue    += a * Int(p & 0xff)
                opacity += a
            end

            if opacity == 0
                output[r, c] = 0xff000000
                continue
            end

            n = (c₁ - c₀ + 1) * (r₁ - r₀ + 1)
            t = 255 - round(Int, opacity / n)

            output[r, c] =
                UInt32(t) << 24 | UInt32(round(Int, red / opacity)) << 16 |
                UInt32(round(Int, green / opacity)) << 8 |
                UInt32(round(Int, blue / opacity))
        end
    end

    return output
end

# == kitty =================================================================================

"""
    _image__render_kitty(bytes::Vector{UInt8}, columns::Int, rows::Int) -> RenderedBlock

Draw the PNG file with the `bytes` in `columns` × `rows` cells with the graphics protocol
of kitty [1]. The image is sent in the first line, and every cell has a placeholder
character whose foreground color is the identifier of the image.
"""
function _image__render_kitty(bytes::Vector{UInt8}, columns::Int, rows::Int)
    limit   = length(_KITTY_DIACRITICS)
    columns = min(columns, limit)
    rows    = min(rows, limit)

    # The identifier depends on the image and on its size in cells, because the placement
    # that it names has that size. It must not be 0.
    id = (_image__crc32(bytes) ⊻ UInt32(columns << 12) ⊻ UInt32(rows)) & 0x00ffffff
    id = max(id, 0x00000001)

    color = string(
        "\e[38;2;", (id >> 16) & 0xff, ";", (id >> 8) & 0xff, ";", id & 0xff, "m"
    )

    # The image is sent in chunks of at most 4096 characters. Answers of the terminal are
    # suppressed with `q = 2`.
    data  = Base64.base64encode(bytes)
    send  = IOBuffer()
    first = true
    i     = 1

    while i <= ncodeunits(data)
        j    = min(i + 4095, ncodeunits(data))
        more = j < ncodeunits(data) ? 1 : 0

        if first
            print(send, "\e_Ga=T,U=1,q=2,f=100,i=", id, ",c=", columns, ",r=", rows)
            print(send, ",m=", more, ";")
            first = false
        else
            print(send, "\e_Gm=", more, ";")
        end

        print(send, SubString(data, i, j), "\e\\")
        i = j + 1
    end

    transmission = String(take!(send))
    lines        = StyledLine[]

    for r in 1:rows
        row = IOBuffer()

        for c in 1:columns
            print(
                row,
                _KITTY_PLACEHOLDER,
                Char(_KITTY_DIACRITICS[r]),
                Char(_KITTY_DIACRITICS[c]),
            )
        end

        before = r == 1 ? transmission * color : color

        push!(lines, _attach_escape(String(take!(row)), before, "\e[39m"))
    end

    return RenderedBlock(lines, columns, Val(:trusted))
end

# == iTerm2 ================================================================================

"""
    _image__render_iterm2(bytes::Vector{UInt8}, columns::Int, rows::Int) -> RenderedBlock

Draw the image file with the `bytes` in `columns` × `rows` cells with the inline images of
iTerm2 [2]. The block is blank, and the image is sent in its last line: at that point every
line of the block is on the screen; hence, the image is drawn from the first one without
scrolling, and the cells of the last line are skipped instead of written.
"""
function _image__render_iterm2(bytes::Vector{UInt8}, columns::Int, rows::Int)
    send = IOBuffer()

    # The cursor is saved, moved to the first line of the block, and restored afterward.
    print(send, "\e7")
    rows > 1 && print(send, "\e[", rows - 1, "A")
    print(send, "\e]1337;File=inline=1;size=", length(bytes), ";width=", columns)
    print(send, ";height=", rows, ";preserveAspectRatio=1;doNotMoveCursor=1:")
    print(send, Base64.base64encode(bytes), "\a\e8")

    blank = _styled(_spaces(columns))
    lines = StyledLine[blank for _ in 1:(rows - 1)]

    push!(lines, _attach_escape(_spaces(columns), String(take!(send)), ""; skip = true))

    return RenderedBlock(lines, columns, Val(:trusted))
end

# == PNG ===================================================================================

# First bytes of every PNG file [3].
const _PNG_SIGNATURE = UInt8[0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]

# Table of the cyclic redundancy check of the PNG files [3].
const _CRC32_TABLE = let table = Vector{UInt32}(undef, 256)
    for n in 0:255
        c = UInt32(n)

        for _ in 1:8
            c = (c & 1) == 1 ? (0xedb88320 ⊻ (c >> 1)) : (c >> 1)
        end

        table[n + 1] = c
    end

    table
end

"""
    _image__crc32(bytes::AbstractVector{UInt8}) -> UInt32

Return the cyclic redundancy check of the `bytes` used by the PNG files [3].
"""
function _image__crc32(bytes::AbstractVector{UInt8})
    c = 0xffffffff

    for b in bytes
        c = _CRC32_TABLE[((c ⊻ b) & 0xff) + 1] ⊻ (c >> 8)
    end

    return c ⊻ 0xffffffff
end

"""
    _image__encode_png(pixels::Matrix{UInt32}) -> Vector{UInt8}

Encode the `pixels`, each given as `0xTTRRGGBB`, as a PNG file with 8 bits per channel and
transparency [3]. The data is stored without compression.
"""
function _image__encode_png(pixels::Matrix{UInt32})
    height, width = size(pixels)

    # Every scanline starts with the type of its filter, which is none.
    raw = Vector{UInt8}(undef, height * (4 * width + 1))
    k   = 0

    for i in 1:height
        raw[k += 1] = 0x00

        for j in 1:width
            p = pixels[i, j]

            raw[k += 1] = (p >> 16) % UInt8
            raw[k += 1] = (p >> 8) % UInt8
            raw[k += 1] = p % UInt8
            raw[k += 1] = 0xff - (p >> 24) % UInt8
        end
    end

    # The zlib stream has stored blocks of at most 65535 bytes and ends with the Adler-32
    # checksum of the data.
    data = IOBuffer()
    write(data, 0x78, 0x01)

    n = length(raw)
    i = 1

    while true
        j = min(i + 65534, n)

        write(data, j == n ? 0x01 : 0x00)
        write(data, htol(UInt16(j - i + 1)), htol(~UInt16(j - i + 1)))
        write(data, view(raw, i:j))

        j == n && break
        i = j + 1
    end

    a = UInt32(1)
    b = UInt32(0)

    for byte in raw
        a = (a + byte) % 0x0000fff1
        b = (b + a) % 0x0000fff1
    end

    write(data, hton(b << 16 | a))

    header = IOBuffer()
    write(header, hton(UInt32(width)), hton(UInt32(height)))
    write(header, 0x08, 0x06, 0x00, 0x00, 0x00)

    file = IOBuffer()
    write(file, _PNG_SIGNATURE)

    _image__write_chunk(file, "IHDR", take!(header))
    _image__write_chunk(file, "IDAT", take!(data))
    _image__write_chunk(file, "IEND", UInt8[])

    return take!(file)
end

"""
    _image__write_chunk(io::IO, kind::String, data::Vector{UInt8}) -> Nothing

Write to `io` the chunk of a PNG file with the type `kind` and the `data` [3].
"""
function _image__write_chunk(io::IO, kind::String, data::Vector{UInt8})
    body = vcat(codeunits(kind), data)

    write(io, hton(UInt32(length(data))))
    write(io, body)
    write(io, hton(_image__crc32(body)))

    return nothing
end
