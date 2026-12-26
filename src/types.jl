## Description #############################################################################
#
# Core types: elements, sizes, insets, layout, measurements, and rendered blocks.
#
############################################################################################

public AbstractElement, AbstractSize, Fixed, Fit, Fill, Fraction, Insets, Layout
public Measurement, RenderedBlock, content, layout, format, style

############################################################################################
#                                         Elements                                         #
############################################################################################

"""
    abstract type AbstractElement

Supertype of everything that can be shown by [`pretty_terminal`](@ref).

# Implementation

A concrete element is an immutable structure with the four reserved fields `content` (what
is shown), `layout` (a [`Layout`](@ref) with the geometry), `format` (shapes and
characters, or `nothing`), and `style` (faces, or `nothing`). It must implement
[`measure_content`](@ref) and [`render_content`](@ref); sizing, padding, margin, alignment,
and overflow are then applied by the generic [`measure`](@ref) and [`render`](@ref).
"""
abstract type AbstractElement end

"""
    content(el::AbstractElement) -> Any

Return what the element `el` shows.
"""
content(el::AbstractElement) = el.content

"""
    layout(el::AbstractElement) -> Layout

Return the geometry of the element `el`.
"""
layout(el::AbstractElement) = el.layout

"""
    format(el::AbstractElement) -> Any

Return the object with the shapes and characters of the element `el`, or `nothing` if the
element has none.
"""
format(el::AbstractElement) = el.format

"""
    style(el::AbstractElement) -> Any

Return the object with the faces of the element `el`, or `nothing` if the element has none.
"""
style(el::AbstractElement) = el.style

"""
    abstract type _ElementOptions

Supertype of the format and style types of the elements, whose fields are all `nothing`
unless they are set.
"""
abstract type _ElementOptions end

############################################################################################
#                                          Sizes                                           #
############################################################################################

"""
    abstract type AbstractSize

Supertype of the sizes accepted by the `width` and `height` fields of [`Layout`](@ref):
[`Fixed`](@ref), [`Fit`](@ref), [`Fill`](@ref), and [`Fraction`](@ref).
"""
abstract type AbstractSize end

"""
    struct Fixed <: AbstractSize

Size of exactly `value` cells. The value cannot be negative.

# Fields

- `value::Int`: Number of cells.
"""
struct Fixed <: AbstractSize
    value::Int

    # == Constructors ======================================================================

    function Fixed(value::Integer)
        value < 0 && throw(ArgumentError("The fixed size must not be negative."))
        return new(value)
    end
end

"""
    struct Fit <: AbstractSize

Size that shrinks to the content.
"""
struct Fit <: AbstractSize end

"""
    struct Fill <: AbstractSize

Size that takes a share of the leftover space proportional to `weight`, which must be
positive. `Fill()` is the same as `Fill(1)`.

# Fields

- `weight::Int`: Weight used when sharing the leftover space.
"""
struct Fill <: AbstractSize
    weight::Int

    # == Constructors ======================================================================

    function Fill(weight::Integer = 1)
        weight < 1 && throw(ArgumentError("The fill weight must be greater than 0."))
        return new(weight)
    end
end

"""
    struct Fraction <: AbstractSize

Size equal to the fraction `value` of the inner size of the parent. The value must be in
the interval (0, 1]. Non-rational real numbers are converted with `rationalize`.

# Fields

- `value::Rational{Int}`: Fraction of the parent size.
"""
struct Fraction <: AbstractSize
    value::Rational{Int}

    # == Constructors ======================================================================

    function Fraction(value::Real)
        r =
            value isa Union{Integer, Rational} ? Rational{Int}(value) :
            rationalize(Int, value)
        (0 < r <= 1) || throw(ArgumentError("The fraction must be in the interval (0, 1]."))
        return new(r)
    end
end

############################################################################################
#                                          Insets                                          #
############################################################################################

