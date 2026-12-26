# Bar

```@meta
CurrentModule = PrettyTerminals
```

```@setup bar
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Bar`](@ref) is a static horizontal bar chart of labeled values. The bars are scaled so
that the largest value, or the keyword `maximum`, takes the whole length.

| Part      | Value                                                       |
|:----------|:------------------------------------------------------------|
| `content` | Vector of label => value pairs.                             |
| `layout`  | Width `Fit()`, with bars up to 30 cells.                    |
| `format`  | [`BarFormat`](@ref): `fill`, `fractional`, `show_values`.   |
| `style`   | [`BarStyle`](@ref): `bar`, `label`, `value`.                |
| extra     | `maximum`.                                                  |

```@example bar
pretty_terminal(PT.Bar(["Drag" => 3.2, "SRP" => 0.6, "Gravity gradient" => 4.1, "Magnetic" => 1.9]))
```

```@example bar
pretty_terminal(PT.Bar((; a = 25, b = 50, c = 75); maximum = 100, width = PT.Fixed(40)); unicode = false)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl bar
PT.default_element_theme(PT.BarFormat)
PT.default_element_theme(PT.BarStyle)
PT.ascii_element_theme(PT.BarFormat)
```

See [`Bar`](@ref) for the complete list of keywords.
