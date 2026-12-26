# Grid

```@meta
CurrentModule = PrettyTerminals
```

```@setup grid
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Grid`](@ref) places a matrix of children in rows and columns that share sizes. The
keyword `columns` gives the size of each column, which is distributed exactly as in an
`HStack`.

| Part      | Value                                           |
|:----------|:------------------------------------------------|
| `content` | Matrix of elements.                             |
| `layout`  | Width `Fit()`; `gap` as `(; rows, columns)`.    |
| `format`  | `nothing`.                                      |
| `style`   | `nothing`.                                      |
| extra     | `columns`.                                      |

```@example grid
cell(text) = PT.Panel(text; width = PT.Fill(), height = PT.Fill())

pretty_terminal(
    PT.Grid(
        [cell("position") cell("velocity\n[km/s]"); cell("attitude") cell("rate")];
        columns = [PT.Fixed(16), PT.Fill()],
        gap = (; columns = 1),
        width = PT.Fixed(44),
    ),
)
```


See [`Grid`](@ref) for the complete list of keywords.
