# Gauge

```@meta
CurrentModule = PrettyTerminals
```

```@setup gauge
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Gauge`](@ref) shows a ratio between 0 and 1. It fills the width by default and is the
visual used by progress bars.

| Part      | Value                                                                       |
|:----------|:----------------------------------------------------------------------------|
| `content` | The ratio.                                                                  |
| `layout`  | Width `Fill(1)`.                                                            |
| `format`  | [`GaugeFormat`](@ref): `filled`, `track`, `track_start`, `show_percentage`. |
| `style`   | [`GaugeStyle`](@ref): `filled`, `track`, `label`.                           |
| extra     | `label`.                                                                    |

```@example gauge
pretty_terminal(
    PT.VStack(
        PT.Gauge(0.58; label = "Disk  "),
        PT.Gauge(0.91; label = "Memory", format = PT.gauge_format__blocks),
        PT.Gauge(0.25; label = "CPU   ", format = PT.gauge_format__ascii);
        width = PT.Fixed(50),
    ),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl gauge
PT.default_element_theme(PT.GaugeFormat)
PT.default_element_theme(PT.GaugeStyle)
PT.ascii_element_theme(PT.GaugeFormat)
```

See [`Gauge`](@ref) for the complete list of keywords.
