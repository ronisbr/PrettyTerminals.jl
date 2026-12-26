## Description #############################################################################
#
# List element: items preceded by markers.
#
############################################################################################

public List, ListFormat, ListStyle
public list_format__bullet, list_format__number, list_format__alpha, list_format__roman

# Valid marker kinds of a list.
const _LIST_MARKERS = (:bullet, :number, :alpha, :roman)

"""
    struct ListFormat

Shapes of a [`List`](@ref). Unset fields are taken from the theme.

    ListFormat(; kwargs...) -> ListFormat

# Keywords

- `marker::Union{Nothing, Symbol, String}`: What precedes each item: `:bullet`, `:number`
    (`1.`), `:alpha` (`a.`), `:roman` (`i.`), or a string used verbatim. The bullet is `•`,
    or `*` when the terminal does not support Unicode.
    (**Default**: `nothing`)
- `indent::Union{Nothing, Int}`: Minimum number of columns by which nested lists are
    indented. They are always indented at least up to the text of the items.
    (**Default**: `nothing`)
"""
@kwdef struct ListFormat
    marker::Union{Nothing, Symbol, String} = nothing
    indent::Union{Nothing, Int}            = nothing

    # == Constructors ======================================================================

    function ListFormat(marker, indent)
        marker isa Symbol && _check_symbol(:marker, marker, _LIST_MARKERS)
        !isnothing(indent) &&
            indent < 0 &&
            throw(ArgumentError("The list indent must not be negative."))
        return new(marker isa AbstractString ? String(marker) : marker, indent)
    end
end

"""
    struct ListStyle

Faces of a [`List`](@ref). Unset fields are taken from the theme.

    ListStyle(; kwargs...) -> ListStyle

# Keywords

- `marker::Union{Nothing, Face}`: Face of the markers.
    (**Default**: `nothing`)
- `item::Union{Nothing, Face}`: Face of the items, applied beneath their own styling.
    (**Default**: `nothing`)
"""
@kwdef struct ListStyle
    marker::Union{Nothing, Face} = nothing
    item::Union{Nothing, Face}   = nothing
end

"List format with bullets."
const list_format__bullet = ListFormat(; marker = :bullet)

"List format with Arabic numbers."
const list_format__number = ListFormat(; marker = :number)

"List format with lowercase letters."
const list_format__alpha = ListFormat(; marker = :alpha)

"List format with lowercase Roman numerals."
const list_format__roman = ListFormat(; marker = :roman)

default_element_theme(::Type{ListFormat}) = ListFormat(; marker = :bullet, indent = 2)
default_element_theme(::Type{ListStyle}) = ListStyle(; marker = _face(; foreground = :blue))

"""
    struct List <: AbstractElement

Element that shows items preceded by markers.

    List(items; kwargs...) -> List

Create a list from the vector or tuple `items`. Each item is converted with
[`element`](@ref), except vectors, which become nested lists with the same format and
style. A nested list has no marker of its own and is indented. In a numbered list, the
numbers of a nested numbered list carry the number of the item above it, as in `2.1.`.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | Vector of elements.                                            |
| `layout`  | Width `Fit()`; overflow `:crop`.                               |
| `format`  | [`ListFormat`](@ref).                                          |
| `style`   | [`ListStyle`](@ref).                                           |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, ListFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::ListStyle`: Faces.
    (**Default**: `ListStyle()`)
- Any field of [`Layout`](@ref) or [`ListFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
List(["First", "Second", ["Nested a", "Nested b"], "Third"]; marker = :number)
```
"""
struct List <: AbstractElement
    content::Vector{AbstractElement}
    layout::Layout
    format::ListFormat
    style::ListStyle

    # == Private Fields ====================================================================

    # Number of the parent item, such as `"2."`, which precedes the numbers of a nested
    # list. It is set by the parent list when it renders.
    _prefix::String
end

function List(
    @nospecialize(items::Union{AbstractVector, Tuple});
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, ListFormat} = nothing,
    style::ListStyle = ListStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(ListFormat, layout, format, kwargs)
    content = _list__content(items, lowered_format, style)

    return List(content, lowered_layout, lowered_format, style, "")
end

