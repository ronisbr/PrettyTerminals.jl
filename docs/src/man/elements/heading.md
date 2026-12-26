# Heading

```@meta
CurrentModule = PrettyTerminals
```

```@setup heading
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Heading`](@ref) shows the title of a section. It is plain bold text by default, and can
have a bar to its left, a line under it, or be embedded in a rule. It is also the element
behind the headings of [`MarkdownText`](@ref).

| Part      | Value                                                        |
|:----------|:-------------------------------------------------------------|
| `content` | The text.                                                    |
| `layout`  | Width `Fit()`, or `Fill(1)` if `rule` is set.                |
| `format`  | [`HeadingFormat`](@ref): `bar`, `underline`, `rule`, `inner_padding`. |
| `style`   | [`HeadingStyle`](@ref): `text`, `bar`, `line`, `background`. |

```@example heading
pretty_terminal(
    PT.VStack(
        PT.Heading("Plain"),
        PT.Heading("With a bar"; bar = "█"),
        PT.Heading("Underlined"; underline = :double),
        PT.Heading("Bar and underline"; bar = "▌", underline = :single),
        PT.Heading("In a rule"; rule = :thick);
        gap = 1,
        width = PT.Fixed(40),
    ),
)
```

The bar is any text, and it is repeated on every line of a heading that is wrapped. The
underline is as wide as the text. A heading in a rule takes the available width; if `rule`
comes from a theme instead of the element, pass `width = PT.Fill()`.

The bar and the line use the face of the text unless they have their own:

```@example heading
pretty_terminal(
    PT.Heading(
        "Orbit propagator";
        bar       = "█",
        underline = :single,
        style     = PT.HeadingStyle(;
            text = Face(; foreground = :blue, weight = :bold),
            bar  = Face(; foreground = :red),
            line = Face(; foreground = :bright_black),
        ),
    ),
)
```

## Bands

The face `background` of the style is applied beneath the whole heading, up to the width
of the element. With `width = PT.Fill()`, the heading is a band that crosses the available
space. The format field `inner_padding` is space that belongs to the heading; hence, it is
covered by the background, unlike the padding of the layout. The `alignment` of the layout
places the text inside the band:

```@example heading
band = PT.HeadingStyle(;
    text       = Face(; weight = :bold),
    background = Face(; background = :blue),
)

pretty_terminal(
    PT.VStack(
        PT.Heading("One line"; width = PT.Fill(), inner_padding = (; left = 2), style = band),
        PT.Heading(
            "Three lines";
            width         = PT.Fill(),
            inner_padding = (; left = 2, top = 1, bottom = 1),
            style         = band,
        ),
        PT.Heading("Centered"; width = PT.Fill(), alignment = :c, style = band),
        PT.Heading("As wide as the text"; inner_padding = (; left = 1, right = 1), style = band);
        gap = 1,
        width = PT.Fixed(50),
    ),
)
```

Without Unicode, the underlines are drawn with `=` and `-`, and a bar that is not ASCII
becomes `#` for a full block and `|` otherwise:

```@example heading
pretty_terminal(PT.Heading("Orbit propagator"; bar = "█", underline = :double); unicode = false)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl heading
PT.default_element_theme(PT.HeadingFormat)
PT.default_element_theme(PT.HeadingStyle)
```

See [`Heading`](@ref) for the complete list of keywords.
