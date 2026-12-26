<p align="center">
  <img src="./docs/src/assets/logo.svg" width="150" title="PrettyTerminals.jl"><br>
</p>

# PrettyTerminals.jl

PrettyTerminals.jl shows information on the terminal in a modern, structured way: panels,
rules, trees, lists, key-value blocks, tables, Markdown, code, bars, live regions, progress
bars, and logs. It belongs to the [PrettyTables.jl](https://github.com/ronisbr/PrettyTables.jl)
ecosystem and follows its conventions.

Every element is an object made of four orthogonal parts, and every element is built from
them in the same way:

| Part      | Answers                              | Example                                   |
|:----------|:-------------------------------------|:------------------------------------------|
| `content` | *What* is shown                      | a string, child elements, a data table    |
| `layout`  | *Where* and *how big* (geometry)     | width, height, padding, margin, alignment |
| `format`  | *Which shapes and characters*        | border shape, tree guides, list markers   |
| `style`   | *Which colors and text attributes*   | one `Face` per part                       |

An element is only a description. Its size is resolved when it is printed, against the
real width available, so elements can be nested freely.

## Installation

```julia
julia> using Pkg

julia> Pkg.add("PrettyTerminals")
```

## Usage

The package exports a single name, `pretty_terminal`. Everything else is public and is
meant to be reached through the module, for which we recommend a short alias:

```julia
using PrettyTerminals
import PrettyTerminals as PT

status = PT.Panel(
    PT.KeyValue(["t" => "120 s", "step" => "0.5 s", "altitude" => "700 km"]);
    title = "Status",
)

pretty_terminal(
    PT.VStack(
        PT.Rule("Orbit"),
        PT.HStack(status, PT.Panel("Nominal"; title = "Mode", height = PT.Fill()); gap = 2);
        width = PT.Fill(),
    ),
)
```

```
──────────────────────────────── Orbit ─────────────────────────────────
╭─ Status ─────────╮  ╭─ Mode ──╮
│ t:        120 s  │  │ Nominal │
│ step:     0.5 s  │  │         │
│ altitude: 700 km │  │         │
╰──────────────────╯  ╰─────────╯
```

Long-running simulations can keep a live area on screen while logs scroll above it:

```julia
using Logging
import PrettyTerminals as PT

n   = 200
t   = Ref(0.0)  # Simulation time [s].
bar = PT.ProgressBar(; total = n, description = "Propagating")

with_logger(PT.PrettyLogger(; time_source = () -> t[])) do
    PT.live() do region
        PT.set_view!(region) do
            PT.VStack(PT.Panel("t = $(t[]) s"; title = "Status"), bar)
        end

        for k in 1:n
            # Replace these two lines with a step of your simulation.
            sleep(0.02)
            t[] += 0.5

            k % 50 == 0 && @info "Checkpoint" k
            PT.next!(bar)
        end
    end
end
```

See the documentation for the complete list of elements, themes, live output, progress
reporting, and logging.

## Scope

PrettyTerminals.jl is an output-only package for terminals. Interactive input (prompts, key
handling, mouse) and other output formats, such as HTML or LaTeX, are out of scope. Tables
are rendered by PrettyTables.jl.

## Julia version

Only the latest stable release of Julia is supported, which is currently the 1.13 series.
The `julia` compatibility bound is raised whenever a new stable release appears.
