## Description #############################################################################
#
# Conversion of LaTeX mathematical expressions to one line of Unicode text.
#
############################################################################################

# Table that maps LaTeX commands to Unicode characters, which is the one used by the tab
# completion of the Julia REPL.
const _LATEX_SYMBOLS = REPL.REPLCompletions.latex_symbols

# Commands that are not in the table of the REPL, or that have another meaning there.
const _LATEX_ALIASES = Dict{String, String}(
    "land" => "∧",
    "lor" => "∨",
    "lnot" => "¬",
    "gets" => "←",
    "lVert" => "‖",
    "rVert" => "‖",
    "lvert" => "|",
    "rvert" => "|",
    "|" => "‖",
    "{" => "{",
    "}" => "}",
    "%" => "%",
    "&" => "&",
    "#" => "#",
    "_" => "_",
    "\$" => "\$",
    "," => " ",
    ";" => " ",
    ":" => " ",
    " " => " ",
    "quad" => "  ",
    "qquad" => "    ",
    "!" => "",
    "\\" => "\n",
    "hline" => "",
    "nonumber" => "",
    "notag" => "",
    "big" => "",
    "Big" => "",
    "bigg" => "",
    "Bigg" => "",
    "displaystyle" => "",
    "textstyle" => "",
    "limits" => "",
    "nolimits" => "",
    "dfrac" => "",
    "lbrace" => "{",
    "rbrace" => "}",
    "lbrack" => "[",
    "rbrack" => "]",
)

# Names of functions, which are written without the backslash.
const _LATEX_FUNCTIONS = (
    "arccos",
    "arcsin",
    "arctan",
    "arg",
    "cos",
    "cosh",
    "cot",
    "coth",
    "csc",
    "deg",
    "det",
    "dim",
    "exp",
    "gcd",
    "hom",
    "inf",
    "ker",
    "lg",
    "lim",
    "liminf",
    "limsup",
    "ln",
    "log",
    "max",
    "min",
    "Pr",
    "sec",
    "sin",
    "sinh",
    "sup",
    "tan",
    "tanh",
)

# Commands that show their argument unchanged.
const _LATEX_TEXT = (
    "text",
    "textrm",
    "textit",
    "textbf",
    "mathrm",
    "mathit",
    "mathsf",
    "mathtt",
    "operatorname",
    "mbox",
    "boldsymbol",
    "bm",
)

# Commands that change the alphabet of their argument, with the prefix of the commands of
# the table that have the characters of that alphabet.
const _LATEX_ALPHABETS = Dict{String, String}(
    "mathbb" => "bb",
    "mathbf" => "bf",
    "mathcal" => "scr",
    "mathscr" => "scr",
    "mathfrak" => "frak",
)

# Commands that put an accent over their argument, with the combining character.
const _LATEX_ACCENTS = Dict{String, Char}(
    "hat" => '̂',
    "widehat" => '̂',
    "bar" => '̄',
    "overline" => '̅',
    "vec" => '⃗',
    "dot" => '̇',
    "ddot" => '̈',
    "tilde" => '̃',
    "widetilde" => '̃',
)

# Delimiters of the environments that are matrices.
const _LATEX_MATRICES = Dict{String, Tuple{String, String}}(
    "matrix" => ("", ""),
    "smallmatrix" => ("", ""),
    "pmatrix" => ("(", ")"),
    "bmatrix" => ("[", "]"),
    "Bmatrix" => ("{", "}"),
    "vmatrix" => ("|", "|"),
    "Vmatrix" => ("‖", "‖"),
)

# Pieces of the delimiters that are as tall as several lines: the top, the extension, the
# middle, and the bottom.
const _LATEX_TALL_DELIMITERS = Dict{String, NTuple{4, Char}}(
    "(" => ('⎛', '⎜', '⎜', '⎝'),
    ")" => ('⎞', '⎟', '⎟', '⎠'),
    "[" => ('⎡', '⎢', '⎢', '⎣'),
    "]" => ('⎤', '⎥', '⎥', '⎦'),
    "{" => ('⎧', '⎪', '⎨', '⎩'),
    "}" => ('⎫', '⎪', '⎬', '⎭'),
    "|" => ('│', '│', '│', '│'),
    "∣" => ('│', '│', '│', '│'),
    "‖" => ('║', '║', '║', '║'),
    "⌊" => ('⎢', '⎢', '⎢', '⎣'),
    "⌋" => ('⎥', '⎥', '⎥', '⎦'),
    "⌈" => ('⎡', '⎢', '⎢', '⎢'),
    "⌉" => ('⎤', '⎥', '⎥', '⎥'),
)

