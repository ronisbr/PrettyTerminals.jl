## Description #############################################################################
#
# Code element: source code with optional line numbers and syntax highlighting.
#
############################################################################################

public Code, CodeFormat, CodeStyle

"""
    struct CodeFormat <: _ElementOptions

Shapes of a [`Code`](@ref). Unset fields are taken from the theme.

    CodeFormat(; kwargs...) -> CodeFormat

# Keywords

- `line_numbers::Union{Nothing, Bool}`: Whether the lines are numbered.
    (**Default**: `nothing`)
- `tab_width::Union{Nothing, Int}`: Number of spaces that replace each tab.
    (**Default**: `nothing`)
"""
@kwdef struct CodeFormat <: _ElementOptions
    line_numbers::Union{Nothing, Bool} = nothing
    tab_width::Union{Nothing, Int}     = nothing

    # == Constructors ======================================================================

    function CodeFormat(line_numbers, tab_width)
        something(tab_width, 0) < 0 &&
            throw(ArgumentError("The tab width must not be negative."))
        return new(line_numbers, tab_width)
    end
end

"""
    struct CodeStyle <: _ElementOptions

Faces of a [`Code`](@ref). Unset fields are taken from the theme.

    CodeStyle(; kwargs...) -> CodeStyle

# Keywords

- `line_number::Union{Nothing, Face}`: Face of the line numbers.
    (**Default**: `nothing`)
- `background::Union{Nothing, Face}`: Face applied beneath the whole block, typically with
    only a background color.
    (**Default**: `nothing`)
- `syntax::Union{Nothing, NamedTuple}`: Faces of the syntax highlighting. The keywords are
    the names of the faces that Julia uses in the REPL, such as `julia_keyword`,
    `julia_string`, `julia_comment`, `julia_number`, `julia_type`, `julia_funcall`,
    `julia_macro`, and `repl_prompt_julia`. A face that is not set has the same look as in
    the REPL. The keywords are merged with those of the theme.
    (**Default**: `nothing`)

# Extended help

## Throws

- `ArgumentError`: If a value in `syntax` is not a `Face`.

## Examples

```julia
CodeStyle(; syntax = (; julia_keyword = Face(; foreground = :blue, weight = :bold)))
```
"""
@kwdef struct CodeStyle <: _ElementOptions
    line_number::Union{Nothing, Face}  = nothing
    background::Union{Nothing, Face}   = nothing
    syntax::Union{Nothing, NamedTuple} = nothing

    # == Constructors ======================================================================

    function CodeStyle(line_number, background, syntax)
        isnothing(syntax) ||
            all(f -> f isa Face, values(syntax)) ||
            throw(ArgumentError("Every value in `syntax` must be a `Face`."))
        return new(line_number, background, syntax)
    end
end

default_element_theme(::Type{CodeFormat}) =
    CodeFormat(; line_numbers = false, tab_width = 4)
default_element_theme(::Type{CodeStyle}) =
    CodeStyle(; line_number = _face(; foreground = :bright_black), syntax = (;))

"""
    struct Code <: AbstractElement

Element that shows source code. Long lines are cut with a continuation mark by default;
set `overflow = :wrap` in the layout to wrap them instead.

    Code(source::AbstractString; kwargs...) -> Code

Create a code element from `source`.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The source code.                                               |
| `layout`  | Width `Fit()`; overflow `:ellipsis`.                           |
| `format`  | [`CodeFormat`](@ref).                                          |
| `style`   | [`CodeStyle`](@ref).                                           |

# Keywords

- `language::Union{Nothing, AbstractString, Symbol}`: Language of the source. Syntax
    highlighting is applied to `"julia"` and to the commands after the prompt `julia>` in
    `"julia-repl"` and `"jldoctest"`; any other language is shown without it.
    (**Default**: `nothing`)
- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- `format::Union{Nothing, CodeFormat}`: Shapes. It cannot be combined with flat format
    keywords.
    (**Default**: `nothing`)
- `style::CodeStyle`: Faces.
    (**Default**: `CodeStyle()`)
- Any field of [`Layout`](@ref) or [`CodeFormat`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
Code("f(x) = 2x + 1"; language = "julia", line_numbers = true)
```
"""
struct Code <: AbstractElement
    content::String
    layout::Layout
    format::CodeFormat
    style::CodeStyle
    language::Union{Nothing, String}
end

function Code(
    source::AbstractString;
    language::Union{Nothing, AbstractString, Symbol} = nothing,
    layout::Union{Nothing, Layout} = nothing,
    format::Union{Nothing, CodeFormat} = nothing,
    style::CodeStyle = CodeStyle(),
    kwargs...,
)
    lowered_layout, lowered_format = _lower_options(CodeFormat, layout, format, kwargs)

    return Code(
        String(source),
        lowered_layout,
        lowered_format,
        style,
        isnothing(language) ? nothing : lowercase(string(language)),
    )
end

default_overflow(::Code) = :ellipsis

