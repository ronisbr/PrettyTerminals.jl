## Description #############################################################################
#
# Markdown element, rendered with the other elements of the package.
#
############################################################################################

public MarkdownText, MarkdownTextFormat, MarkdownTextStyle, markdown_text_format__ascii

# Valid positions of the language of a code block.
const _MARKDOWN_CODE_LANGUAGES = (:top, :bottom, :none)

# Whether the document being converted is shown with Unicode characters.
const _MARKDOWN_UNICODE = Base.ScopedValues.ScopedValue(true)

"""
    struct MarkdownTextFormat

Shapes of a [`MarkdownText`](@ref). Unset fields are taken from the theme.

    MarkdownTextFormat(; kwargs...) -> MarkdownTextFormat

Each kind of block of the document is shown with an element of the package, and has a
field with the keywords passed to that element, written as a named tuple. They are the
keywords of the standalone element: its layout, its format, and `style`. For example,
`code_panel = (; width = Fill(), border = :double)` builds the panels of the code blocks
as `Panel(code; width = Fill(), border = :double)`.

Unlike the other fields, these named tuples are merged keyword by keyword: the keywords of
the element are applied over those of the theme, which are applied over the defaults of
the package.

# Keywords

- `headings::Union{Nothing, Tuple{Vararg{NamedTuple}}}`: Keywords of the
    [`Heading`](@ref) of each level, starting at level 1. Levels beyond the length of the
    tuple use its last entry. The entries are merged level by level.
    (**Default**: `nothing`)
- `quote_bar::Union{Nothing, String}`: Text drawn to the left of every line of a block
    quote.
    (**Default**: `nothing`)
- `code_language::Union{Nothing, Symbol}`: Where the language of a code block is shown:
    `:top`, as the title of its panel; `:bottom`, as the subtitle of its panel; or `:none`,
    to hide it. A `title` or `subtitle` in `code_panel` has precedence.
    (**Default**: `nothing`)
- `code::Union{Nothing, NamedTuple}`: Keywords of the [`Code`](@ref) of the code blocks.
    (**Default**: `nothing`)
- `code_panel::Union{Nothing, NamedTuple}`: Keywords of the [`Panel`](@ref) around the
    code blocks.
    (**Default**: `nothing`)
- `admonition::Union{Nothing, NamedTuple}`: Keywords of the [`Panel`](@ref) of the
    admonitions.
    (**Default**: `nothing`)
- `bullet_list::Union{Nothing, NamedTuple}`: Keywords of the [`List`](@ref) of the
    bulleted lists.
    (**Default**: `nothing`)
- `numbered_list::Union{Nothing, NamedTuple}`: Keywords of the [`List`](@ref) of the
    numbered lists.
    (**Default**: `nothing`)
- `table::Union{Nothing, NamedTuple}`: Keywords of the [`Table`](@ref) of the tables.
    (**Default**: `nothing`)
- `block_quote::Union{Nothing, NamedTuple}`: Layout keywords of the block quotes, which
    have no standalone element.
    (**Default**: `nothing`)
- `rule::Union{Nothing, NamedTuple}`: Keywords of the [`Rule`](@ref) of the horizontal
    rules.
    (**Default**: `nothing`)
- `image::Union{Nothing, NamedTuple}`: Keywords of the [`Image`](@ref) of the paragraphs
    that have only an image.
    (**Default**: `nothing`)
- `math::Union{Nothing, NamedTuple}`: Keywords of the [`Math`](@ref) of the blocks with a
    mathematical expression.
    (**Default**: `nothing`)
"""
@kwdef struct MarkdownTextFormat
    headings::Union{Nothing, Tuple{Vararg{NamedTuple}}} = nothing
    quote_bar::Union{Nothing, String}                   = nothing
    code_language::Union{Nothing, Symbol}               = nothing

    # == Keywords of the Elements of the Blocks ============================================

    code::Union{Nothing, NamedTuple}          = nothing
    code_panel::Union{Nothing, NamedTuple}    = nothing
    admonition::Union{Nothing, NamedTuple}    = nothing
    bullet_list::Union{Nothing, NamedTuple}   = nothing
    numbered_list::Union{Nothing, NamedTuple} = nothing
    table::Union{Nothing, NamedTuple}         = nothing
    block_quote::Union{Nothing, NamedTuple}   = nothing
    rule::Union{Nothing, NamedTuple}          = nothing
    image::Union{Nothing, NamedTuple}         = nothing
    math::Union{Nothing, NamedTuple}          = nothing

    # == Constructors ======================================================================

    function MarkdownTextFormat(
        headings,
        quote_bar,
        code_language,
        code,
        code_panel,
        admonition,
        bullet_list,
        numbered_list,
        table,
        block_quote,
        rule,
        image,
        math,
    )
        _check_symbol(:code_language, code_language, _MARKDOWN_CODE_LANGUAGES)

        return new(
            headings,
            isnothing(quote_bar) ? nothing : String(quote_bar),
            code_language,
            code,
            code_panel,
            admonition,
            bullet_list,
            numbered_list,
            table,
            block_quote,
            rule,
            image,
            math,
        )
    end
