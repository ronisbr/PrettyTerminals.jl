# Code

```@meta
CurrentModule = PrettyTerminals
```

```@setup code
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Code`](@ref) shows source code. Long lines are cut with a continuation mark by default;
set `overflow = :wrap` to wrap them. Julia code is highlighted when `language` is
`"julia"`.

| Part      | Value                                               |
|:----------|:----------------------------------------------------|
| `content` | The source code.                                    |
| `layout`  | Width `Fit()`; overflow `:ellipsis`.                |
| `format`  | [`CodeFormat`](@ref): `line_numbers`, `tab_width`.  |
| `style`   | [`CodeStyle`](@ref): `line_number`, `background`.   |
| extra     | `language`.                                         |

```@example code
source = """
function propagate!(orbp, Δt::Number)
    # Advance the mean elements and convert to the inertial frame.
    r_i, v_i = sgp4!(orbp.sgp4d, Δt / 60)
    return r_i, v_i
end"""

pretty_terminal(PT.Panel(PT.Code(source; language = "julia", line_numbers = true); title = "sgp4.jl"))
```

```@example code
pretty_terminal(PT.Code(source; width = PT.Fixed(40)))
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl code
PT.default_element_theme(PT.CodeFormat)
PT.default_element_theme(PT.CodeStyle)
```

See [`Code`](@ref) for the complete list of keywords.