"""
    struct Insets

Space, in cells, on the four sides of a box. It is used for the padding and the margin of a
[`Layout`](@ref). Wherever insets are accepted, a named tuple with any of the keys `top`,
`right`, `bottom`, and `left` can be passed instead; missing sides are 0.

    Insets(; kwargs...) -> Insets

# Keywords

- `top::Int`: Lines above.
    (**Default**: 0)
- `right::Int`: Columns to the right.
    (**Default**: 0)
- `bottom::Int`: Lines below.
    (**Default**: 0)
- `left::Int`: Columns to the left.
    (**Default**: 0)
"""
struct Insets
    top::Int
    right::Int
    bottom::Int
    left::Int

    # == Constructors ======================================================================

    function Insets(;
        top::Integer = 0, right::Integer = 0, bottom::Integer = 0, left::Integer = 0
    )
        any(<(0), (top, right, bottom, left)) &&
            throw(ArgumentError("The insets must not be negative."))
        return new(top, right, bottom, left)
    end
end

"""
    _insets(x::Union{Insets, NamedTuple}) -> Insets

Convert `x` to [`Insets`](@ref). A named tuple may contain any of the keys `top`, `right`,
`bottom`, and `left`. Any other input is rejected.
"""
_insets(x::Insets) = x

Base.@nospecializeinfer function _insets(@nospecialize(x::NamedTuple))
    _check_keys("insets", x, (:top, :right, :bottom, :left))

    return Insets(;
        top    = _checked(Integer, :top, _field(x, :top)),
        right  = _checked(Integer, :right, _field(x, :right)),
        bottom = _checked(Integer, :bottom, _field(x, :bottom)),
        left   = _checked(Integer, :left, _field(x, :left)),
    )
end

function _insets(@nospecialize(x))
    return throw(
        ArgumentError(
            "Insets must be given as a named tuple with any of the keys `top`, `right`, " *
            "`bottom`, and `left`, e.g. `(; left = 1, right = 1)`, or as an `Insets` " *
            "object.",
        ),
    )
end

############################################################################################
#                                          Layout                                          #
############################################################################################

