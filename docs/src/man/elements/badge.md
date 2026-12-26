# Badge

```@meta
CurrentModule = PrettyTerminals
```

```@setup badge
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Badge`](@ref) is a one-line inline tag.

| Part      | Value                                                            |
|:----------|:-----------------------------------------------------------------|
| `content` | The text.                                                        |
| `layout`  | Width `Fit()`.                                                   |
| `format`  | [`BadgeFormat`](@ref): `left_cap`, `right_cap`, `inner_padding`. |
| `style`   | [`BadgeStyle`](@ref): `badge`.                                   |

The default format relies on the face to stand out; `badge_format__brackets` is readable
without colors.

```@example badge
pretty_terminal(
    PT.HStack(
        PT.Badge("PASS"; style = PT.BadgeStyle(; badge = Face(; foreground = :black, background = :green))),
        PT.Badge("FAIL"; style = PT.BadgeStyle(; badge = Face(; foreground = :white, background = :red))),
        PT.Badge("SKIP"; format = PT.badge_format__brackets);
        gap = 1,
    ),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl badge
PT.default_element_theme(PT.BadgeFormat)
PT.default_element_theme(PT.BadgeStyle)
```

See [`Badge`](@ref) for the complete list of keywords.
