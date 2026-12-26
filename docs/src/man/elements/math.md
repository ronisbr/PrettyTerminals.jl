# Math

```@meta
CurrentModule = PrettyTerminals
```

```@setup math
using PrettyTerminals
import PrettyTerminals as PT
import StyledStrings: Face
```

[`Math`](@ref) shows a mathematical expression written in LaTeX. It is shown as Unicode
text, or as a typeset image on the terminals that draw images.

| Part      | Value                                                        |
|:----------|:-------------------------------------------------------------|
| `content` | The LaTeX source.                                            |
| `layout`  | Width `Fit()`; overflow `:wrap`.                             |
| `format`  | [`MathFormat`](@ref): `render`, `scale`.                     |
| `style`   | [`MathStyle`](@ref): `text`.                                 |

```@example math
pretty_terminal(PT.Math(raw"\int_0^\infty e^{-x^2} dx = \frac{\sqrt{\pi}}{2}"))
```

## Unicode text

The expression is converted to text:

- symbols and Greek letters become their characters;
- subscripts and superscripts use the Unicode ones when all their characters exist, and
  follow `_` or `^` otherwise;
- fractions are written with `/`, and roots with `√`, with parentheses where needed;
- `\mathbb`, `\mathbf`, `\mathcal`, and `\mathfrak` select the characters of those
  alphabets, and accents such as `\hat`, `\vec`, and `\dot` are combined with their letter;
- commands that are not known are kept as they are.

```@example math
expressions = [
    raw"E = mc^2",
    raw"x_{n+1} = x_n - \frac{f(x_n)}{f'(x_n)}",
    raw"\sum_{i=1}^{n} i = \frac{n(n+1)}{2}",
    raw"\mathbf{A}\vec{x} = \hat{b}",
    raw"\vec{x} \in \mathbb{R}^n",
    raw"\lim_{x \to 0} \frac{\sin x}{x} = 1",
    raw"e^{i\pi} + 1 = 0",
]

pretty_terminal(PT.KeyValue([s => PT.Math(s) for s in expressions]))
```

Fractions, roots, and sums are written in one line; hence, large expressions are harder
to read than their typeset version.

### Matrices and other environments

The environments are arranged in rows and columns, and the text beside them is in their
middle line. The delimiters are as tall as the content, also those written with `\left`
and `\right`:

```@example math
pretty_terminal(
    PT.Math(
        raw"""
        A = \begin{bmatrix}
            1 & 0 & 0 \\
            0 & \cos\theta & -\sin\theta \\
            0 & \sin\theta & \cos\theta
        \end{bmatrix}""",
    ),
)
```

```@example math
pretty_terminal(
    PT.VStack(
        PT.Math(
            raw"""
            \begin{pmatrix} t' \\ x' \end{pmatrix} =
            \gamma \begin{pmatrix} 1 & -\beta \\ -\beta & 1 \end{pmatrix}
            \begin{pmatrix} t \\ x \end{pmatrix}""",
        ),
        PT.Math(raw"\begin{vmatrix} a & b \\ c & d \end{vmatrix} = ad - bc"),
        PT.Math(
            raw"|x| = \begin{cases} x & \text{if } x \geq 0 \\ -x & \text{otherwise} \end{cases}",
        ),
        PT.Math(raw"\begin{aligned} x + y &= 10 \\ 2x &= 4 + y \end{aligned}");
        gap = 1,
    ),
)
```

| Environment                         | Arrangement                                    |
|:------------------------------------|:-----------------------------------------------|
| `matrix`, `smallmatrix`             | Centered columns, no delimiters                |
| `pmatrix`, `bmatrix`, `Bmatrix`     | Centered columns between `( )`, `[ ]`, `{ }`   |
| `vmatrix`, `Vmatrix`                | Centered columns between single or double bars |
| `array`                             | Columns aligned as in its specification        |
| `cases`                             | Columns that start at the left, after a brace  |
| `aligned`, `align`, and the others  | Rows aligned at each `&`                       |