"""
    struct Layout

Geometry of an element. It is the same type for every element and never contains shapes or
colors.

    Layout(; kwargs...) -> Layout

The width and the height refer to the box of the element: padding included and margin
excluded. Hence, `width = Fixed(40)` occupies exactly 40 columns plus the margin.

# Keywords

- `width::Union{Nothing, AbstractSize}`: Box width. `nothing` selects the element default.
    (**Default**: `nothing`)
- `height::Union{Nothing, AbstractSize}`: Box height. `nothing` selects the element
    default, usually `Fit()`.
    (**Default**: `nothing`)
- `min_width::Int`: Minimum box width.
    (**Default**: 0)
- `max_width::Int`: Maximum box width.
    (**Default**: `typemax(Int)`)
- `min_height::Int`: Minimum box height.
    (**Default**: 0)
- `max_height::Int`: Maximum box height.
    (**Default**: `typemax(Int)`)
- `padding::Union{Insets, NamedTuple}`: Space between the box and the content.
    (**Default**: `Insets()`)
- `margin::Union{Insets, NamedTuple}`: Space outside the box.
    (**Default**: `Insets()`)
- `alignment::Symbol`: Horizontal position of the content inside the box: `:l`, `:c`, or
    `:r`.
    (**Default**: `:l`)
- `vertical_alignment::Symbol`: Vertical position of the content inside the box: `:t`,
    `:m`, or `:b`.
    (**Default**: `:t`)
- `gap::Union{Int, NamedTuple}`: Space between the children of a container: a named tuple
    with any of the keys `rows` (blank lines between rows) and `columns` (blank columns
    between columns), where missing keys are 0, or an integer that sets both.
    (**Default**: 0)
- `overflow::Union{Nothing, Symbol}`: What to do with content larger than the box: `:wrap`,
    `:crop`, or `:ellipsis`. `nothing` selects the element default.
    (**Default**: `nothing`)

# Extended help

## Throws

- `ArgumentError`: If a symbol is not valid, a limit is negative, or a minimum is larger
    than the corresponding maximum.

## Examples

```julia
Layout(; width = Fixed(40), padding = (; left = 1, right = 1), alignment = :c)
```
"""
@kwdef struct Layout
    width::Union{Nothing, AbstractSize}       = nothing
    height::Union{Nothing, AbstractSize}      = nothing
    min_width::Int                            = 0
    max_width::Int                            = typemax(Int)
    min_height::Int                           = 0
    max_height::Int                           = typemax(Int)
    padding::Insets                           = Insets()
    margin::Insets                            = Insets()
    alignment::Symbol                         = :l
    vertical_alignment::Symbol                = :t
    gap::@NamedTuple{rows::Int, columns::Int} = (; rows = 0, columns = 0)
    overflow::Union{Nothing, Symbol}          = nothing

    # == Constructors ======================================================================

    # NOTE: `@nospecialize` compiles this constructor only once, and not for each
    # combination of keywords.
    function Layout(
        @nospecialize(width),
        @nospecialize(height),
        @nospecialize(min_width),
        @nospecialize(max_width),
        @nospecialize(min_height),
        @nospecialize(max_height),
        @nospecialize(padding),
        @nospecialize(margin),
        @nospecialize(alignment),
        @nospecialize(vertical_alignment),
        @nospecialize(gap),
        @nospecialize(overflow),
    )
        w = _checked(Union{Nothing, AbstractSize}, :width, width)
        h = _checked(Union{Nothing, AbstractSize}, :height, height)
        min_w = _checked(Integer, :min_width, min_width)
        max_w = _checked(Integer, :max_width, max_width)
        min_h = _checked(Integer, :min_height, min_height)
        max_h = _checked(Integer, :max_height, max_height)
        halig = _checked(Symbol, :alignment, alignment)
        valig = _checked(Symbol, :vertical_alignment, vertical_alignment)
        over = _checked(Union{Nothing, Symbol}, :overflow, overflow)

        _check_symbol(:alignment, halig, _HORIZONTAL_ALIGNMENTS)
        _check_symbol(:vertical_alignment, valig, _VERTICAL_ALIGNMENTS)
        _check_symbol(:overflow, over, _OVERFLOWS)

        (min_w < 0 || min_h < 0) &&
            throw(ArgumentError("The minimum width and height must not be negative."))
        min_w > max_w &&
            throw(ArgumentError("`min_width` must not be greater than `max_width`."))
        min_h > max_h &&
            throw(ArgumentError("`min_height` must not be greater than `max_height`."))

        return new(
            w,
            h,
            min_w,
            max_w,
            min_h,
            max_h,
            padding isa Insets ? padding : _insets(padding)::Insets,
            margin isa Insets ? margin : _insets(margin)::Insets,
            halig,
            valig,
            _gap(gap)::@NamedTuple{rows::Int, columns::Int},
            over,
        )
    end
end

"""
    _gap(x::Union{Integer, NamedTuple}) -> @NamedTuple{rows::Int, columns::Int}

Convert `x` to the gap of a layout. An integer sets both directions; a named tuple may
contain any of the keys `rows` and `columns`. Any other input is rejected, as are negative
values.
"""
function _gap(x::@NamedTuple{rows::Int, columns::Int})
    min(x.rows, x.columns) < 0 && throw(ArgumentError("The gap must not be negative."))
    return x
end

_gap(x::Integer) = _gap((; rows = Int(x), columns = Int(x)))

Base.@nospecializeinfer function _gap(@nospecialize(x::NamedTuple))
    _check_keys("the gap", x, (:rows, :columns))

    rows    = Int(_field(x, :rows))::Int
    columns = Int(_field(x, :columns))::Int

    return _gap((; rows, columns))
end

function _gap(@nospecialize(x))
    return throw(
        ArgumentError(
            "The gap must be an integer or a named tuple with any of the keys `rows` " *
            "and `columns`, e.g. `(; rows = 0, columns = 2)`.",
        ),
    )
end

"""
    _row_gap(layout::Layout) -> Int

Return the number of blank lines between the rows of a container with the `layout`.
"""
_row_gap(layout::Layout) = layout.gap.rows

"""
    _column_gap(layout::Layout) -> Int

Return the number of blank columns between the columns of a container with the `layout`.
"""
_column_gap(layout::Layout) = layout.gap.columns

############################################################################################
#                                      Pipeline Types                                      #
############################################################################################

