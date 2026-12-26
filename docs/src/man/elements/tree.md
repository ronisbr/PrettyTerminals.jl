# Tree

```@meta
CurrentModule = PrettyTerminals
```

```@setup tree
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Tree`](@ref) shows hierarchical data with guide lines. The data is a
[`TreeNode`](@ref), whose label can be a string or any element and whose children are
nodes or labels.

| Part      | Value                                       |
|:----------|:--------------------------------------------|
| `content` | The root [`TreeNode`](@ref).                |
| `layout`  | Width `Fit()`.                              |
| `format`  | [`TreeFormat`](@ref): `guides`, `indent`.   |
| `style`   | [`TreeStyle`](@ref): `guide`, `label`.      |

```@example tree
root = PT.TreeNode(
    "src",
    [
        PT.TreeNode("text", ["wrap.jl", "crop.jl"]),
        PT.TreeNode(PT.Badge("new"; format = PT.badge_format__brackets), ["live.jl"]),
        "types.jl",
    ],
)

pretty_terminal(PT.HStack(PT.Tree(root), PT.Tree(root; guides = :rounded, indent = 4); gap = 6))
```

The guide sets are `:single` (default), `:rounded`, `:thick`, `:double`, and `:ascii`.

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:
The last line is the ASCII counterpart applied when the terminal does not support Unicode.


```@repl tree
PT.default_element_theme(PT.TreeFormat)
PT.default_element_theme(PT.TreeStyle)
PT.ascii_element_theme(PT.TreeFormat)
```

See [`Tree`](@ref) for the complete list of keywords.
