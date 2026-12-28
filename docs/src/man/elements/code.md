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
`"julia"`, `"julia-repl"`, or `"jldoctest"`.

| Part      | Value                                                       |
|:----------|:------------------------------------------------------------|
| `content` | The source code.                                            |
| `layout`  | Width `Fit()`; overflow `:ellipsis`.                        |
| `format`  | [`CodeFormat`](@ref): `line_numbers`, `tab_width`.          |
| `style`   | [`CodeStyle`](@ref): `line_number`, `background`, `syntax`. |
| extra     | `language`.                                                 |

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

## Syntax highlighting

With `"julia-repl"` and `"jldoctest"`, the prompts and the commands are highlighted, and the
outputs are not changed:

```@example code
session = """
julia> orbp = Propagators.init(Val(:SGP4), tle);

julia> r_i, v_i = propagate!(orbp, 60.0) # One minute.
([7100.2, 12.5, 3.1], [0.0, 7.4, 1.2])"""

pretty_terminal(PT.Code(session; language = "julia-repl"))
```

The colors are those of the REPL of Julia. To change them in both places, configure the
faces in the file `~/.julia/config/faces.toml`:

```toml
[julia_funcall]
foreground = "blue"

[julia_type]
foreground = "yellow"
```

To change them only here, set the field `syntax` of [`CodeStyle`](@ref), whose keywords are
the names of the same faces:

```@example code
style = PT.CodeStyle(; syntax = (; julia_keyword = Face(; foreground = :blue)))

pretty_terminal(PT.Code(source; language = "julia", style))
```

A face also applies to those that inherit from it in Julia: `julia_string` changes the
characters as well. The names are listed by `StyledStrings.jl` and
`JuliaSyntaxHighlighting.jl`.

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl code
PT.default_element_theme(PT.CodeFormat)
PT.default_element_theme(PT.CodeStyle)
```

See [`Code`](@ref) for the complete list of keywords.