end

"""
    struct MarkdownTextStyle

Faces of the inline constructs and of the quotes of a [`MarkdownText`](@ref). The faces of
the headings are in the keywords of each level, in the field `headings` of
[`MarkdownTextFormat`](@ref). Unset fields are taken from the
theme.

    MarkdownTextStyle(; kwargs...) -> MarkdownTextStyle

# Keywords

- `bold::Union{Nothing, Face}`: Face of strong text.
    (**Default**: `nothing`)
- `italic::Union{Nothing, Face}`: Face of emphasized text.
    (**Default**: `nothing`)
- `code::Union{Nothing, Face}`: Face of inline code and of mathematical expressions.
    (**Default**: `nothing`)
- `link::Union{Nothing, Face}`: Face of the text of links.
    (**Default**: `nothing`)
- `quote_bar::Union{Nothing, Face}`: Face of the bar of block quotes.
    (**Default**: `nothing`)
- `quote_text::Union{Nothing, Face}`: Face of the content of block quotes.
    (**Default**: `nothing`)
"""
@kwdef struct MarkdownTextStyle
    bold::Union{Nothing, Face}       = nothing
    italic::Union{Nothing, Face}     = nothing
    code::Union{Nothing, Face}       = nothing
    link::Union{Nothing, Face}       = nothing
    quote_bar::Union{Nothing, Face}  = nothing
    quote_text::Union{Nothing, Face} = nothing
end

"Markdown format that uses only ASCII characters."
const markdown_text_format__ascii = MarkdownTextFormat(; quote_bar = ">")

function default_element_theme(::Type{MarkdownTextFormat})
    # Faces of the headings of the levels 1, 2, and 3 and deeper.
    h1 = HeadingStyle(; text = _face(; weight = :bold, foreground = :blue))
    h2 = HeadingStyle(; text = _face(; weight = :bold))
    h3 = HeadingStyle(; text = _face(; weight = :bold, foreground = :bright_black))

    headings = (
        (; underline = :double, style = h1),
        (; underline = :single, style = h2),
        (; style = h3),
    )

    return MarkdownTextFormat(;
        headings,
        quote_bar     = "│",
        code_language = :top,
        code          = (;),
        code_panel    = (;),
        admonition    = (;),
        bullet_list   = (;),
        numbered_list = (;),
        table         = (;),
        block_quote   = (;),
        rule          = (;),
        image         = (;),
        math          = (;),
    )
end

function default_element_theme(::Type{MarkdownTextStyle})
    return MarkdownTextStyle(;
        bold       = _face(; weight = :bold),
        italic     = _face(; slant = :italic),
        code       = _face(; foreground = :cyan),
        link       = _face(; foreground = :blue, underline = true),
        quote_bar  = _face(; foreground = :bright_black),
        quote_text = _face(; slant = :italic),
    )
