# Rule

```@meta
CurrentModule = PrettyTerminals
```

```@setup rule
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Rule`](@ref) draws a horizontal line with an optional title. It fills the width by
default.

| Part      | Value                                               |
|:----------|:----------------------------------------------------|
| `content` | The title or `nothing`.                             |
| `layout`  | Width `Fill(1)`.                                    |
| `format`  | [`RuleFormat`](@ref): `line`, `title_alignment`.    |
| `style`   | [`RuleStyle`](@ref): `line`, `title`.               |

```@example rule
pretty_terminal(
    PT.VStack(
        PT.Rule(),
        PT.Rule("Left"),
        PT.Rule("Centered"; title_alignment = :c, line = :double),
        PT.Rule("Right"; title_alignment = :r, line = :thick);
        width = PT.Fixed(50),
    ),
)
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl rule
PT.default_element_theme(PT.RuleFormat)
PT.default_element_theme(PT.RuleStyle)
PT.ascii_element_theme(PT.RuleFormat)
```

See [`Rule`](@ref) for the complete list of keywords.
