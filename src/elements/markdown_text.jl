## Description #############################################################################
#
# Markdown element, rendered with the other elements of the package.
#
############################################################################################

public MarkdownText, MarkdownTextFormat, MarkdownTextStyle, markdown_text_format__ascii

# Valid positions of the language of a code block.
const _MARKDOWN_CODE_LANGUAGES = (:top, :bottom, :none)

# Parts of a line of Markdown that matter to the conversion of the dollar signs. The groups
# are possessive (`++` and `*+`), because backtracking fails in very long expressions.
const _MARKDOWN_DOLLARS = r"""
      \\.                                # Escaped character
    | (`++) (?: .*? (?<!`) \1 (?!`) )?  # Code up to the same number of backticks
    | \$ (?![\s0-9$]) (?: [^\\$]++ | \\. | (?<=\s) \$ )*+ (?<!\s) \$  # Expression
    | \$                                # Any other dollar sign
    """sx

"""
    struct MarkdownTextFormat <: _ElementOptions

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
@kwdef struct MarkdownTextFormat <: _ElementOptions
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

    function MarkdownTextFormat(headings, quote_bar, code_language, keywords...)
        _check_symbol(:code_language, code_language, _MARKDOWN_CODE_LANGUAGES)
        return new(headings, quote_bar, code_language, keywords...)
    end
end

"""
    struct MarkdownTextStyle <: _ElementOptions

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
@kwdef struct MarkdownTextStyle <: _ElementOptions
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
    # The headings have a bar that gets thinner with the level. The bar of the title has the
    # face of its text.
    title   = HeadingStyle(; text = _face(; weight = :bold, foreground = :blue))
    section = HeadingStyle(; text = _face(; weight = :bold), bar = _face(; foreground = :blue))

    headings = (
        (; bar = "█", style = title),
        (; bar = "▌", style = section),
        (; bar = "▎", style = section),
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
    struct _MarkdownOptions

Options with which the blocks of a document are converted to elements.

# Fields

- `format::MarkdownTextFormat`: Resolved format.
- `style::MarkdownTextStyle`: Resolved style.
- `image_root::String`: Directory against which the relative paths of the images are
    resolved.
- `unicode::Bool`: Whether the expressions inside the sentences are converted to Unicode
    text.
"""
struct _MarkdownOptions
    format::MarkdownTextFormat
    style::MarkdownTextStyle
    image_root::String
    unicode::Bool
end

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
    return _measure_widest(AbstractElement[el.content], ctx, textwidth(el.bar) + 1)
end

function render_content(
    el::_MarkdownQuote, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    block = render(el.content, ctx, max(width - textwidth(el.bar) - 1, 1))
    bar   = _concat(el.bar, " ")
    lines = StyledLine[]
    _append_block!(lines, block, bar, bar, el.face)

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
        options = _MarkdownOptions(
            themed_format(el, ctx), themed_style(el, ctx), el.image_root, ctx.unicode
        )
        return _markdown__blocks(el.content.content, options)
    end::AbstractElement
end

"""
    _markdown__blocks(blocks, options::_MarkdownOptions; kwargs...) -> AbstractElement

Convert the vector of Markdown `blocks` to one element, using the `options`. Several blocks
are stacked.

# Keywords

- `gap::Int`: Number of blank lines between consecutive blocks.
    (**Default**: 1)
"""
function _markdown__blocks(blocks, options::_MarkdownOptions; gap::Int = 1)
    children = AbstractElement[_markdown__block(b, options) for b in blocks]
    length(children) == 1 && return only(children)

    # The stack takes the width offered by its container so that blocks with a `Fill` width,
    # such as code blocks with `code_width = Fill()`, can reach the width of the document.
    return VStack(children...; gap, width = Fill())
end

"""
    _markdown__block(block, options::_MarkdownOptions) -> AbstractElement

Convert one Markdown `block` to an element, using the `options`. Constructs without a
dedicated conversion are shown as plain Markdown text.
"""
function _markdown__block(block::Markdown.MD, options::_MarkdownOptions)
    # A docstring has the path of the file in which it was written. Hence, the relative
    # paths of its images are resolved against the directory of that file, unless a
    # directory was selected.
    path = get(block.meta, :path, nothing)

    if isempty(options.image_root) && path isa AbstractString && isabspath(path)
        options = _MarkdownOptions(
            options.format, options.style, dirname(path), options.unicode
        )
    end

    # A document inside another one, as in the documentation of a function with several
    # methods, is converted as its blocks.
    return _markdown__blocks(block.content, options)
end

function _markdown__block(block::Markdown.Header{N}, options::_MarkdownOptions) where {N}
    text = _markdown__inline(block.text, options)

    # Levels beyond the length of the tuple use its last entry.
    levels   = options.format.headings
    keywords = isempty(levels) ? (;) : levels[min(N, length(levels))]

    # A heading in a rule takes the width of the document.
    rule = get(keywords, :rule, :none)
    rule === :none && return Heading(text; keywords...)

    return Heading(text; width = Fill(), keywords...)
end

function _markdown__block(block::Markdown.Paragraph, options::_MarkdownOptions)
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
        path = if occursin("://", url) || isabspath(url) || isempty(options.image_root)
            url
        else
            joinpath(options.image_root, url)
        end

        return Image(path; alt, caption, options.format.image...)
    end

    return TextBlock(_markdown__inline(content, options))
end

function _markdown__block(block::Markdown.Code, options::_MarkdownOptions)
    language = isempty(block.language) ? nothing : block.language

    # Every block without a language in a docstring is marked as Julia code by the parser
    # of the documentation, including tables and diagrams. Hence, a block of Julia code
    # that is not valid is shown as one without a language.
    if language == "julia" && !_markdown__is_julia(block.code)
        language = nothing
    end

    code = Code(block.code; language, options.format.code...)

    # The language is the title or the subtitle of the panel, according to the format. The
    # keywords of the format come last; hence, they have precedence.
    title    = options.format.code_language === :top ? language : nothing
    subtitle = options.format.code_language === :bottom ? language : nothing

    return Panel(code; title, subtitle, options.format.code_panel...)
end

function _markdown__block(block::Markdown.List, options::_MarkdownOptions)
    # The blocks of an item are separated by blank lines only in loose lists.
    gap     = block.loose ? 1 : 0
    convert = item -> _markdown__blocks(item, options; gap)
    items   = AbstractElement[convert(item) for item in block.items]

    if block.ordered >= 0
        return List(
            items; marker = :number, width = Fill(), options.format.numbered_list...
        )
    end

    return List(items; marker = :bullet, width = Fill(), options.format.bullet_list...)
end

function _markdown__block(block::Markdown.BlockQuote, options::_MarkdownOptions)
    return _MarkdownQuote(
        _markdown__blocks(block.content, options),
        Layout(; width = Fill(), options.format.block_quote...),
        nothing,
        nothing,
        _apply_face(options.format.quote_bar, options.style.quote_bar),
        options.style.quote_text,
    )
end

function _markdown__block(block::Markdown.LaTeX, options::_MarkdownOptions)
    return Math(block.formula; options.format.math...)
end

function _markdown__block(::Markdown.HorizontalRule, options::_MarkdownOptions)
    return Rule(; options.format.rule...)
end

function _markdown__block(block::Markdown.Admonition, options::_MarkdownOptions)
    title = isempty(block.title) ? uppercasefirst(block.category) : block.title
    return Panel(
        _markdown__blocks(block.content, options); title, options.format.admonition...
    )
end

function _markdown__block(block::Markdown.Table, options::_MarkdownOptions)
    rows = block.rows
    isempty(rows) && return TextBlock("")

    # The first row holds the column labels.
    ncols  = maximum(length, rows)
    cell   = (row, j) -> j <= length(row) ? _markdown__inline(row[j], options).string : ""
    labels = String[cell(first(rows), j) for j in 1:ncols]
    data   = String[cell(rows[i], j) for i in 2:length(rows), j in 1:ncols]
    align  = Symbol[j <= length(block.align) ? block.align[j] : :l for j in 1:ncols]

    return Table(data; column_labels = labels, alignment = align, options.format.table...)
end

function _markdown__block(block::REPL.Message, options::_MarkdownOptions)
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

function _markdown__block(@nospecialize(block), options::_MarkdownOptions)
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
    convert = part -> begin
        startswith(part, '$') || return part
        return part == "\$" ? "\\\$" : "``" * chop(part; head = 1) * "``"
    end

    return replace(line, _MARKDOWN_DOLLARS => convert)
end

"""
    _markdown__inline(content, options::_MarkdownOptions) -> StyledLine

Convert the inline Markdown `content`, a single node or a vector of nodes, to styled text
using the `options`.
"""
function _markdown__inline(content::AbstractVector, options::_MarkdownOptions)
    return _concat_all(Any[_markdown__inline(c, options) for c in content])
end

function _markdown__inline(text::AbstractString, ::_MarkdownOptions)
    # The parser keeps the indentation of the lines of a paragraph that continue the first
    # one, as in the items of a list. Spaces have no meaning in Markdown beyond the first.
    return _styled(replace(text, r"[ \t]{2,}" => " "))
end

function _markdown__inline(node::Markdown.Bold, options::_MarkdownOptions)
    return _apply_face(_markdown__inline(node.text, options), options.style.bold)
end

function _markdown__inline(node::Markdown.Italic, options::_MarkdownOptions)
    return _apply_face(_markdown__inline(node.text, options), options.style.italic)
end

function _markdown__inline(node::Markdown.Code, options::_MarkdownOptions)
    return _apply_face(node.code, options.style.code)
end

function _markdown__inline(node::Markdown.LaTeX, options::_MarkdownOptions)
    # An expression inside a sentence is one line of text. Without Unicode, it is the
    # source.
    options.unicode || return _apply_face(node.formula, options.style.code)

    text = _latex_to_unicode(node.formula; inline = true)

    return _apply_face(text, options.style.code)
end

function _markdown__inline(node::Markdown.Link, options::_MarkdownOptions)
    text = _apply_face(_markdown__inline(node.text, options), options.style.link)
    return text.string == node.url ? text : _concat(text, " (", node.url, ")")
end

function _markdown__inline(node::Markdown.Image, ::_MarkdownOptions)
    return _styled(isempty(node.alt) ? node.url : node.alt)
end

_markdown__inline(::Markdown.LineBreak, ::_MarkdownOptions) = _styled("\n")

function _markdown__inline(@nospecialize(node), ::_MarkdownOptions)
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
