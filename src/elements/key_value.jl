## Description #############################################################################
#
# Key-value element: pairs with the keys aligned in a column.
#
############################################################################################

public KeyValue, KeyValueFormat, KeyValueStyle

"""
    struct KeyValueFormat

Shapes of a [`KeyValue`](@ref). Unset fields are taken from the theme.

    KeyValueFormat(; kwargs...) -> KeyValueFormat

# Keywords

- `separator::Union{Nothing, String}`: Text written right after each key.
    (**Default**: `nothing`)
- `key_alignment::Union{Nothing, Symbol}`: Alignment of the keys in their column: `:l` or
    `:r`.
    (**Default**: `nothing`)
"""
@kwdef struct KeyValueFormat
    separator::Union{Nothing, String}     = nothing
    key_alignment::Union{Nothing, Symbol} = nothing

    # == Constructors ======================================================================

    function KeyValueFormat(separator, key_alignment)
        _check_symbol(:key_alignment, key_alignment, (:l, :r))
        return new(isnothing(separator) ? nothing : String(separator), key_alignment)
    end
end

"""
    struct KeyValueStyle

Faces of a [`KeyValue`](@ref). Unset fields are taken from the theme.

    KeyValueStyle(; kwargs...) -> KeyValueStyle

# Keywords

- `key::Union{Nothing, Face}`: Face of the keys.
    (**Default**: `nothing`)
- `separator::Union{Nothing, Face}`: Face of the separators.
    (**Default**: `nothing`)
- `value::Union{Nothing, Face}`: Face of the values, applied beneath their own styling.
    (**Default**: `nothing`)
"""
@kwdef struct KeyValueStyle
    key::Union{Nothing, Face}       = nothing
    separator::Union{Nothing, Face} = nothing
    value::Union{Nothing, Face}     = nothing
end

default_element_theme(::Type{KeyValueFormat}) =
    KeyValueFormat(; separator = ":", key_alignment = :l)

function default_element_theme(::Type{KeyValueStyle})
    return KeyValueStyle(;
        key = _face(; weight = :bold), separator = _face(; foreground = :bright_black)
    )
end

"""
    struct KeyValue <: AbstractElement

Element that shows pairs with the keys aligned in a column.

    KeyValue(pairs; kwargs...) -> KeyValue

Create the element from `pairs`: a vector or tuple of `Pair`s, a `NamedTuple`, or a
dictionary. Keys are shown as text. A value that is an element, a string, or anything with
an [`element`](@ref) conversion is rendered as such; any other value is shown with its
compact text representation.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | Vector of key => element pairs.                                |
| `layout`  | Width `Fit()`; overflow `:crop`.                               |
| `format`  | [`KeyValueFormat`](@ref).                                      |
| `style`   | [`KeyValueStyle`](@ref).                                       |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, KeyValueFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::KeyValueStyle`: Faces.
    (**Default**: `KeyValueStyle()`)
- Any field of [`Layout`](@ref) or [`KeyValueFormat`](@ref) can be passed as a flat
    keyword.

# Extended help

## Examples

```julia
KeyValue(["t" => 120.0, "step" => 0.5, "altitude" => "700 km"]; key_alignment = :r)
```
"""
struct KeyValue <: AbstractElement
    content::Vector{Pair{StyledLine, AbstractElement}}
    layout::Layout
    format::KeyValueFormat
    style::KeyValueStyle
end

function KeyValue(
    @nospecialize(pairs::Union{AbstractVector, Tuple, NamedTuple, AbstractDict});
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, KeyValueFormat} = nothing,
    style::KeyValueStyle = KeyValueStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(KeyValueFormat, layout, format, kwargs)
    return KeyValue(_key_value__content(pairs), lowered_layout, lowered_format, style)
end

function measure_content(el::KeyValue, ctx::RenderContext)
    fmt    = themed_format(el, ctx)
    offset = _key_value__label_width(el, fmt) + 1
    lo     = 0
    hi     = 0

    for (_, v) in el.content
        m  = measure(v, ctx)
        lo = max(lo, m.minimum)
        hi = max(hi, m.maximum)
    end

    return Measurement(lo + offset, hi + offset)
end

function render_content(
    el::KeyValue, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt         = themed_format(el, ctx)
    sty         = themed_style(el, ctx)
    label_width = _key_value__label_width(el, fmt)
    key_width   = label_width - textwidth(fmt.separator)
    separator   = _apply_face(fmt.separator, sty.separator)
    lines       = StyledLine[]

    for (k, v) in el.content
        key = _apply_face(k, sty.key)

        # With left alignment the separator follows the key and the padding comes after;
        # with right alignment the padding comes first.
        label = if fmt.key_alignment === :r
            _concat(_spaces(key_width - textwidth(k)), key, separator)
        else
            _concat(key, separator, _spaces(key_width - textwidth(k)))
        end

        block = render(v, ctx, max(width - label_width - 1, 1))

        for (i, l) in enumerate(block.lines)
            prefix = i == 1 ? label : _styled(_spaces(label_width))
            push!(lines, _concat(prefix, " ", _apply_face(_rstrip_unstyled(l), sty.value)))
        end
    end

    return RenderedBlock(lines)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _key_value__content(data) -> Vector{Pair{StyledLine, AbstractElement}}

Convert the keys of `data` to text and its values to elements.
"""
function _key_value__content(@nospecialize(data))
    content = Pair{StyledLine, AbstractElement}[]

    for (k, v) in _pairs(data)
        push!(content, _label(k) => _value_element(v))
    end

    return content
end

"""
    _key_value__label_width(el::KeyValue, fmt::KeyValueFormat) -> Int

Return the width of the label column of `el`, which holds the widest key followed by the
separator of the resolved format `fmt`.
"""
function _key_value__label_width(el::KeyValue, fmt::KeyValueFormat)
    return maximum(p -> textwidth(first(p)), el.content; init = 0) +
           textwidth(fmt.separator)
end
