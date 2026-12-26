# KeyValue

```@meta
CurrentModule = PrettyTerminals
```

```@setup key_value
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`KeyValue`](@ref) shows pairs with the keys aligned in a column. It accepts a vector of
pairs, a `NamedTuple`, or a dictionary. Values can be elements; values of other types are
shown with their compact text representation.

| Part      | Value                                                  |
|:----------|:-------------------------------------------------------|
| `content` | Vector of key => element pairs.                        |
| `layout`  | Width `Fit()`.                                         |
| `format`  | [`KeyValueFormat`](@ref): `separator`, `key_alignment`. |
| `style`   | [`KeyValueStyle`](@ref): `key`, `separator`, `value`.  |

```@example key_value
pairs = ["t" => 120.0, "step" => 0.5, "frame" => :J2000, "status" => PT.Badge("OK")]

pretty_terminal(
    PT.HStack(PT.KeyValue(pairs), PT.KeyValue(pairs; key_alignment = :r, separator = " ="); gap = 6),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl key_value
PT.default_element_theme(PT.KeyValueFormat)
PT.default_element_theme(PT.KeyValueStyle)
```

See [`KeyValue`](@ref) for the complete list of keywords.
