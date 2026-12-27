# MarkdownText

```@meta
CurrentModule = PrettyTerminals
```

```@setup markdown_text
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`MarkdownText`](@ref) shows a Markdown document, given as a string or as a parsed
`Markdown.MD`. Each construct is rendered with an element of the package: lists are
[`List`](@ref)s, code blocks are [`Code`](@ref) inside a [`Panel`](@ref), tables are
[`Table`](@ref)s, and admonitions are panels. Their look therefore follows the theme of
those elements.

Headings are [`Heading`](@ref)s. By default they have a bar to their left that gets thinner
with the level: `█` for level 1, `▌` for level 2, and `▎` for the deeper levels.

| Part      | Value                                                        |
|:----------|:-------------------------------------------------------------|
| `content` | The parsed document.                                         |
| `layout`  | Width `Fit()`.                                               |
| `format`  | [`MarkdownTextFormat`](@ref): quote bar, language of the code, and the keywords of the element of each kind of block and of each level of heading. |
| `style`   | [`MarkdownTextStyle`](@ref): faces of the inline constructs and of the quotes. |

````@example markdown_text
markdown = """
# Orbit propagator

The propagator uses the *SGP4* model with **TLE** inputs. Call `propagate!` to advance.

## Steps

1. Parse the TLE.
2. Initialize the propagator:
    - mean elements;
    - drag terms.

> The output frame is TEME.

```julia
r_i, v_i = propagate!(orbp, 60.0)
```

| Quantity | Unit |
|:---------|:-----|
| Position | km   |
| Velocity | km/s |

!!! note
    The time is given in seconds from the epoch.
"""

pretty_terminal(PT.MarkdownText(markdown; width = PT.Fixed(70)))
````

## Headings

The format field `headings` has the keywords of the [`Heading`](@ref) of each level,
starting at level 1, as a tuple of named tuples. Levels beyond its length use its last
entry. The entries are merged level by level with those of the theme and with the
defaults; hence, a level keeps what you do not change, such as its face. An empty `bar`
removes the bar:

```@example markdown_text
headings = "# Title\n\nText.\n\n## Section\n\nText.\n\n### Subsection\n\nText."

lines = ((; bar = "", underline = :double), (; bar = "", underline = :single), (; bar = ""))
rules = ((; rule = :thick), (; bar = "", underline = :thick), (; bar = ""))

pretty_terminal(
    PT.HStack(
        PT.MarkdownText(headings),
        PT.MarkdownText(headings; headings = lines),
        PT.MarkdownText(headings; headings = rules);
        gap = 6,
    ),
)
```

The faces of the headings are in the `style` of each level:

```@example markdown_text
title = PT.HeadingStyle(; text = Face(; foreground = :magenta, weight = :bold))

pretty_terminal(PT.MarkdownText(headings; headings = ((; style = title),)))
```

## Elements of the blocks

Each kind of block is shown with an element of the package, and the format has one field
per kind with the keywords passed to that element, written as a named tuple. They are the
very keywords of the standalone element: its layout, its format, and `style`.

| Field           | Element                                   |
|:----------------|:------------------------------------------|
| `headings`      | [`Heading`](@ref) of each level           |
| `code`          | [`Code`](@ref) of the code blocks         |
| `code_panel`    | [`Panel`](@ref) around the code blocks    |
| `admonition`    | [`Panel`](@ref) of the admonitions        |
| `bullet_list`   | [`List`](@ref) of the bulleted lists      |
| `numbered_list` | [`List`](@ref) of the numbered lists      |
| `table`         | [`Table`](@ref) of the tables             |
| `block_quote`   | Layout of the block quotes                |
| `rule`          | [`Rule`](@ref) of the horizontal rules    |
| `image`         | [`Image`](@ref) of the images             |
| `math`          | [`Math`](@ref) of the expressions in blocks |

For example, the code blocks below are built as
`Panel(Code(...; line_numbers = true); width = Fill(), border = :double)`. With `Fill()`, a
panel takes the width of the document, also inside lists and quotes:

````@example markdown_text
boxes = """
A paragraph that is wider than the boxes below it.

```julia
x = 1
```

!!! note
    Short note.

- first
- second
"""

pretty_terminal(
    PT.MarkdownText(
        boxes;
        code        = (; line_numbers = true),
        code_panel  = (; width = PT.Fill(), border = :double),
        admonition  = (; width = PT.Fixed(30)),
        bullet_list = (; marker = "->"),
    ),
)
````

A misspelled keyword is reported only when the document is rendered, by the element that
receives it.

These fields can be set for every document with a theme. Unlike the other fields, they are
merged keyword by keyword: the keywords of the document are applied over those of the
theme, which are applied over the defaults of the package.

```@example markdown_text
theme = PT.Theme(;
    markdown_text_format = PT.MarkdownTextFormat(;
        code_panel = (; width = PT.Fill(), border = :double),
    ),
)