"""
    struct Measurement

Range of widths, in cells, in which something can be rendered.

# Fields

- `minimum::Int`: Narrowest width that still renders correctly.
- `maximum::Int`: Width needed to render with no wrapping or cropping.
"""
struct Measurement
    minimum::Int
    maximum::Int

    # == Constructors ======================================================================

    function Measurement(minimum::Integer, maximum::Integer)
        lo = max(minimum, 0)
        return new(lo, max(maximum, lo))
    end
end

"""
    struct RenderedBlock

Rectangle of styled text produced by rendering an element. Every line has a display width
exactly equal to `width`; the constructor pads shorter lines with spaces and crops longer
ones, so the invariant always holds.

# Fields

- `lines::Vector{AnnotatedString{String}}`: Lines of the block.
- `width::Int`: Display width of every line.
"""
struct RenderedBlock
    lines::Vector{StyledLine}
    width::Int

    # == Constructors ======================================================================

    function RenderedBlock(lines::AbstractVector, width::Integer)
        width = max(width, 0)
        fitted = StyledLine[_fit(_styled(l), width, :l) for l in lines]
        return new(fitted, width)
    end

    # Internal constructor for lines already known to have the right width.
    RenderedBlock(lines::Vector{StyledLine}, width::Int, ::Val{:trusted}) =
        new(lines, width)
end

"""
    RenderedBlock(lines::AbstractVector) -> RenderedBlock

Create a block as wide as the widest of the `lines`.
"""
function RenderedBlock(lines::AbstractVector)
    return RenderedBlock(lines, maximum(textwidth, lines; init = 0))
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

# Valid values of the enumerations used by `Layout`.
const _HORIZONTAL_ALIGNMENTS = (:l, :c, :r)
const _VERTICAL_ALIGNMENTS   = (:t, :m, :b)
const _OVERFLOWS             = (:wrap, :crop, :ellipsis)

"""
    _checked(::Type{T}, name::Symbol, value) where {T} -> T

Return the `value` of the keyword `name`, or throw a `TypeError` if it is not of type `T`.
Integers are returned as `Int`.
"""
@inline function _checked(::Type{T}, name::Symbol, @nospecialize(value)) where {T}
    value isa T || throw(TypeError(Symbol("keyword argument"), name, T, value))
    return value
end

@inline function _checked(::Type{Integer}, name::Symbol, @nospecialize(value))
    value isa Int && return value
    value isa Integer && return Int(value)::Int
    return throw(TypeError(Symbol("keyword argument"), name, Integer, value))
end

"""
    _check_keys(name::String, x::NamedTuple, valid::Tuple{Vararg{Symbol}}) -> Nothing

Throw an `ArgumentError` if the named tuple `x`, which sets what is called `name`, has a key
that is not in `valid`.
"""
function _check_keys(
    name::String, @nospecialize(x::NamedTuple), valid::Tuple{Vararg{Symbol}}
)
    invalid = Symbol[]

    for i in 1:nfields(x)
        key = fieldname(typeof(x), i)
        key in valid || push!(invalid, key)
    end

    isempty(invalid) && return nothing

    return throw(
        ArgumentError(
            "Invalid keys $invalid for $name. The valid keys are: $(join(valid, ", "))."
        ),
    )
end

"""
    _field(x::NamedTuple, name::Symbol) -> Any

Return the field `name` of `x`, or 0 if it does not have one.
"""
_field(@nospecialize(x::NamedTuple), name::Symbol) =
    isdefined(x, name) ? getfield(x, name) : 0

"""
    _check_symbol(name::Symbol, value::Union{Nothing, Symbol}, valid) -> Nothing

Throw an `ArgumentError` listing the `valid` values if `value` is a symbol that is not one
of them. `nothing` is always accepted because it means "not set". `name` identifies the
option in the message.
"""
function _check_symbol(name::Symbol, value::Union{Nothing, Symbol}, valid)
    (isnothing(value) || value in valid) && return nothing

    return throw(
        ArgumentError(
            "Invalid value `:$value` for `$name`. The valid values are: " *
            join((":$v" for v in valid), ", ") *
            ".",
        ),
    )
end