# Characters after which a fraction or a root needs parentheses around its argument.
const _LATEX_OPERATORS = " +-−=<>*/⋅×±∓,"

"""
    struct _LatexBox

Rectangle of text produced by the conversion of a LaTeX expression.

# Fields

- `lines::Vector{String}`: Lines of the rectangle, all with the same display width.
- `baseline::Int`: Index of the line that is aligned with the text beside the rectangle.
"""
struct _LatexBox
    lines::Vector{String}
    baseline::Int

    # == Constructors ======================================================================

    function _LatexBox(lines::Vector{String}, baseline::Int)
        width = maximum(textwidth, lines; init = 0)
        fitted = String[l * " "^(width - textwidth(l)) for l in lines]
        return new(fitted, clamp(baseline, 1, max(length(lines), 1)))
    end
end

_LatexBox(text::AbstractString) = _LatexBox(String[String(text)], 1)

"""
    struct _LatexParser

State of the conversion of a LaTeX expression.

# Fields

- `chars::Vector{Char}`: Characters of the expression.
- `inline::Bool`: Whether the result must have only one line.
"""
struct _LatexParser
    chars::Vector{Char}
    inline::Bool
end

"""
    _latex_to_unicode(source::AbstractString; kwargs...) -> String

Convert the LaTeX mathematical expression `source` to Unicode text: symbols become their
characters, subscripts and superscripts use the Unicode ones when all their characters
exist, fractions are written with `/`, and roots with `√`. Commands that are not known are
kept as they are.

The result has several lines for the constructs that need them: the environments, such as
the matrices and `cases`, are arranged in rows and columns, and their delimiters, as well
as those written with `\\left` and `\\right`, are as tall as their content. Outside an
environment, `\\\\` starts a new line.

# Keywords

- `inline::Bool`: If it is `true`, the result has only one line: the rows of an
    environment are separated by `;` and their cells by `,`.
    (**Default**: `false`)
"""
function _latex_to_unicode(source::AbstractString; inline::Bool = false)
    parser = _LatexParser(collect(String(source)), inline)
    box, _ = _latex__environment(parser, "", 1)

    # Spaces have no meaning in LaTeX; hence, in a single line they are only separators.
    if length(box.lines) == 1
        return String(strip(replace(only(box.lines), r"[ \t]+" => " ")))
    end

    return join((rstrip(l) for l in box.lines), '\n')
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

# == Boxes =================================================================================

"""
    _latex__width(box::_LatexBox) -> Int

Return the display width of the `box`.
"""
_latex__width(box::_LatexBox) = isempty(box.lines) ? 0 : textwidth(first(box.lines))

"""
    _latex__text(box::_LatexBox) -> String

Return the content of the `box` as one line of text.
"""
_latex__text(box::_LatexBox) = join((strip(l) for l in box.lines), " ")

"""
    _latex__strip(box::_LatexBox) -> _LatexBox

Remove the spaces around the content of a `box` that has only one line.
"""
function _latex__strip(box::_LatexBox)
    length(box.lines) == 1 || return box
    return _LatexBox(String(strip(only(box.lines))))
end

"""
    _latex__pad(box::_LatexBox, width::Int, alignment::Symbol) -> _LatexBox

Return the `box` with the `width`, with its content placed according to `alignment`
(`:l`, `:c`, or `:r`).
"""
function _latex__pad(box::_LatexBox, width::Int, alignment::Symbol)
    Δ = width - _latex__width(box)
    Δ <= 0 && return box

    # A centered content that cannot be exactly in the middle is moved to the right, so
    # that a minus sign hangs to the left of its column.
    left = if alignment === :l
        0
    elseif alignment === :r
        Δ
    else
        cld(Δ, 2)
    end

    return _LatexBox(String[" "^left * l * " "^(Δ - left) for l in box.lines], box.baseline)
end

