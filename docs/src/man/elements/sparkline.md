# Sparkline

```@meta
CurrentModule = PrettyTerminals
```

```@setup sparkline
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Sparkline`](@ref) is a one-line trend of a numeric series. Each value takes one cell;
when the series is longer than the width, consecutive values are averaged.

| Part      | Value                                   |
|:----------|:----------------------------------------|
| `content` | The series.                             |
| `layout`  | Width `Fit()`.                          |
| `format`  | [`SparklineFormat`](@ref): `levels`.    |
| `style`   | [`SparklineStyle`](@ref): `line`.       |

```@example sparkline
series = [sin(t) * exp(-t / 20) for t in 0:0.25:40]

pretty_terminal(
    PT.KeyValue([
        "damped"   => PT.Sparkline(series),
        "averaged" => PT.Sparkline(series; width = PT.Fixed(30)),
        "random"   => PT.Sparkline(rand(30)),
    ]),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl sparkline
PT.default_element_theme(PT.SparklineFormat)
PT.default_element_theme(PT.SparklineStyle)
PT.ascii_element_theme(PT.SparklineFormat)
```

See [`Sparkline`](@ref) for the complete list of keywords.