function measure_content(el::Code, ctx::RenderContext)
    fmt    = themed_format(el, ctx)
    lines  = _split_lines(el.content; tab_width = fmt.tab_width)
    gutter = _code__gutter_width(length(lines), fmt)
    hi     = maximum(textwidth, lines) + gutter
    lo     = _overflow(el) === :wrap ? gutter + 1 : min(hi, gutter + 1)

    return Measurement(lo, hi)
end

function render_content(
    el::Code, ctx::RenderContext, width::Int, height::Union{Nothing, Int}
)
    fmt        = themed_format(el, ctx)
    sty        = themed_style(el, ctx)
    overflow   = _overflow(el)
    source     = _split_lines(_code__highlight(el, sty.syntax); tab_width = fmt.tab_width)
    gutter     = _code__gutter_width(length(source), fmt)
    text_width = max(width - gutter, 1)
    lines      = StyledLine[]

    for (i, line) in enumerate(source)
        for (k, piece) in enumerate(_break_line(line, text_width, overflow, ctx))
            if gutter == 0
                push!(lines, piece)
                continue
            end

            # Only the first piece of a wrapped line shows the number.
            number = k == 1 ? lpad(i, gutter - 2) : _spaces(gutter - 2)
            push!(lines, _concat(_apply_face(number, sty.line_number), "  ", piece))
        end
    end

    # The background must cover a rectangle; hence, it is applied after the padding.
    block_width = min(maximum(textwidth, lines), max(width, 0))
    fitted = StyledLine[
        _apply_face(_fit(l, block_width, :l), sty.background) for l in lines
    ]

    return RenderedBlock(fitted, block_width, Val(:trusted))
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

# Prompt of the Julia mode of the REPL.
const _CODE_PROMPT = "julia> "

"""
    _code__highlight(el::Code, syntax::NamedTuple) -> AbstractString

Return the source of the code element `el`, highlighted with the faces in `syntax` if the
language is supported.
"""
function _code__highlight(el::Code, syntax::NamedTuple)
    language = something(el.language, "")

    highlighted = if language == "julia"
        JuliaSyntaxHighlighting.highlight(el.content)
    elseif language == "julia-repl"
        _code__highlight_repl(el.content)
    elseif startswith(language, "jldoctest")
        # A test without prompts is a script, whose output is after a comment.
        is_script = !occursin(r"^julia> "m, el.content)
        is_script ? _code__highlight_script(el.content) : _code__highlight_repl(el.content)
    else
        return el.content
    end

    return _replace_named_faces(highlighted, syntax)
end

"""
    _code__highlight_repl(source::String) -> StyledLine

Highlight the prompts and the commands in `source`, the text of a session in the REPL. The
outputs are not changed.
"""
function _code__highlight_repl(source::String)
    lines = split(source, '\n')
    parts = Any[]
    i     = 1

    while i <= length(lines)
        i > 1 && push!(parts, "\n")

        if !startswith(lines[i], _CODE_PROMPT)
            push!(parts, lines[i])
            i += 1
            continue
        end

        command, num_lines = _code__repl_command(@view(lines[i:end]))
        push!(parts, _apply_face(_CODE_PROMPT, :repl_prompt_julia))
        push!(parts, JuliaSyntaxHighlighting.highlight(command))
        i += num_lines
    end

    return _concat_all(parts)
end

"""
    _code__repl_command(lines::AbstractVector{<:AbstractString}) -> String, Int

Return the command that starts at the prompt in the first of the `lines`, without the
prompt, and its number of lines. As in the REPL, the command goes on until it is complete.
If it has an error, only its first line is returned.
"""
function _code__repl_command(lines::AbstractVector{<:AbstractString})
    first_line = String(chopprefix(first(lines), _CODE_PROMPT))
    command    = first_line

    for i in eachindex(lines)
        i > 1 && (command = string(command, '\n', lines[i]))
        state = _code__parse_state(command)
        state === :complete && return command, i
        state === :error && break
    end

    return first_line, 1
end

"""
    _code__highlight_script(source::String) -> StyledLine

Highlight the code in `source`, a documentation test without prompts, up to the comment
`# output`. The text after it is not changed.
"""
function _code__highlight_script(source::String)
    output = findfirst(r"^# output *$"m, source)
    isnothing(output) && return JuliaSyntaxHighlighting.highlight(source)

    code = source[1:prevind(source, first(output))]
    return _concat(JuliaSyntaxHighlighting.highlight(code), source[first(output):end])
end

"""
    _code__parse_state(code::AbstractString) -> Symbol

Return `:complete` if the Julia `code` is parsed without errors, `:incomplete` if it ends
before an expression does, or `:error` otherwise.
"""
function _code__parse_state(code::AbstractString)
    expr = try
        Meta.parseall(code)
    catch
        return :error
    end

    heads = [a.head for a in expr.args if a isa Expr]
    :error in heads && return :error
    :incomplete in heads && return :incomplete
    return :complete
end

"""
    _code__gutter_width(nlines::Int, fmt::CodeFormat) -> Int

Return the width of the line-number gutter of a code block with `nlines` lines for the
resolved format `fmt`, including the two spaces that separate it from the code.
"""
function _code__gutter_width(nlines::Int, fmt::CodeFormat)
    return fmt.line_numbers ? ndigits(nlines) + 2 : 0
end