"""
    _latex__hcat(boxes::Vector{_LatexBox}) -> _LatexBox

Join the `boxes` side by side with their baselines in the same line.
"""
function _latex__hcat(boxes::Vector{_LatexBox})
    isempty(boxes) && return _LatexBox("")
    length(boxes) == 1 && return only(boxes)

    above = maximum(b -> b.baseline - 1, boxes)
    below = maximum(b -> length(b.lines) - b.baseline, boxes)
    lines = fill("", above + 1 + below)

    for box in boxes
        blank = " "^_latex__width(box)
        shift = above + 1 - box.baseline

        for k in eachindex(lines)
            i = k - shift
            lines[k] *= checkbounds(Bool, box.lines, i) ? box.lines[i] : blank
        end
    end

    return _LatexBox(lines, above + 1)
end

"""
    _latex__delimited(left::String, box::_LatexBox, right::String; kwargs...) -> _LatexBox

Put the `box` between the delimiters `left` and `right`, which are as tall as the box. An
empty delimiter is not drawn.

# Keywords

- `space::Bool`: Whether tall delimiters are separated from the box by one space.
    (**Default**: `false`)
"""
function _latex__delimited(left::String, box::_LatexBox, right::String; space::Bool = false)
    n = length(box.lines)

    n == 1 && return _LatexBox(left * only(box.lines) * right)

    gap    = space ? " " : ""
    before = _latex__tall_delimiter(left, n, box.baseline)
    after  = _latex__tall_delimiter(right, n, box.baseline)
    lines  = String[]

    for k in 1:n
        head = isempty(left) ? "" : before[k] * gap
        tail = isempty(right) ? "" : gap * after[k]

        push!(lines, head * box.lines[k] * tail)
    end

    return _LatexBox(lines, box.baseline)
end

"""
    _latex__tall_delimiter(delimiter::String, n::Int, middle::Int) -> Vector{String}

Return the `n` lines of the `delimiter` drawn with that height. The line `middle` has the
middle piece of the delimiters that have one, and it is the only line of the delimiters
that cannot be made taller.
"""
function _latex__tall_delimiter(delimiter::String, n::Int, middle::Int)
    pieces = get(_LATEX_TALL_DELIMITERS, delimiter, nothing)

    if isnothing(pieces)
        blank = " "^textwidth(delimiter)
        return String[k == middle ? delimiter : blank for k in 1:n]
    end

    top, extension, center, bottom = pieces

    # A brace with two lines has no place for its middle piece.
    if n == 2 && center != extension
        return delimiter == "{" ? ["⎰", "⎱"] : ["⎱", "⎰"]
    end

    middle = clamp(middle, 2, n - 1)

    return String[string(
        if k == 1
            top
        elseif k == n
            bottom
        elseif k == middle
            center
        else
            extension
        end,
    ) for k in 1:n]
end

# == Parser ================================================================================

"""
    _latex__sequence(parser::_LatexParser, i::Int, stop::Union{Nothing, Char}; kwargs...) -> _LatexBox, Int, Symbol

Convert the items of the expression of the `parser` from the index `i`. Return the box
with the result, the index after the last character read, and the reason to stop:

- `:stop`: the character `stop` or the end of the expression was found;
- `:cell`: the separator of cells `&` was found, if `cell` is `true`;
- `:row`: the separator of rows `\\\\` was found, if `cell` is `true`;
- `:end`: the end of an environment was found;
- `:right`: the command `\\right` was found.

# Keywords

- `cell::Bool`: Whether the items are a cell of an environment.
    (**Default**: `false`)
"""
function _latex__sequence(
    parser::_LatexParser, i::Int, stop::Union{Nothing, Char}; cell::Bool = false
)
    chars = parser.chars
    parts = _LatexBox[]
    buf   = IOBuffer()

    # Move the text read so far to the parts.
    flush = () -> begin
        text = replace(String(take!(buf)), r"[ \t]+" => " ")
        isempty(text) || push!(parts, _LatexBox(text))
        return nothing
    end

    finish = (index, reason) -> begin
        flush()
        return _latex__hcat(parts), index, reason
    end

    while i <= length(chars)
        c = chars[i]

        if c == stop
            return finish(i + 1, :stop)
        elseif c == '^' || c == '_'
            argument, i = _latex__argument(parser, i + 1)
            script = _latex__script(_latex__text(argument), c == '^')

            # After a tall box, a superscript is in its first line and a subscript is in
            # its last one.
            if position(buf) == 0 && !isempty(parts) && length(parts[end].lines) > 1
                tall = parts[end]
                lines = fill("", length(tall.lines))
                lines[c == '^' ? 1 : end] = script
                push!(parts, _LatexBox(lines, tall.baseline))
            else
                print(buf, script)
            end
        elseif c == '&'
            cell && return finish(i + 1, :cell)
            print(buf, ' ')
            i += 1
        elseif c == '~' || isspace(c)
            print(buf, ' ')
            i += 1
        elseif c == '{'
            group, i, _ = _latex__sequence(parser, i + 1, '}')

            if length(group.lines) == 1
                print(buf, only(group.lines))
            else
                flush()
                push!(parts, group)
            end
        elseif c == '\\'
            name, j = _latex__read_command(parser, i)

            if name == "\\"
                # The separator of rows can be followed by a length in brackets.
                j = _latex__skip_length(parser, j)
                cell && return finish(j, :row)
                print(buf, ' ')
                i = j
            elseif name == "end"
                _, j = _latex__read_group(parser, j)
                return finish(j, :end)
            elseif name == "right"
                return finish(j, :right)
            elseif name == "begin"
                environment, j = _latex__read_group(parser, j)
                box, i = _latex__environment(parser, environment, j)
                flush()
                push!(parts, box)
            elseif name == "left"
                left, j = _latex__read_delimiter(parser, j)
                inner, j, reason = _latex__sequence(parser, j, nothing)
                right = ""

                reason === :right && ((right, j) = _latex__read_delimiter(parser, j))

                flush()
                push!(parts, _latex__delimited(left, inner, right))
                i = j
            else
                text, i = _latex__command(parser, name, j)
                print(buf, text)
            end
        else
            print(buf, c)
            i += 1
        end
    end

    return finish(i, :stop)
