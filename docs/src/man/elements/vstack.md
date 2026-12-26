# VStack

```@meta
CurrentModule = PrettyTerminals
```

```@setup vstack
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`VStack`](@ref) places its children on top of each other. Each child receives the inner
width of the stack.

| Part      | Value                                                  |
|:----------|:-------------------------------------------------------|
| `content` | Vector of elements.                                    |
| `layout`  | Width `Fit()`; `gap` in lines.                         |
| `format`  | [`VStackFormat`](@ref): `divider`, `cross_alignment`.  |
| `style`   | [`VStackStyle`](@ref): `divider`.                      |

```@example vstack
b = PT.Panel("b")

pretty_terminal(PT.VStack("first", b, "a longer last line"; gap = 1, cross_alignment = :c))
```

A stack fits its content by default, so a rule inside it is as wide as the widest sibling.
Give the stack a width to make it larger:

```@example vstack
content = (PT.Rule("Title"), "Some text below the rule.")

pretty_terminal(PT.VStack(PT.VStack(content...), PT.VStack(content...; width = PT.Fixed(50)); gap = 1))
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl vstack
PT.default_element_theme(PT.VStackFormat)
PT.default_element_theme(PT.VStackStyle)
PT.ascii_element_theme(PT.VStackFormat)
```

See [`VStack`](@ref) for the complete list of keywords.
