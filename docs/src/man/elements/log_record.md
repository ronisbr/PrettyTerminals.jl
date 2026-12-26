# LogRecord

```@meta
CurrentModule = PrettyTerminals
```

```@setup log_record
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
using Dates
```

[`LogRecord`](@ref) shows one log record: time, level, message, and key-value pairs. It is
what [`PrettyLogger`](@ref) prints, and it can be used on its own. The pairs are a
positional argument; the keywords are the layout and format fields, as in every other
element. See [Logging](@ref) for the logger.

| Part      | Value                                                                    |
|:----------|:-------------------------------------------------------------------------|
| `content` | The message.                                                             |
| `layout`  | Width `Fit()`; overflow `:wrap`.                                         |
| `format`  | [`LogFormat`](@ref): arrangement, what is shown, time format, guides.    |
| `style`   | [`LogStyle`](@ref): one face per level and per part.                     |
| extra     | `level`, `pairs`, `time`, `source`.                                      |

```@example log_record
time = DateTime(2026, 1, 1, 12, 0, 1)

pretty_terminal(PT.LogRecord(:info, "Propagation started", ["orbit" => :sso, "step" => 0.5]; time))
```

The arrangements are `:tree` (default), `:inline`, and `:columns`:

```@example log_record
pairs = ["orbit" => :sso, "step" => 0.5]

pretty_terminal(
    PT.VStack(
        PT.LogRecord(:warn, "Eclipse entry", pairs; time, arrangement = :inline),
        PT.LogRecord(:error, "Wheel saturation", pairs; time, source = "Main sim.jl:12", format = PT.log_format__columns),
    ),
)
```

A number given as time, such as a simulation time, is followed by the time unit. A value
that is an element is a nested block under its key:

```@example log_record
pretty_terminal(
    PT.LogRecord(:info, "State", ["mode" => :nominal, "orbit" => PT.KeyValue(["a" => "7000 km", "e" => 0.001])]; time = 120.0),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl log_record
PT.default_element_theme(PT.LogFormat)
PT.default_element_theme(PT.LogStyle)
PT.ascii_element_theme(PT.LogFormat)
```

See [`LogRecord`](@ref) for the complete list of keywords.
