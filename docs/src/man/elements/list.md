# List

```@meta
CurrentModule = PrettyTerminals
```

```@setup list
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`List`](@ref) shows items preceded by markers. Items are strings or elements, and a
vector inside the items becomes a nested list.

| Part      | Value                                       |
|:----------|:--------------------------------------------|
| `content` | Vector of elements.                         |
| `layout`  | Width `Fit()`.                              |
| `format`  | [`ListFormat`](@ref): `marker`, `indent`.   |
| `style`   | [`ListStyle`](@ref): `marker`, `item`.      |

```@example list
items = ["Position", "Velocity", ["Inertial", "Rotating"], "Attitude"]

pretty_terminal(
    PT.HStack(
        PT.List(items),
        PT.List(items; marker = :number),
        PT.List(items; marker = :alpha);
        gap = 4,
    ),
)
```

In a numbered list, nested numbered lists carry the number of the item above them. The
marker can also be Roman numerals or any string:

```@example list
pretty_terminal(PT.HStack(PT.List(items; marker = :roman), PT.List(items; marker = "->"); gap = 4))
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl list
PT.default_element_theme(PT.ListFormat)
PT.default_element_theme(PT.ListStyle)
```

See [`List`](@ref) for the complete list of keywords.