end

"""
    _latex__read_command(parser::_LatexParser, i::Int) -> String, Int

Read the command that starts with the backslash at the index `i`: a backslash followed by
letters or by one other character. Return its name and the index after it.
"""
function _latex__read_command(parser::_LatexParser, i::Int)
    chars = parser.chars
    j     = i + 1

    j > length(chars) && return "", j

    if isletter(chars[j])
        while j <= length(chars) && isletter(chars[j])
            j += 1
        end
    else
        j += 1
    end

    return String(chars[(i + 1):(j - 1)]), j
end

"""
    _latex__read_group(parser::_LatexParser, i::Int) -> String, Int

Read, without converting it, the group in braces that starts at the index `i`, after any
space. Return its content and the index after it. If there is no group, the content is
empty.
"""
function _latex__read_group(parser::_LatexParser, i::Int)
    chars = parser.chars
    i     = _latex__skip_spaces(parser, i)

    (i <= length(chars) && chars[i] == '{') || return "", i

    depth = 0
    j     = i

    while j <= length(chars)
        chars[j] == '{' && (depth += 1)
        chars[j] == '}' && (depth -= 1)
        depth == 0 && break
        j += 1
    end

    return String(strip(String(chars[(i + 1):min(j - 1, length(chars))]))), j + 1
end

"""
    _latex__read_delimiter(parser::_LatexParser, i::Int) -> String, Int

Read the delimiter that follows `\\left` or `\\right` at the index `i`, after any space.
Return it and the index after it. The delimiter `.` is empty.
"""
function _latex__read_delimiter(parser::_LatexParser, i::Int)
    chars = parser.chars
    i     = _latex__skip_spaces(parser, i)

    i > length(chars) && return "", i

    if chars[i] == '\\'
        name, j = _latex__read_command(parser, i)
        text, j = _latex__command(parser, name, j)
        return text, j
    end

    return (chars[i] == '.' ? "" : string(chars[i])), i + 1
end

"""
    _latex__skip_spaces(parser::_LatexParser, i::Int) -> Int

Return the index of the first character that is not a space from the index `i`.
"""
function _latex__skip_spaces(parser::_LatexParser, i::Int)
    return something(findnext(!isspace, parser.chars, i), length(parser.chars) + 1)
end

"""
    _latex__skip_length(parser::_LatexParser, i::Int) -> Int

Return the index after the length in brackets at the index `i`, such as `[2pt]`, or `i`
if there is none.
"""
function _latex__skip_length(parser::_LatexParser, i::Int)
    chars = parser.chars

    (i <= length(chars) && chars[i] == '[') || return i

    j = findnext(==(']'), chars, i)
    isnothing(j) && return i

    occursin(r"^-?[\d.]+\s*[a-z]{2}$", String(chars[(i + 1):(j - 1)])) || return i

    return j + 1
