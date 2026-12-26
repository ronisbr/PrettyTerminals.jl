# Table

```@meta
CurrentModule = PrettyTerminals
```

```@setup table
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Table`](@ref) shows anything that PrettyTables.jl can print, rendered by its text back
end at the width negotiated by the layout. Columns that do not fit are cut with a
continuation mark.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | The data.                                                      |
| `layout`  | Width `Fit()`.                                                 |
| `format`  | `PrettyTables.TableFormat` or `PrettyTables.TextTableFormat`.  |
| `style`   | `PrettyTables.TableStyle` or `PrettyTables.TextTableStyle`.    |
| extra     | `options`: the keywords forwarded to `pretty_table`.           |

```@example table
data = ["Position" 7000.0 "km"; "Velocity" 7.5 "km/s"; "Inclination" 98.2 "°"]

pretty_terminal(
    PT.Panel(
        PT.Table(data; column_labels = ["Quantity", "Value", "Unit"], alignment = [:l, :r, :l]);
        title = "Orbit",
    ),
)
```

!!! note

    `Table` does not accept flat layout or format keywords, because names such as
    `alignment` already have a meaning in `pretty_table`. Pass the geometry in `layout`;
    every other keyword is forwarded unchanged.

```@example table
pretty_terminal(PT.Table(rand(3, 12); layout = PT.Layout(; width = PT.Fixed(60))))
```


See [`Table`](@ref) for the complete list of keywords.
