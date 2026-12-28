# Panes

```@meta
CurrentModule = PrettyTerminals
```

A [`Pane`](@ref) is a region of a terminal multiplexer, separate from the current
terminal. What is shown in a pane stays visible while the work continues: a figure, the
documentation of a function, or the state of a computation.

```text
┌──────────────────────────────┬───────────────────┐
│ julia> lines(1:10, rand(10)) │ figures           │
│                              │                   │
│ julia> █                     │   (the figure)    │
│                              │                   │
└──────────────────────────────┴───────────────────┘
```

!!! note

    The supported multiplexer is **rex**, in which a pane is a block.
    Anywhere else, what is sent to a pane is printed in the current terminal; hence, the
    same code works everywhere.

## Showing something in a pane

A pane is passed to [`pretty_terminal`](@ref) in the place of the stream:

```julia
using PrettyTerminals
import PrettyTerminals as PT

pane = PT.Pane("status"; side = :below, ratio = 30)

pretty_terminal(pane, PT.Panel("Running"; title = "Simulation"))
```

The pane is opened by the first output, with the size and the side that were selected, and
the focus stays in the current terminal. The element is rendered with the size of the
pane.

| Keyword  | Meaning                                                    | Default    |
|:---------|:-----------------------------------------------------------|:-----------|
| `side`   | `:auto`, `:right`, `:left`, `:above`, or `:below`.         | `:auto`    |
| `anchor` | What the pane is opened beside.                            | `:current` |
| `ratio`  | Percentage of the terminal that the pane takes.            | `40`       |
| `update` | `:replace` clears the pane first; `:append` keeps it.      | `:replace` |
| `pager`  | Show the content with a pager.                             | `false`    |

With `side = :auto`, the pane is opened where it fits best: to the right if the current
terminal is wider than it is tall, in pixels, and above otherwise.

`isopen(pane)` tells whether the pane is open, `displaysize(pane)` returns its size, and
`close(pane)` closes it. Pressing `q` in the pane, after focusing it, also closes it.

## Opening a pane beside another block

By default, a pane divides the current terminal. The keyword `anchor` selects another block
of the multiplexer, and `side` and `ratio` are then relative to it. For example, if Julia
runs below an editor, this pane is opened to the right of the editor, and the current
terminal keeps its width:

```julia
PT.display_figures!(; pane = PT.Pane("figures"; anchor = :above, side = :right))
```

```text
┌──────────────────────────────┬───────────────────┐
│ (the editor)                 │ figures           │
│                              │                   │
│                              │   (the figure)    │
│                              │                   │
├──────────────────────────────┴───────────────────┤
│ julia> lines(1:10, rand(10))                     │
└──────────────────────────────────────────────────┘
```

The `anchor` can be:

- `:current`, the default: the current terminal.
- `:above`, `:below`, `:left`, or `:right`: the block at that position of the current
  terminal. If there are many, it is the one that shares the longest edge with the current
  terminal, and the panes of the package are used only if there is no other block.
- A string: the block with that label, which can be the name of another pane. In rex, the
  command `rex block rename editor` sets the label of the block in which it runs.
- A vector with many of them, in order of preference: the first one that exists is used.

For example, this pane is opened beside the pane `"docs"` if it is open, and beside the
editor otherwise:

```julia
PT.Pane("figures"; anchor = ["docs", :above])
```

If there is no such block, the pane is opened beside the current terminal. A pane that is
already open is not moved; close it first.

## Reusing a pane

A pane is unique by its name. `PT.Pane("status")` returns the same pane everywhere in the
program; hence, there is no need to keep the object:

```julia
pretty_terminal(PT.Pane("status"), PT.Panel("Done"; title = "Simulation"))
```

With the default `update = :replace`, the new output takes the place of the old one. With
`update = :append`, the pane works as a terminal, and the output is added at its end:

```julia
log = PT.Pane("log"; side = :below, update = :append)

pretty_terminal(log, "Step 1 finished.")
pretty_terminal(log, "Step 2 finished.")
```

A pane that was closed in the multiplexer is opened again by the next output, and a pane
left open by a previous session of Julia is reused.

## Long content

A terminal shows the end of an output that is taller than it. For a text that is read from
its beginning, create the pane with a pager:

```julia
pane = PT.Pane("readme"; pager = true)

pretty_terminal(pane, PT.MarkdownText(read("README.md", String)))
```

The content starts at its top and is scrolled with the keys of the pager after focusing
the pane. Quitting the pager, usually with `q`, closes the pane; it is opened
again the next time that something is shown in it. The pager is `less`, or **TerminalPager.jl** if that package is loaded when the
pane is opened:

```julia
using TerminalPager

pane = PT.Pane("readme"; pager = true)
```

TerminalPager.jl runs in another process of Julia, started in the pane with the packages
of the current session; hence, the pane takes a moment longer to open. A pane with a pager draws the images with half blocks, because the pager does not
pass the graphics of the terminal.

## Documentation to the side

The function [`display_docs!`](@ref) shows every Markdown document that is displayed,
which includes what the help mode of the REPL shows, with a [`MarkdownText`](@ref). By
default, the documents are shown in the current terminal. The keyword `pane` sends them
to a pane instead:

```julia
PT.display_docs!(; pane = "docs")

# help?> sin
```

The documentation of `sin` is shown in the pane `"docs"`, which is created with a pager.
The next request replaces it. `PT.display_docs!()` shows the documents in the current
terminal again, and `PT.display_docs!(false)` restores the usual behavior.

The documents are shown with the theme [`theme__nano`](@ref) of the variant `:default`. The keyword `theme` selects
another one, which can be [derived](@ref "Deriving a theme") from it:

```julia
# The look of the package.
PT.display_docs!(; theme = PT.theme__default)

# Another variant, with numbered lines in the code blocks.
format = PT.MarkdownTextFormat(; code = (; line_numbers = true))

PT.display_docs!(; theme = PT.Theme(PT.theme__nano(:wood); markdown_text_format = format))
```

## Figures to the side

The keyword `pane` of [`display_figures!`](@ref) shows the figures in a pane, see
[Figures in the terminal](@ref):

```julia
using CairoMakie

PT.display_figures!(; pane = "figures")

lines(1:50, cumsum(randn(50)))
```