end

"""
    _latex__argument(parser::_LatexParser, i::Int) -> _LatexBox, Int

Convert the argument of a command that starts at the index `i`, after any space: a group
in braces, a command with its own arguments, or one character. Return the box with the
result and the index after the argument.
"""
function _latex__argument(parser::_LatexParser, i::Int)
    chars = parser.chars
    i     = _latex__skip_spaces(parser, i)

    i > length(chars) && return _LatexBox(""), i

    c = chars[i]

    if c == '{'
        box, j, _ = _latex__sequence(parser, i + 1, '}')
        return box, j
    elseif c == '\\'
        name, j = _latex__read_command(parser, i)
        text, j = _latex__command(parser, name, j)
        return _LatexBox(text), j
    end

    return _LatexBox(string(c)), i + 1
end

"""
    _latex__command(parser::_LatexParser, name::String, i::Int) -> String, Int

Convert the command `name`, whose arguments start at the index `i`. Return the text and the
index after the arguments that were read.
"""
function _latex__command(parser::_LatexParser, name::String, i::Int)
    chars = parser.chars

    # The argument of a command as one line of text.
    argument = index -> begin
        box, next = _latex__argument(parser, index)
        return _latex__text(box), next
    end

    if name in ("frac", "dfrac", "tfrac", "cfrac")
        numerator, i   = argument(i)
        denominator, i = argument(i)

        return _latex__group(numerator) * "/" * _latex__group(denominator), i
    end

    if name == "sqrt"
        index = ""

        if i <= length(chars) && chars[i] == '['
            box, i, _ = _latex__sequence(parser, i + 1, ']')
            index = String(strip(_latex__text(box)))
        end

        radicand, i = argument(i)

        root = if index == "3"
            "∛"
        elseif index == "4"
            "∜"
        elseif isempty(index)
            "√"
        else
            _latex__script(index, true) * "√"
        end

        return root * _latex__group(radicand), i
    end

    name in _LATEX_TEXT && return argument(i)

    if haskey(_LATEX_ALPHABETS, name)
        text, i = argument(i)
        prefix  = _LATEX_ALPHABETS[name]

        return join(get(_LATEX_SYMBOLS, "\\$prefix$c", string(c)) for c in text), i
    end

    if haskey(_LATEX_ACCENTS, name)
        text, i = argument(i)
        accent  = _LATEX_ACCENTS[name]

        # A line covers every character, whereas the other accents fit only one.
        if name in ("bar", "overline") || length(text) == 1
            return join(string(c, accent) for c in text), i
        end

        return name * "(" * text * ")", i
    end

    haskey(_LATEX_ALIASES, name) && return _LATEX_ALIASES[name], i

    if name in _LATEX_FUNCTIONS
        # The name is separated from an argument that follows it without a space.
        glued = i <= length(chars) && (isletter(chars[i]) || chars[i] == '\\')
        return (glued ? name * " " : name), i
    end

    symbol = get(_LATEX_SYMBOLS, "\\" * name, nothing)

    # Combining characters of the table need a base character; hence, those commands are
    # not symbols by themselves.
    if !isnothing(symbol) && textwidth(symbol) > 0
        return symbol, i
    end

    return "\\" * name, i
end

# == Environments ==========================================================================