function measure_content(el::List, ctx::RenderContext)
    fmt     = themed_format(el, ctx)
    markers = _list__markers(el, fmt, ctx)
    offset  = maximum(textwidth, markers; init = 0) + 1
    lo      = 0
    hi      = 0

    k = 0

    for item in el.content
        if item isa List
            m     = measure(_list__nested(item, fmt, markers, k, el._prefix), ctx)
            extra = max(fmt.indent, offset)
        else
            k     += 1
            m     = measure(item, ctx)
            extra = offset
        end

        lo = max(lo, m.minimum + extra)
        hi = max(hi, m.maximum + extra)
    end

    return Measurement(lo, hi)
end

function render_content(
    el::List, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt          = themed_format(el, ctx)
    sty          = themed_style(el, ctx)
    markers      = _list__markers(el, fmt, ctx)
    marker_width = maximum(textwidth, markers; init = 0)
    offset       = marker_width + 1
    lines        = StyledLine[]
    k            = 0

    for item in el.content
        if item isa List
            # Nested lists have no marker; they are only indented. In a numbered list they
            # carry the number of the item above them.
            indent = max(fmt.indent, offset)
            nested = _list__nested(item, fmt, markers, k, el._prefix)
            block  = render(nested, ctx, max(width - indent, 1))
            pad    = _spaces(indent)

            for l in block.lines
                push!(lines, _concat(pad, _rstrip_unstyled(l)))
            end

            continue
        end

        k      += 1
        marker = _apply_face(lpad(markers[k], marker_width), sty.marker)
        block  = render(item, ctx, max(width - offset, 1))

        for (i, l) in enumerate(block.lines)
            prefix = i == 1 ? _concat(marker, " ") : _styled(_spaces(offset))
            push!(lines, _concat(prefix, _apply_face(_rstrip_unstyled(l), sty.item)))
        end
    end

    return RenderedBlock(lines)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _list__content(items, format::ListFormat, style::ListStyle) -> Vector{AbstractElement}

Convert the `items` to elements. An item that is a vector becomes a nested list with the
same `format` and `style`.
"""
function _list__content(@nospecialize(items), format::ListFormat, style::ListStyle)
    content = AbstractElement[]

    for item in items
        push!(content, item isa AbstractVector ? List(item; format, style) : element(item))
    end

    return content
end

"""
    _list__markers(el::List, fmt::ListFormat, ctx::RenderContext) -> Vector{String}

Return the marker of each item of the list `el` that is not a nested list, using the
resolved format `fmt`.
"""
function _list__markers(el::List, fmt::ListFormat, ctx::RenderContext)
    n      = count(item -> !(item isa List), el.content)
    marker = fmt.marker

    marker isa String && return String[marker for _ in 1:n]
    marker === :bullet && return String[ctx.unicode ? "•" : "*" for _ in 1:n]
    marker === :number && return String[el._prefix * "$i." for i in 1:n]
    marker === :alpha && return String[_list__alpha(i) * "." for i in 1:n]

    return String[_list__roman(i) * "." for i in 1:n]
end

"""
    _list__nested(item::List, fmt::ListFormat, markers::Vector{String}, k::Int, prefix::String) -> List

Return the nested list `item` prepared to be shown under item `k` of a list with the
resolved format `fmt`, the `markers`, and the number `prefix`. If the parent is numbered,
the copy carries the number of that item, so that its own numbers are hierarchical; it
only has an effect if the nested list is also numbered.
"""
function _list__nested(
    item::List, fmt::ListFormat, markers::Vector{String}, k::Int, prefix::String
)
    fmt.marker === :number || return item
    number = k == 0 ? prefix : markers[k]
    return List(item.content, item.layout, item.format, item.style, number)
end

"""
    _list__alpha(i::Int) -> String

Return the positive index `i` as lowercase letters: `a`, …, `z`, `aa`, `ab`, and so on.
"""
function _list__alpha(i::Int)
    chars = Char[]

    while i > 0
        i, r = divrem(i - 1, 26)
        pushfirst!(chars, 'a' + r)
    end

    return String(chars)
end

"""
    _list__roman(i::Int) -> String

Return the positive index `i` as a lowercase Roman numeral.
"""
function _list__roman(i::Int)
    #! format: off
    values  = (1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1)
    symbols = ("m", "cm", "d", "cd", "c", "xc", "l", "xl", "x", "ix", "v", "iv", "i")
    #! format: on
    buf = IOBuffer()

    for (v, s) in zip(values, symbols)
        while i >= v
            print(buf, s)
            i -= v
        end
    end

    return String(take!(buf))
end