An expression with several lines is never wrapped: it is cut if it is wider than the
available width. Inside a sentence of a Markdown document, an expression has only one
line; hence, the rows of an environment are separated by `;` and their cells by `,`, as in
`(cos θ, -sin θ; sin θ, cos θ)`.

## Typeset images

If the output draws images with a protocol of the terminal, see [`Image`](@ref), and the
packages **NodeJS_22_jll.jl** and **resvg_jll.jl** are loaded, the expression is typeset
with [MathJax](https://www.mathjax.org) and shown as an image:

```julia
using PrettyTerminals, NodeJS_22_jll, resvg_jll

pretty_terminal(PT.Math(raw"\int_0^\infty e^{-x^2} dx = \frac{\sqrt{\pi}}{2}"))
```

![Typeset expression](../../assets/math_typeset.png)

Those two packages only provide the programs that run MathJax and convert its result to an
image. MathJax itself is downloaded when an expression is typeset for the first time.
It supports the mathematics of LaTeX and of the package `amsmath`, including environments
such as `pmatrix`, `cases`, and `aligned`, but it is not a LaTeX installation: other
LaTeX packages are not available.

### Cache

Typesetting takes a fraction of a second for each rendering; hence, the images are kept
in a scratch space of the package. Each image is identified by a checksum of the
expression, of its color, and of the engine. An expression is typeset only when its image
is not there, and a message is logged before that happens:

```
[ Info: Typesetting 5 equations...
```

All the expressions of what is being shown are typeset together. Nothing is logged when
every image is found. [`clear_math_cache!`](@ref) removes the images:

```julia
PT.clear_math_cache!()
```

### When the text is used instead

The Unicode text is used whenever the image is not possible:

- the output is not a terminal with kitty or iTerm2 graphics, which includes strings,
  files, and live regions. Half blocks are never used, because their resolution is too low
  for an expression;
- the expression is not valid LaTeX;
- the image is wider than the available width;
- MathJax could not be downloaded or run, in which case a warning is logged once.

The color of the image is the foreground color of the face `text`, if it is one of the 16
named colors or an RGB color. A named color is drawn with a fixed value, which can differ
a little from the palette of your terminal.

## Size of the image

The format field `scale` is the size of the font of the image with respect to the text of
the terminal. By default it is `2`: a simple expression takes two lines of the terminal.
With `1`, it takes one line, as the text around it:

```julia
PT.Math(raw"E = mc^2")               # Two lines.
PT.Math(raw"E = mc^2"; scale = 1)    # One line.
PT.Math(raw"E = mc^2"; scale = 3)    # Three lines.
```

The image is as tall as what it shows, rounded up to whole lines. Hence, a fraction or an
integral takes more lines than a simple expression with the same scale.

A theme sets the scale of every expression, including those of a
[`MarkdownText`](@ref) and of the documentation shown by [`display_docs!`](@ref):

```julia
theme = PT.Theme(PT.theme__nano(); math_format = PT.MathFormat(; scale = 1.5))

PT.display_docs!(; theme)
```

The scale has no effect on an expression shown as text.

## Choosing how it is shown

The format field `render` selects the way:

| `render`   | Result                                              |
|:-----------|:----------------------------------------------------|
| `:auto`    | Image if possible, and Unicode text otherwise       |
| `:image`   | The same as `:auto`                                 |
| `:unicode` | Always Unicode text                                 |
| `:source`  | The LaTeX source                                    |

```@example math
source = raw"\frac{a + b}{2}"

pretty_terminal(
    PT.KeyValue([
        ":unicode" => PT.Math(source; render = :unicode),
        ":source"  => PT.Math(source; render = :source),
    ]),
)
```

Without Unicode support, the source is always shown.

## Style

```@example math
style = PT.MathStyle(; text = Face(; foreground = :magenta, weight = :bold))

pretty_terminal(PT.Panel(PT.Math("E = mc^2"; style); title = "Energy"); color = true)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl math
PT.default_element_theme(PT.MathFormat)
PT.default_element_theme(PT.MathStyle)
```

See [`Math`](@ref) for the complete list of keywords.