"""
    _latex__environment(parser::_LatexParser, name::String, i::Int) -> _LatexBox, Int

Convert the content of the environment `name`, which starts at the index `i`, up to its
end or to the end of the expression. Return the box with the result and the index after
the environment. The empty name stands for the expression itself, which is arranged as the
environment `aligned`.
"""
function _latex__environment(parser::_LatexParser, name::String, i::Int)
    kind = String(rstrip(name, '*'))
    spec = ""

    # These environments have an argument with the alignment of their columns.
    kind in ("array", "alignedat", "alignat", "tabular") &&
        ((spec, i) = _latex__read_group(parser, i))

    # Read the cells of every row.
    rows = Vector{_LatexBox}[_LatexBox[]]

    while true
        box, i, reason = _latex__sequence(parser, i, nothing; cell = true)

        push!(rows[end], _latex__strip(box))

        if reason === :row
            push!(rows, _LatexBox[])
        elseif reason === :right
            # A `\\right` without its `\\left` is dropped with its delimiter.
            _, i = _latex__read_delimiter(parser, i)
        elseif reason !== :cell
            break
        end
    end

    filter!(row -> any(b -> !isempty(strip(_latex__text(b))), row), rows)
    isempty(rows) && return _LatexBox(""), i

    left, right = get(_LATEX_MATRICES, kind, ("", ""))
    kind in ("cases", "dcases") && (left = "{")
    kind == "rcases" && (right = "}")

    # The environments with cells that are separated: the matrices, the arrays, and the
    # cases. In the others, the separator of cells only marks where the rows are aligned.
    table = haskey(_LATEX_MATRICES, kind) || kind in ("array", "cases", "dcases", "rcases")

    if parser.inline
        lines = String[
            join((_latex__text(b) for b in row), table ? ", " : " ") for row in rows
        ]
        return _LatexBox(left * join(lines, table ? "; " : " ") * right), i
    end

    # Alignment of each column.
    columns = maximum(length, rows)

    alignments = if kind in ("cases", "dcases", "rcases")
        fill(:l, columns)
    elseif kind == "array"
        letters = Symbol[Symbol(c) for c in spec if c in ('l', 'c', 'r')]
        Symbol[get(letters, k, :c) for k in 1:columns]
    elseif table || kind in ("gather", "gathered")
        fill(:c, columns)
    else
        Symbol[isodd(k) ? :r : :l for k in 1:columns]
    end

    widths = Int[
        maximum(row -> k <= length(row) ? _latex__width(row[k]) : 0, rows) for
        k in 1:columns
    ]

    gap   = _LatexBox(table ? "  " : " ")
    lines = String[]

    for (r, row) in enumerate(rows)
        cells = _LatexBox[]

        for k in 1:columns
            k > 1 && push!(cells, gap)
            cell = k <= length(row) ? row[k] : _LatexBox("")
            push!(cells, _latex__pad(cell, widths[k], alignments[k]))
        end

        append!(lines, _latex__hcat(cells).lines)

        # Two cases are separated by a line, in which the middle of the brace is drawn.
        if length(rows) == 2 && r == 1 && (left == "{" || right == "}")
            push!(lines, "")
        end
    end

    body = _LatexBox(lines, length(lines) ÷ 2 + 1)

    # Without delimiters, the box is aligned by its first line if it is the expression
    # itself.
    isempty(name) && return _LatexBox(body.lines, 1), i

    return _latex__delimited(left, body, right; space = true), i
end

"""
    _latex__group(text::String) -> String

Return the `text` in parentheses if it has an operator or a space, so that it can be an
operand of a fraction or of a root. Text already in parentheses is not changed.
"""
function _latex__group(text::String)
    text = String(strip(text))

    any(c -> c in _LATEX_OPERATORS, text) || return text
    _latex__is_wrapped(text) && return text

    return "(" * text * ")"
end

"""
    _latex__is_wrapped(text::String) -> Bool

Return whether the whole `text` is inside one pair of parentheses, possibly after a prefix
without operators, such as the sign of a root or the name of a function.
"""
function _latex__is_wrapped(text::String)
    endswith(text, ')') || return false

    start = findfirst('(', text)
    isnothing(start) && return false
    any(c -> c in _LATEX_OPERATORS, SubString(text, 1, prevind(text, start))) &&
        return false

    text = String(SubString(text, start))

    depth = 0

    for (k, c) in enumerate(text)
        c == '(' && (depth += 1)
        c == ')' && (depth -= 1)

        depth == 0 && k < length(text) && return false
    end

    return true
end

"""
    _latex__script(text::String, superscript::Bool) -> String

Return the `text` as a superscript or as a subscript. The Unicode characters are used if
every character has one; otherwise, the text follows `^` or `_`, in parentheses if it has
more than one character.
"""
function _latex__script(text::String, superscript::Bool)
    text = String(strip(text))
    isempty(text) && return ""

    prefix = superscript ? "\\^" : "\\_"
    mapped = String[]

    for c in text
        symbol = get(_LATEX_SYMBOLS, prefix * c, nothing)
        isnothing(symbol) && break
        push!(mapped, symbol)
    end

    length(mapped) == length(text) && return join(mapped)

    mark = superscript ? "^" : "_"

    return length(text) == 1 ? mark * text : mark * "(" * text * ")"
end
