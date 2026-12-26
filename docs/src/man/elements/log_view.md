# LogView

```@meta
CurrentModule = PrettyTerminals
```

```@setup log_view
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
using Dates
```

[`LogView`](@ref) is a pane with the latest log records, for dashboards in which the log
shares the live region with other elements. It is created from a [`LogBuffer`](@ref) or
from a vector of records, and it is an immutable snapshot: the view of a live region
creates a new one for each frame. See [Logging](@ref) for the complete picture.

| Part      | Value                                                      |
|:----------|:-----------------------------------------------------------|
| `content` | Vector of records, from the oldest to the newest.          |
| `layout`  | Width `Fill(1)`; height `Fixed(8)`.                        |
| `format`  | `nothing`. Each record has its own format.                 |
| `style`   | `nothing`. Each record has its own style.                  |

```@example log_view
buffer = PT.LogBuffer(100)

for k in 1:8
    push!(buffer, PT.LogRecord(:info, "Step $k done"; time = 0.5k))
end

pretty_terminal(PT.Panel(PT.LogView(buffer; height = PT.Fixed(4)); title = "Log", width = PT.Fixed(44)))
```

The pane shows the latest records that fit in its height, from the oldest to the newest.
With fewer records than lines, the blank lines are at the bottom:

```@example log_view
pretty_terminal(PT.Panel(PT.LogView(collect(buffer)[1:2]; height = PT.Fixed(4)); title = "Log", width = PT.Fixed(44)))
```

See [`LogView`](@ref) for the complete list of keywords.
