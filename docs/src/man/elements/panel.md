# Panel

```@meta
CurrentModule = PrettyTerminals
```

```@setup panel
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Panel`](@ref) draws a border, with optional title and subtitle, around one element. It
is the only element that draws borders.

| Part      | Value                                                                              |
|:----------|:-----------------------------------------------------------------------------------|
| `content` | One element.                                                                       |
| `layout`  | Width `Fit()`. The alignment places the content inside the border.                 |
| `format`  | [`PanelFormat`](@ref): `border`, `title_alignment`, `subtitle_alignment`, `inner_padding`. |
| `style`   | [`PanelStyle`](@ref): `border`, `title`, `subtitle`.                               |
| extra     | `title`, `subtitle`.                                                               |

```@example panel
pretty_terminal(PT.Panel("Content"; title = "Title", subtitle = "Subtitle", width = PT.Fixed(36)))
```

The borders are `:rounded` (default), `:single`, `:double`, `:thick`, `:ascii`, and
`:none`:

```@example panel
panels = [PT.Panel(":$b"; border = b, width = PT.Fixed(12)) for b in (:rounded, :single, :double, :thick, :ascii)]

pretty_terminal(PT.HStack(panels...; gap = 1))
```

The space between the border and the content is the format field `inner_padding`, whose
default is one column on each side:

```@example panel
pretty_terminal(
    PT.HStack(
        PT.Panel("default"),
        PT.Panel("tight"; inner_padding = (;)),
        PT.Panel("roomy"; inner_padding = (; top = 1, bottom = 1, left = 3, right = 3));
        gap = 1,
    ),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl panel
PT.default_element_theme(PT.PanelFormat)
PT.default_element_theme(PT.PanelStyle)
PT.ascii_element_theme(PT.PanelFormat)
```

See [`Panel`](@ref) for the complete list of keywords.
