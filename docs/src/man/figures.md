# Figures in the terminal

```@meta
CurrentModule = PrettyTerminals
```

The function [`display_figures!`](@ref) shows figures in the terminal instead of in a
window. It works with every value that can be shown as a PNG image, which includes the
figures of **Makie.jl** and of **Plots.jl**; no extension is needed for them.

```julia
using PrettyTerminals, CairoMakie
import PrettyTerminals as PT

PT.display_figures!()

lines(1:50, cumsum(randn(50)))
```

After the call, a figure is drawn in the terminal with an [`Image`](@ref) whenever it is
displayed: by `display(fig)` in a script, or as the result of an expression in the REPL.
Everything else, such as numbers and strings, is displayed as usual.

`PT.display_figures!(false)` restores the usual behavior.

## Size and look

Without keywords, a figure has its natural size, reduced to the width of the terminal. The
keywords of [`Image`](@ref) given to the function are applied to every figure:

```julia
PT.display_figures!(; width = PT.Fixed(80), border = :rounded, caption = "Simulation")
```

Calling the function again replaces the keywords.

!!! note

    The natural size assumes cells of 8 × 16 pixels. The plotting packages write PNG
    images with a high resolution; hence, a figure usually takes the whole width of the
    terminal unless a width is given.

## Debugging mode

With `mode = :debug`, each figure is drawn inside a box that has, under the picture,
information to debug it:

```julia
PT.display_figures!(; mode = :debug)
```

```text
╭─ Figure ───────────────────────────────────────────────────────────╮
│                                                                    │
│                            (the figure)                            │
│                                                                    │
├────────────────────────────────────────────────────────────────────┤
│ Backend: CairoMakie 0.15.17 (Makie 0.24.17)                        │
│ Figure:  800 × 500, layout 1 × 3                                   │
│ Image:   1600 × 1000 px, 134.5 KiB, px_per_unit 2.0                │
│ Render:  1.64 s                                                    │
│ Figure                                                             │
│ ├ [1, 1] Axis "Orbit"  x -1.45…52.45, y -1.1…1.1                   │
│ │ ├ lines                                                          │
│ │ └ scatter                                                        │
│ ├ [1, 2] Axis  x 0.5…10.5, y 0.5…10.5                              │
│ │ └ heatmap                                                        │
│ └ [1, 3] Colorbar                                                  │
│ 79 atomic plots                                                    │
╰────────────────────────────────────────────────────────────────────╯
```

The information depends on the value:

- For the figures of **Makie.jl**, an extension that is loaded with it shows the backend
  and the versions, the size and the layout of the figure, the image with the number of
  pixels per unit of the figure, the time taken to render it, the tree of the blocks with
  their positions in the layout, their titles, their limits, and their plots, and the
  number of atomic plots.
- For any other value, the type, the size of the image, and the time taken to render it
  are shown.

The border of the box is that of the [`Panel`](@ref)s of the theme, and the keywords of
[`Image`](@ref) are still applied to the picture.

## Figures in a pane

With the keyword `pane`, the figures are shown in a [pane](@ref "Panes") of the terminal
multiplexer, and the current terminal stays free:

```julia
PT.display_figures!(; pane = "figures")

lines(1:50, cumsum(randn(50)))   # Opens the pane with the figure.
lines(1:50, cumsum(randn(50)))   # Replaces the figure in the same pane.
```

A figure fills the pane unless a width or a height is given. Pressing `q` in the pane, after
focusing it, closes it, and the next figure opens it again.

## Terminals without graphics

The figures are drawn only in a terminal that has the graphics of kitty or of iTerm2, see
the page of [`Image`](@ref). In any other terminal the function has no effect, and the
figures are shown as if it had not been called, usually in a window. Half blocks are
not used, because their resolution is too low for the labels and the lines of a plot.

## How it works

The function adds a display to the display stack of Julia. That display accepts PNG
images when the terminal can draw them, and it leaves every other value to the displays
below it. The plotting packages look for a display that accepts images before they open a
window; hence, they need no special support.
