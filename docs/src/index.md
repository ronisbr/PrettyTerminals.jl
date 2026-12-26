# PrettyTerminals.jl

```@meta
CurrentModule = PrettyTerminals
```

```@setup index
using PrettyTerminals
import PrettyTerminals as PT
```

PrettyTerminals.jl shows information on the terminal in a modern, structured way: panels,
rules, trees, lists, key-value blocks, tables, Markdown, code, bars, live regions, progress
bars, and logs. It belongs to the
[PrettyTables.jl](https://github.com/ronisbr/PrettyTables.jl) ecosystem and follows its
conventions.

```@example index
status = PT.Panel(
    PT.KeyValue(["t" => "120 s", "step" => "0.5 s", "altitude" => "700 km"]);
    title = "Status",
)

tree = PT.Tree(PT.TreeNode("sim", [PT.TreeNode("orbit", ["sgp4"]), "attitude"]))

pretty_terminal(
    PT.VStack(
        PT.Rule("Simulation"),
        PT.HStack(status, PT.Panel(tree; title = "Models", height = PT.Fill()); gap = 2),
        PT.Gauge(0.58; label = "Progress");
        width = PT.Fixed(60),
    ),
)
```

## The idea

Every element is an object made of four orthogonal parts, and every element is built from
them in the same way:

| Part      | Answers                            | Example                                   |
|:----------|:-----------------------------------|:------------------------------------------|
| `content` | *What* is shown                    | a string, child elements, a data table    |
| `layout`  | *Where* and *how big* (geometry)   | width, height, padding, margin, alignment |
| `format`  | *Which shapes and characters*      | border shape, tree guides, list markers   |
| `style`   | *Which colors and text attributes* | one `Face` per part                       |

An element is only a description. Its size is resolved when it is printed, against the
real width available. Hence, any element can be sized, padded, aligned, nested, and themed
by the same rules.

## Features

- **Elements**: text, panels, rules, spacers, horizontal and vertical stacks, grids,
  trees, lists, key-value blocks, badges, tables, Markdown, code, bar charts, gauges, and
  sparklines.
- **Uniform layout**: `Fixed`, `Fit`, `Fill`, and `Fraction` sizes with a deterministic
  solver, padding, margin, alignment, and overflow handling shared by all the elements.
- **Styling** based on StyledStrings.jl: faces, `styled"…"` text, and themes.
- **Live output**: a region redrawn in place, with permanent output printed above it.
- **Progress** bars and spinners, including the records of ProgressLogging.jl.
- **Logging**: a logger for the standard macros with structured, readable records and
  support for simulation time.
- **Graceful degradation**: clean text when piped to a file, ASCII shapes when the
  terminal does not support Unicode.

## Installation

```julia-repl
julia> using Pkg

julia> Pkg.add("PrettyTerminals")
```

## Scope

PrettyTerminals.jl is an output-only package for terminals. Interactive input (prompts,
key handling, mouse) and other output formats, such as HTML or LaTeX, are out of scope.
Tables are rendered by PrettyTables.jl.

Only the latest stable release of Julia is supported. The `julia` compatibility bound is
raised whenever a new stable release appears.
