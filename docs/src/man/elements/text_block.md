# TextBlock

```@meta
CurrentModule = PrettyTerminals
```

```@setup text_block
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`TextBlock`](@ref) shows text, which wraps by default. Strings given as content to other
elements are converted to it.

| Part      | Value                                     |
|:----------|:------------------------------------------|
| `content` | The text.                                 |
| `layout`  | Width `Fit()`; overflow `:wrap`.          |
| `format`  | `nothing`.                                |
| `style`   | [`TextBlockStyle`](@ref): `text`.         |

```@example text_block
text = "The quick brown fox jumps over the lazy dog. "^2

pretty_terminal(PT.TextBlock(text; width = PT.Fixed(36), alignment = :c))
```

Text can carry its own styling. The face of the style goes beneath it, so explicit styling
in the content wins:

```@example text_block
pretty_terminal(
    PT.TextBlock(
        styled"Default face with an {red:explicit} word.";
        style = PT.TextBlockStyle(; text = Face(; slant = :italic)),
    ),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl text_block
PT.default_element_theme(PT.TextBlockStyle)
```

See [`TextBlock`](@ref) for the complete list of keywords.
