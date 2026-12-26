## Description #############################################################################
#
# Table element, rendered by the text back end of PrettyTables.jl.
#
############################################################################################

public Table

# Borders of the tables of the text back end without Unicode support.
const _TABLE_ASCII_BORDERS = text_table_borders__ascii_rounded

# Keywords of `pretty_table` that the element sets itself.
const _TABLE_RESERVED_KEYWORDS = (
    :backend,
    :color,
    :display_size,
    :fit_table_in_display_horizontally,
    :fit_table_in_display_vertically,
    :table_format,
)

"""
    struct Table <: AbstractElement

Element that shows tabular data using **PrettyTables.jl**.

    Table(data; kwargs...) -> Table

Create a table from `data`, which can be anything that `pretty_table` accepts. The table is
rendered by the text back end at the width negotiated by the layout; columns that do not
fit are cropped with a continuation mark.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The data.                                                      |
| `layout`  | Width `Fit()`; overflow `:crop`.                               |
| `format`  | `PrettyTables.TableFormat` or `PrettyTables.TextTableFormat`.  |
| `style`   | `PrettyTables.TableStyle` or `PrettyTables.TextTableStyle`.    |

!!! note

    Unlike the other elements, `Table` does not accept flat layout or format keywords,
    because names such as `alignment` already have a meaning in `pretty_table`. Pass the
    geometry in `layout`; every other keyword is forwarded unchanged.

# Keywords

- `layout::Layout`: Geometry.
    (**Default**: `Layout()`)
- `format::Union{TableFormat, TextTableFormat}`: Format of the table. Unset fields of a
    `TableFormat` are taken from the theme.
    (**Default**: `TableFormat()`)
- `style::Union{TableStyle, TextTableStyle}`: Faces of the table sections. Unset fields of
    a `TableStyle` are taken from the theme.
    (**Default**: `TableStyle()`)
- Any other keyword is forwarded to `pretty_table`, except `backend`, `color`,
    `display_size`, `fit_table_in_display_horizontally`, `fit_table_in_display_vertically`,
    and `table_format`, which the element sets itself.

# Extended help

## Throws

- `ArgumentError`: If one of the keywords set by the element is passed.

## Examples

```julia
Table([1 2; 3 4]; column_labels = ["a", "b"], layout = Layout(; width = Fill(1)))
```
"""
struct Table <: AbstractElement
    content::Any
    layout::Layout
    format::Union{TableFormat, TextTableFormat}
    style::Union{TableStyle, TextTableStyle}
    options::Vector{Pair{Symbol, Any}}
end

function Table(
    @nospecialize(data);
    layout::Layout = Layout(),
    format::Union{TableFormat, TextTableFormat} = TableFormat(),
    style::Union{TableStyle, TextTableStyle} = TableStyle(),
    kwargs...,
)
    for k in keys(kwargs)
        k in _TABLE_RESERVED_KEYWORDS && throw(
            ArgumentError(
                "The keyword `$k` is set by the `Table` element and cannot be passed. " *
                "Use the layout and the keywords of `pretty_terminal` instead.",
            ),
        )
    end

    return Table(
        data, layout, format, style, Pair{Symbol, Any}[k => v for (k, v) in kwargs]
    )
end

function measure_content(el::Table, ctx::RenderContext)
    hi = maximum(textwidth, _table__lines(el, ctx, -1); init = 0)
    return Measurement(min(hi, 12), hi)
end

function render_content(
    el::Table, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    # The table rendered without limit is reused if it fits.
    lines = _table__lines(el, ctx, -1)

    if maximum(textwidth, lines; init = 0) > width
        lines = _table__lines(el, ctx, max(width, 1))
    end

    return RenderedBlock(lines)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _table__lines(el::Table, ctx::RenderContext, width::Int) -> Vector{StyledLine}

Return the lines of the table `el` rendered in at most `width` columns, or without limit
if `width` is not positive. The result is cached in the context `ctx`, because measuring a
table requires rendering it.
"""
function _table__lines(el::Table, ctx::RenderContext, width::Int)
    cache = get!(
        () -> Dict{Int, Vector{StyledLine}}(), ctx._cache, el
    )::Dict{Int, Vector{StyledLine}}

    return get!(cache, width) do
        # Only the generic format and style have unset fields to take from the theme; those
        # of the text backend are complete and are used as given.
        fmt = el.format isa TableFormat ? themed_format(el, ctx) : el.format
        sty = el.style isa TableStyle ? themed_style(el, ctx) : el.style

        # Without Unicode support, a format that sets nothing is replaced by ASCII borders.
        if !ctx.unicode && fmt == TableFormat()
            fmt = TextTableFormat(; borders = _TABLE_ASCII_BORDERS)
        end

        # The same holds for the borders of a format of the text back end that are not
        # ASCII; the lines that the format selects are kept.
        if !ctx.unicode && fmt isa TextTableFormat && !_table__is_ascii(fmt.borders)
            fields = (f => getfield(fmt, f) for f in fieldnames(TextTableFormat))
            fmt    = TextTableFormat(; fields..., borders = _TABLE_ASCII_BORDERS)
        end

        str = pretty_table(
            String,
            el.content;
            el.options...,
            table_format = fmt,
            style = sty,
            color = ctx.color !== :none,
            display_size = (-1, width),
            fit_table_in_display_horizontally = width > 0,
            fit_table_in_display_vertically = false,
        )

        # The continuation marks of the text back end have no ASCII option; hence, they
        # are replaced here. Both marks and their replacements are one cell wide.
        ctx.unicode || (str = replace(str, '⋯' => '~', '⋮' => ':'))

        return StyledLine[_ansi_to_styled(l) for l in split(chomp(str), '\n')]
    end
end

"""
    _table__is_ascii(borders) -> Bool

Return whether every character of the `borders` of a table of the text back end is ASCII.
"""
function _table__is_ascii(borders)
    return all(
        f -> (c = getfield(borders, f); !(c isa AbstractChar) || isascii(c)),
        fieldnames(typeof(borders)),
    )
end