# The border of the theme is kept; only the width changes.
pretty_terminal(PT.MarkdownText(boxes; code_panel = (; width = PT.Fixed(30))); theme)
```

## Code without a border

A panel can have no border and a background face that covers it entirely, inner padding
included. This shows the code blocks as colored bands:

```@example markdown_text
band = (;
    border        = :none,
    width         = PT.Fill(),
    inner_padding = (; top = 1, bottom = 1, left = 2, right = 2),
    style         = PT.PanelStyle(; background = Face(; background = :bright_black)),
)

pretty_terminal(PT.MarkdownText(boxes; code_panel = band, code_language = :none))
```

## Language of the code blocks

The language of a code block is the title of its panel. With `code_language = :bottom`, it
is shown in the bottom border instead, and with `code_language = :none` it is hidden. A
`title` or `subtitle` given in `code_panel` has precedence:

```@example markdown_text
code = "```julia\nr_i, v_i = propagate!(orbp, 60.0)\n```"

pretty_terminal(
    PT.VStack(
        PT.MarkdownText(code),
        PT.MarkdownText(code; code_language = :bottom),
        PT.MarkdownText(code; code_language = :none),
        PT.MarkdownText(code; code_language = :bottom, code_panel = (; title = "Code"));
    ),
)
```

!!! note

    Julia marks every code block without a language in a docstring as Julia code,
    including tables and diagrams. Hence, a block of Julia code that cannot be parsed
    without errors is shown as a block without a language: it has no highlighting and no
    title.

## Images

A paragraph that has only an image, such as `![Ground track](figures/track.png)`, is shown
as an [`Image`](@ref) with the keywords of the format field `image`. An image inside a
sentence is replaced by its alternative text, and images are never downloaded: one given
by an address is shown as its alternative text.

A title in quotes after the path, as in `![Ground track](figures/track.png "Track of the
first orbit")`, is the caption of the image.

Relative paths are resolved against the keyword `image_root`, or against the current
directory without it:

```julia
document = read("docs/manual.md", String)

pretty_terminal(
    PT.MarkdownText(
        document;
        image_root = "docs",
        image = (; width = PT.Fill(), fit = :natural, alignment = :c, border = :rounded),
    ),
)
```

## Mathematical expressions

Expressions are written in LaTeX. Inside a sentence they go between double backticks or
between dollar signs, and in a block they go in a code block with the language `math` or
between two pairs of dollar signs:

````@example markdown_text
math = raw"""
The energy is $E = mc^2$, the frequency is ``\omega_0``, and it costs $5.

$$
\int_0^\infty e^{-x^2} dx = \frac{\sqrt{\pi}}{2}
$$

```math
\sum_{i=1}^{n} i = \frac{n(n+1)}{2}
```
"""

pretty_terminal(PT.MarkdownText(math; math = (; alignment = :c, width = PT.Fill())))
````

An expression in a block is a [`Math`](@ref) with the keywords of the format field `math`;
hence, it can be a typeset image, see the page of that element. An expression inside a
sentence is always converted to Unicode text, with the face `code` of the style. It has only
one line; hence, a matrix in a sentence is written as `(a, b; c, d)`.

The dollar signs are converted before the document is parsed, which is possible only if
the document is given as a string. A dollar sign is a plain character if it is followed by
a space or by a digit, if it has no pair in the same line, or if it is written as `\$`.
Two dollar signs start a block only at the beginning of a line.

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl markdown_text
PT.default_element_theme(PT.MarkdownTextFormat)
PT.default_element_theme(PT.MarkdownTextStyle)
PT.ascii_element_theme(PT.MarkdownTextFormat)
```

See [`MarkdownText`](@ref) for the complete list of keywords.
