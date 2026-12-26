# ProgressLine

```@meta
CurrentModule = PrettyTerminals
```

```@setup progress_line
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
using Dates
```

[`ProgressLine`](@ref) shows the progress of some work in one line. It is the immutable
element that a [`ProgressBar`](@ref) or a [`Spinner`](@ref) becomes for each frame, and it
can also be used on its own. See [Progress](@ref) for the states.

| Part      | Value                                                        |
|:----------|:-------------------------------------------------------------|
| `content` | The values: description, count, total, elapsed time, done.   |
| `layout`  | Width `Fill(1)`.                                             |
| `format`  | [`ProgressFormat`](@ref): columns, bar and spinner shapes.   |
| `style`   | [`ProgressStyle`](@ref): one face per column.                |

```@example progress_line
pretty_terminal(
    PT.ProgressLine(; description = "Propagating", count = 58, total = 100, elapsed = 12, width = PT.Fixed(64)),
)
```

The columns are `:spinner`, `:description`, `:bar`, `:percentage`, `:count`, `:elapsed`,
and `:eta`. Columns that need the total are omitted when the total is unknown:

```@example progress_line
pretty_terminal(
    PT.VStack(
        PT.ProgressLine(; description = "Custom", count = 58, total = 100, elapsed = 12, columns = [:description, :count, :bar, :eta]),
        PT.ProgressLine(; description = "Loading", elapsed = 3.4),
        PT.ProgressLine(; description = "Done", count = 100, total = 100, elapsed = 75, done = true);
        width = PT.Fixed(64),
    ),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl progress_line
PT.default_element_theme(PT.ProgressFormat)
PT.default_element_theme(PT.ProgressStyle)
PT.ascii_element_theme(PT.ProgressFormat)
```

See [`ProgressLine`](@ref) for the complete list of keywords.