end

ascii_element_theme(::Type{MarkdownTextFormat}) = markdown_text_format__ascii

"""
    struct MarkdownText <: AbstractElement

Element that shows a Markdown document. Each construct is rendered with an element of the
package: lists are [`List`](@ref)s, code blocks are [`Code`](@ref) inside a
[`Panel`](@ref), tables are [`Table`](@ref)s, admonitions are panels, headings are
[`Heading`](@ref)s, and a paragraph that has only an image is an [`Image`](@ref). Their
look therefore follows the theme of those elements. Images inside a sentence are replaced
by their alternative text, and images are never downloaded.

    MarkdownText(markdown::Union{Markdown.MD, AbstractString}; kwargs...) -> MarkdownText

Create the element from `markdown`, a parsed document or a string to be parsed.

Mathematical expressions are written in LaTeX between double backticks, inside a sentence,
or in a code block with the language `math`. In a string, `\$...\$` and `\$\$...\$\$`
are also accepted; a dollar sign followed by a space or by a digit, or written as `\\\$`,
is a plain character. An expression in a block is a [`Math`](@ref), and one inside a
sentence is always converted to Unicode text.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The parsed document (`Markdown.MD`).                           |
| `layout`  | Width `Fit()`; overflow `:crop`.                               |
| `format`  | [`MarkdownTextFormat`](@ref).                                  |
| `style`   | [`MarkdownTextStyle`](@ref).                                   |

# Keywords

- `image_root::AbstractString`: Directory against which the relative paths of the images
    are resolved. If it is empty, the images of a docstring are resolved against the
    directory of the file in which the docstring was written, and those of any other
    document against the current directory.
    (**Default**: `""`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, MarkdownTextFormat}`: Shapes. It cannot be combined with flat
    format keywords.
    (**Default**: `nothing`)
- `style::MarkdownTextStyle`: Faces.
    (**Default**: `MarkdownTextStyle()`)
- Any field of [`Layout`](@ref) or [`MarkdownTextFormat`](@ref) can be passed as a flat
    keyword.

# Extended help

## Examples

```julia
MarkdownText("# Title\\n\\nSome *emphasized* text and a list:\\n\\n- one\\n- two")
```
"""
struct MarkdownText <: AbstractElement
    content::Markdown.MD
    layout::Layout
    format::MarkdownTextFormat
    style::MarkdownTextStyle
    image_root::String
end

function MarkdownText(
    markdown::Union{Markdown.MD, AbstractString};
    image_root::AbstractString = "",
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, MarkdownTextFormat} = nothing,
    style::MarkdownTextStyle = MarkdownTextStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(
        MarkdownTextFormat, layout, format, kwargs
    )

    # The dollar syntax is not known by the parser; hence, it is converted in strings.
    content = if markdown isa Markdown.MD
        markdown
    else
        Markdown.parse(_markdown__convert_dollars(markdown))
    end

    return MarkdownText(content, lowered_layout, lowered_format, style, String(image_root))
end

function measure_content(el::MarkdownText, ctx::RenderContext)
    return measure(_markdown__tree(el, ctx), ctx)
end

