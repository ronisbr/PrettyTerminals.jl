# HStack

```@meta
CurrentModule = PrettyTerminals
```

```@setup hstack
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`HStack`](@ref) places its children side by side. The width is distributed as described
in [Layout and Sizes](@ref), and the children are made equally tall.

| Part      | Value                                                  |
|:----------|:-------------------------------------------------------|
| `content` | Vector of elements.                                    |
| `layout`  | Width `Fit()`; `gap` in columns.                       |
| `format`  | [`HStackFormat`](@ref): `divider`, `cross_alignment`.  |
| `style`   | [`HStackStyle`](@ref): `divider`.                      |

```@example hstack
a = PT.Panel("A\nB\nC")
b = PT.Panel("b")

pretty_terminal(PT.HStack(a, b; gap = 2))
```

`cross_alignment` places the children that are shorter than the stack, and `divider` draws
a line centered in the gap:

```@example hstack
pretty_terminal(PT.HStack(a, b, "text"; gap = 3, divider = :single, cross_alignment = :m))
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl hstack
PT.default_element_theme(PT.HStackFormat)
PT.default_element_theme(PT.HStackStyle)
PT.ascii_element_theme(PT.HStackFormat)
```

See [`HStack`](@ref) for the complete list of keywords.