function render_content(
    el::MarkdownText, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    return render(_markdown__tree(el, ctx), ctx, width)
end

############################################################################################
#                                      Private Types                                       #
############################################################################################

"""
    struct _MarkdownQuote <: AbstractElement

Internal element that draws a bar to the left of every line of another element. It is used
for block quotes.

# Fields

- `content::AbstractElement`: Quoted element.
- `layout::Layout`: Geometry.
- `format::Nothing`: Unused.
- `style::Nothing`: Unused.
- `bar::StyledLine`: Bar, already styled.
- `face::Union{Nothing, Face}`: Face applied beneath the quoted content.
"""
struct _MarkdownQuote <: AbstractElement
    content::AbstractElement
    layout::Layout
    format::Nothing
    style::Nothing
    bar::StyledLine
    face::Union{Nothing, Face}
end

function measure_content(el::_MarkdownQuote, ctx::RenderContext)
    m     = measure(el.content, ctx)
    extra = textwidth(el.bar) + 1
    return Measurement(m.minimum + extra, m.maximum + extra)
end

function render_content(
    el::_MarkdownQuote, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    block = render(el.content, ctx, max(width - textwidth(el.bar) - 1, 1))
    lines = StyledLine[
        _concat(el.bar, " ", _apply_face(_rstrip_unstyled(l), el.face)) for l in block.lines
    ]

    return RenderedBlock(lines)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _markdown__tree(el::MarkdownText, ctx::RenderContext) -> AbstractElement

Return the element tree that represents the document of `el`, built with the format and
style resolved for the context `ctx`. The tree is cached in the context.
"""
function _markdown__tree(el::MarkdownText, ctx::RenderContext)
    return get!(ctx._cache, el) do
        fmt = themed_format(el, ctx)
        sty = themed_style(el, ctx)

        # The expressions inside the sentences are converted to Unicode text only if the
        # context supports it.
        return Base.ScopedValues.with(_MARKDOWN_UNICODE => ctx.unicode) do
            return _markdown__blocks(
                el.content.content, fmt, sty, el.image_root
            )
        end
    end::AbstractElement
end

"""
    _markdown__blocks(blocks, fmt::MarkdownTextFormat, sty::MarkdownTextStyle, root::String; kwargs...) -> AbstractElement

Convert the vector of Markdown `blocks` to one element, using the resolved format `fmt`
and style `sty`. Several blocks are stacked. The relative paths of the images are resolved
against the directory `root`.

# Keywords

- `gap::Int`: Number of blank lines between consecutive blocks.
    (**Default**: 1)
"""
function _markdown__blocks(
    blocks, fmt::MarkdownTextFormat, sty::MarkdownTextStyle, root::String; gap::Int = 1
)
    children = AbstractElement[_markdown__block(b, fmt, sty, root) for b in blocks]
    length(children) == 1 && return only(children)

    # The stack takes the width offered by its container so that blocks with a `Fill` width,
    # such as code blocks with `code_width = Fill()`, can reach the width of the document.
    return VStack(children...; gap, width = Fill())
end

"""
    _markdown__block(block, fmt::MarkdownTextFormat, sty::MarkdownTextStyle, root::String) -> AbstractElement

Convert one Markdown `block` to an element, using the resolved format `fmt` and style
`sty`. The relative paths of the images are resolved against the directory `root`.
Constructs without a dedicated conversion are shown as plain Markdown text.
"""
function _markdown__block(
    block::Markdown.MD, fmt::MarkdownTextFormat, sty::MarkdownTextStyle, root::String
)
    # A docstring has the path of the file in which it was written. Hence, the relative
    # paths of its images are resolved against the directory of that file, unless a
    # directory was selected.
    path = get(block.meta, :path, nothing)

    if isempty(root) && path isa AbstractString && isabspath(path)
        root = dirname(path)
    end

    # A document inside another one, as in the documentation of a function with several
    # methods, is converted as its blocks.
    return _markdown__blocks(block.content, fmt, sty, root)
end

function _markdown__block(
    block::Markdown.Header{N}, fmt::MarkdownTextFormat, sty::MarkdownTextStyle, ::String
) where {N}
    text = _markdown__inline(block.text, sty)

    # Levels beyond the length of the tuple use its last entry.
    levels   = fmt.headings
    keywords = isempty(levels) ? (;) : levels[min(N, length(levels))]

    # A heading in a rule takes the width of the document.
    rule = get(keywords, :rule, :none)
    rule === :none && return Heading(text; keywords...)

    return Heading(text; width = Fill(), keywords...)
end

function _markdown__block(
    block::Markdown.Paragraph, fmt::MarkdownTextFormat, sty::MarkdownTextStyle, root::String
)
    content = block.content

    # A paragraph that has only an image is shown as that image. Images inside a sentence
    # are replaced by their alternative text.
    if length(content) == 1 && only(content) isa Markdown.Image
        image = only(content)::Markdown.Image
        alt   = isempty(image.alt) ? nothing : image.alt

        # A title in quotes after the path is the caption of the image.
        url     = image.url
        caption = nothing
        title   = match(r"^(\S+)\s+\"(.*)\"\s*$", url)

        if !isnothing(title)
            url     = String(title.captures[1])
            caption = String(title.captures[2])
        end

        # Images are never downloaded; hence, an address is shown as a missing image.
        path = if occursin("://", url) || isabspath(url) || isempty(root)
            url
        else
            joinpath(root, url)
        end

        return Image(path; alt, caption, fmt.image...)
    end

    return TextBlock(_markdown__inline(content, sty))
end

function _markdown__block(
    block::Markdown.Code, fmt::MarkdownTextFormat, ::MarkdownTextStyle, ::String
)
    language = isempty(block.language) ? nothing : block.language

    # Every block without a language in a docstring is marked as Julia code by the parser
    # of the documentation, including tables and diagrams. Hence, a block of Julia code
    # that is not valid is shown as one without a language.
    if language == "julia" && !_markdown__is_julia(block.code)
        language = nothing
    end

    code = Code(block.code; language, fmt.code...)

    # The language is the title or the subtitle of the panel, according to the format. The
    # keywords of the format come last; hence, they have precedence.
    title    = fmt.code_language === :top ? language : nothing
    subtitle = fmt.code_language === :bottom ? language : nothing

    return Panel(code; title, subtitle, fmt.code_panel...)
end

function _markdown__block(
    block::Markdown.List, fmt::MarkdownTextFormat, sty::MarkdownTextStyle, root::String
)
    # The blocks of an item are separated by blank lines only in loose lists.
    gap     = block.loose ? 1 : 0
    convert = item -> _markdown__blocks(item, fmt, sty, root; gap)
    items   = AbstractElement[convert(item) for item in block.items]

    if block.ordered >= 0
        return List(items; marker = :number, width = Fill(), fmt.numbered_list...)
    end

    return List(items; marker = :bullet, width = Fill(), fmt.bullet_list...)
end

function _markdown__block(
    block::Markdown.BlockQuote,
    fmt::MarkdownTextFormat,
    sty::MarkdownTextStyle,
    root::String,
)
    return _MarkdownQuote(
        _markdown__blocks(block.content, fmt, sty, root),
        Layout(; width = Fill(), fmt.block_quote...),
        nothing,
        nothing,
        _apply_face(fmt.quote_bar, sty.quote_bar),
        sty.quote_text,
    )
end

function _markdown__block(
    block::Markdown.LaTeX, fmt::MarkdownTextFormat, ::MarkdownTextStyle, ::String
)
    return Math(block.formula; fmt.math...)
end

function _markdown__block(
    ::Markdown.HorizontalRule, fmt::MarkdownTextFormat, ::MarkdownTextStyle, ::String
)
    return Rule(; fmt.rule...)
end

function _markdown__block(
    block::Markdown.Admonition,
    fmt::MarkdownTextFormat,
    sty::MarkdownTextStyle,
    root::String,
)
    title = isempty(block.title) ? uppercasefirst(block.category) : block.title
    return Panel(_markdown__blocks(block.content, fmt, sty, root); title, fmt.admonition...)
end

function _markdown__block(
    block::Markdown.Table, fmt::MarkdownTextFormat, sty::MarkdownTextStyle, ::String
)
    rows = block.rows
    isempty(rows) && return TextBlock("")

    # The first row holds the column labels.
    ncols  = maximum(length, rows)
    cell   = (row, j) -> j <= length(row) ? _markdown__inline(row[j], sty).string : ""
    labels = String[cell(first(rows), j) for j in 1:ncols]
    data   = String[cell(rows[i], j) for i in 2:length(rows), j in 1:ncols]
    align  = Symbol[j <= length(block.align) ? block.align[j] : :l for j in 1:ncols]

    return Table(data; column_labels = labels, alignment = align, fmt.table...)
end

function _markdown__block(
    block::REPL.Message, ::MarkdownTextFormat, ::MarkdownTextStyle, ::String
)
    # The help mode of the REPL adds messages to the documentation, such as the one about
    # the extended help, with the color and the weight in which they are printed.
    fmt   = block.fmt isa NamedTuple ? block.fmt : (;)
    color = get(fmt, :color, nothing)
    bold  = get(fmt, :bold, false) === true

    face = if color isa Symbol && haskey(_NAMED_COLORS, color)
        _face(; foreground = color, weight = bold ? :bold : :normal)
    else
        _face(; weight = bold ? :bold : :normal)
    end

    return TextBlock(_apply_face(_styled(string(block.msg)), face))
end

function _markdown__block(
    @nospecialize(block), ::MarkdownTextFormat, ::MarkdownTextStyle, ::String
)
    return TextBlock(chomp(Markdown.plain(block)))
end

"""
    _markdown__convert_dollars(text::AbstractString) -> String

Convert the mathematical expressions of the Markdown `text` that are written with dollar
signs to the syntax of the parser: `\$...\$` becomes an expression between double
backticks, and `\$\$...\$\$` becomes a code block with the language `math`. Code is not
changed, and every dollar sign that does not delimit an expression is escaped, because the
parser would take it as an interpolation.
"""
function _markdown__convert_dollars(text::AbstractString)
    occursin('$', text) || return String(text)

    output = String[]
    lines  = split(text, '\n')
    fence  = nothing
    i      = 1

    while i <= length(lines)
        line     = lines[i]
        stripped = lstrip(line)
        indent   = line[1:(ncodeunits(line) - ncodeunits(stripped))]

        # Code blocks are copied as they are.
        if !isnothing(fence)
            push!(output, line)
            startswith(stripped, fence) && (fence = nothing)
            i += 1
            continue
        end

        if startswith(stripped, "```") || startswith(stripped, "~~~")
            fence = stripped[1:3]
            push!(output, line)
            i += 1
            continue
        end

        # An expression in a block starts with two dollar signs and ends with the next two,
        # in the same line or in a later one.
        if startswith(stripped, "\$\$")
            body = String[]
            rest = stripped[3:end]
            j    = i

            while true
                stop = findfirst("\$\$", rest)

                if !isnothing(stop)
                    push!(body, rest[1:prevind(rest, first(stop))])
                    break
                end

                push!(body, rest)
                j += 1
                j > length(lines) && break
                rest = lstrip(lines[j])
            end

            if j <= length(lines)
                # The block is separated from its neighbors by exactly one blank line,
                # because two of them would end a list.
                isempty(output) || isempty(strip(output[end])) || push!(output, "")
                push!(output, indent * "```math")

                for b in body
                    isempty(strip(b)) || push!(output, indent * String(strip(b)))
                end

                push!(output, indent * "```")
                i = j + 1
                i <= length(lines) && !isempty(strip(lines[i])) && push!(output, "")
                continue
            end
        end

        push!(output, _markdown__convert_inline_dollars(line))
        i += 1
    end

    return join(output, '\n')
end

"""
    _markdown__convert_inline_dollars(line::AbstractString) -> String

Convert the expressions written as `\$...\$` in the `line` of Markdown to expressions
between double backticks. The opening dollar sign must not be followed by a space or by a
digit, and the closing one must not follow a space. Inline code is not changed, and the
other dollar signs are escaped.
"""
function _markdown__convert_inline_dollars(line::AbstractString)
    occursin('$', line) || return String(line)

    chars = collect(line)
    buf   = IOBuffer()
    n     = length(chars)
    i     = 1

    while i <= n
        c = chars[i]

        # An escaped character is copied with its backslash.
        if c == '\\' && i < n
            print(buf, c, chars[i + 1])
            i += 2
            continue
        end

        # Inline code: everything up to the same number of backticks is copied.
        if c == '`'
            j = i

            while j <= n && chars[j] == '`'
                j += 1
            end

            ticks = j - i
            stop  = nothing
            k     = j

            while k <= n
                if chars[k] == '`'
                    m = k

                    while m <= n && chars[m] == '`'
                        m += 1
                    end

                    if m - k == ticks
                        stop = m - 1
                        break
                    end

                    k = m
                else
                    k += 1
                end
            end

            stop = something(stop, j - 1)
            print(buf, String(chars[i:stop]))
            i = stop + 1
            continue
        end

        if c == '$'
            stop = nothing

            if i < n &&
                !isspace(chars[i + 1]) &&
                !isdigit(chars[i + 1]) &&
                chars[i + 1] != '$'
                k = i + 1

                while k <= n
                    if chars[k] == '\\'
                        k += 2
                        continue
                    end

                    if chars[k] == '$' && !isspace(chars[k - 1])
                        stop = k
                        break
                    end

                    k += 1
                end
            end

            if isnothing(stop)
                print(buf, "\\\$")
                i += 1
            else
                print(buf, "``", String(chars[(i + 1):(stop - 1)]), "``")
                i = stop + 1
            end

            continue
        end

        print(buf, c)
        i += 1
    end

    return String(take!(buf))
end

"""
    _markdown__inline(content, sty::MarkdownTextStyle) -> StyledLine

Convert the inline Markdown `content`, a single node or a vector of nodes, to styled text
using the resolved style `sty`.
"""
function _markdown__inline(content::AbstractVector, sty::MarkdownTextStyle)
    return _concat((_markdown__inline(c, sty) for c in content)...)
end

function _markdown__inline(text::AbstractString, ::MarkdownTextStyle)
    # The parser keeps the indentation of the lines of a paragraph that continue the first
    # one, as in the items of a list. Spaces have no meaning in Markdown beyond the first.
    return _styled(replace(text, r"[ \t]{2,}" => " "))
end

function _markdown__inline(node::Markdown.Bold, sty::MarkdownTextStyle)
    return _apply_face(_markdown__inline(node.text, sty), sty.bold)
end

function _markdown__inline(node::Markdown.Italic, sty::MarkdownTextStyle)
    return _apply_face(_markdown__inline(node.text, sty), sty.italic)
end

function _markdown__inline(node::Markdown.Code, sty::MarkdownTextStyle)
    return _apply_face(node.code, sty.code)
end

function _markdown__inline(node::Markdown.LaTeX, sty::MarkdownTextStyle)
    # An expression inside a sentence is one line of text. Without Unicode, it is the
    # source.
    _MARKDOWN_UNICODE[] || return _apply_face(node.formula, sty.code)

    text = _latex_to_unicode(node.formula; inline = true)

    return _apply_face(text, sty.code)
end

function _markdown__inline(node::Markdown.Link, sty::MarkdownTextStyle)
    text = _apply_face(_markdown__inline(node.text, sty), sty.link)
    return text.string == node.url ? text : _concat(text, " (", node.url, ")")
end

function _markdown__inline(node::Markdown.Image, ::MarkdownTextStyle)
    return _styled(isempty(node.alt) ? node.url : node.alt)
end

_markdown__inline(::Markdown.LineBreak, ::MarkdownTextStyle) = _styled("\n")

function _markdown__inline(@nospecialize(node), ::MarkdownTextStyle)
    return _styled(chomp(Markdown.plain(node)))
end

"""
    _markdown__is_julia(code::AbstractString) -> Bool

Return whether the `code` is valid Julia code, that is, whether it is parsed without
errors.
"""
function _markdown__is_julia(code::AbstractString)
    expr = try
        Meta.parseall(code)
    catch
        return false
    end

    return !any(a -> a isa Expr && a.head in (:error, :incomplete), expr.args)
end
