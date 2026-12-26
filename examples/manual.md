# PrettyTerminals.jl

**PrettyTerminals.jl** prints structured, styled output in the terminal: panels, tables, trees, progress bars, logs, and live dashboards. Everything is built from *elements*, small immutable descriptions that the package measures and renders.

> This manual is itself a Markdown file rendered with `MarkdownText`.

## Installation

```julia
using Pkg
Pkg.add(url = "https://github.com/ronisbr/PrettyTerminals.jl")
```

The package requires Julia 1.13 or newer.

## Quick start

Only `pretty_terminal` is exported. Every other name is public and is reached through the module, usually with a short alias:

```julia
using PrettyTerminals
import PrettyTerminals as PT

pretty_terminal(PT.Panel("Hello, world!"; title = "Greeting"))
```

The function has three forms:

| Call                                | Output          |
|:------------------------------------|:----------------|
| `pretty_terminal(el; kwargs...)`    | To `stdout`     |
| `pretty_terminal(io, el; kwargs...)`| To a stream     |
| `pretty_terminal(String, el; ...)`  | To a string     |

The keywords `display_size`, `color`, `unicode`, and `theme` override what is detected from the terminal.

!!! note
    `show` prints a compact description of an element, whereas `print` and `display` render it.

## Elements

An element has four parts:

1. `content`: *what* is shown;
2. `layout`: *where* and with which size;
3. `format`: which *characters* are used;
4. `style`: which *faces* (colors and attributes) are used.

The fields of the layout and of the format are passed as flat keywords:

```julia
PT.Panel("Content"; title = "Title", border = :double, width = PT.Fixed(40))
```

### Available elements

| Element        | Purpose                                         |
|:---------------|:------------------------------------------------|
| `TextBlock`    | Text with wrapping, cropping, and alignment     |
| `Rule`         | Horizontal line with an optional title          |
| `Heading`      | Title of a section, with a bar or an underline  |
| `Panel`        | Border around another element                   |
| `KeyValue`     | Aligned pairs                                   |
| `List`         | Bulleted or numbered items, possibly nested     |
| `Tree`         | Hierarchy drawn with guides                     |
| `Table`        | Table rendered by **PrettyTables.jl**           |
| `Code`         | Source code with syntax highlighting            |
| `MarkdownText` | Markdown document                               |
| `Image`        | Picture drawn with pixels or with half blocks   |
| `Math`         | Expression in LaTeX, as text or as an image     |
| `Badge`        | Short highlighted label                         |
| `Bar`          | Horizontal bar chart                            |
| `Gauge`        | Fraction shown as a filled line                 |
| `Sparkline`    | Series shown in one line                        |
| `Spacer`       | Empty space                                     |
| `HStack`       | Children side by side                           |
| `VStack`       | Children one below the other                    |
| `Grid`         | Children in rows and columns                    |

Strings, styled strings, and anything with a `PT.element` method can be used wherever an element is expected.

## Layout

Widths and heights are one of four sizes:

- `PT.Fixed(n)`: exactly `n` cells;
- `PT.Fit()`: the natural size of the content;
- `PT.Fill(weight)`: a share of the remaining space;
- `PT.Fraction(1 // 2)`: a fraction of the available space.

```julia
pretty_terminal(
    PT.HStack(
        PT.Panel("Fixed"; width = PT.Fixed(14)),
        PT.Panel("One share"; width = PT.Fill(1)),
        PT.Panel("Two shares"; width = PT.Fill(2));
        gap = 1,
        width = PT.Fixed(70),
    ),
)
```

The other layout keywords are `alignment`, `vertical_alignment`, `padding`, `margin`, `overflow` (`:wrap`, `:crop`, or `:ellipsis`), and `gap`. Paddings and margins are named tuples, such as `(; left = 2, top = 1)`.

## Themes

A theme supplies the formats and styles that the elements do not set. Its keywords are the names of the format and style types in snake case:

```julia
import StyledStrings: Face

theme = PT.Theme(;
    panel_format = PT.PanelFormat(; border = :double),
    panel_style  = PT.PanelStyle(; border = Face(; foreground = :magenta)),
)

PT.with_theme(theme) do
    pretty_terminal(PT.Panel("Themed"))
end
```

A value is looked up in this order:

1. the element itself;
2. the theme in effect (`PT.with_theme` or the keyword `theme`);
3. the theme set with `PT.set_default_theme!`;
4. the defaults of the package.

When the terminal does not support Unicode, or with `unicode = false`, the formats fall back to ASCII characters.

## Progress

```julia
for k in PT.progress(1:n; description = "Propagating")
    step!(sim)
end
```

For manual control, create a `PT.ProgressBar` and call `PT.next!`, `PT.update!`, and `PT.finish!`. A `PT.Spinner` shows work of unknown length. Several bars active at the same time are stacked.

## Logging

`PT.PrettyLogger` is a logger for the standard macros:

```julia
using Logging

with_logger(PT.PrettyLogger(; time_source = () -> sim.t)) do
    @info "Propagation started" orbit = :sso step = 0.5
    @warn "Eclipse entry" duration = "35 min"
end
```

- `time_source` replaces the wall clock, for example by the *simulation time*.
- The key `_time` overrides the time of a single record.
- The formats `log_format__tree`, `log_format__inline`, and `log_format__columns` select the arrangement.
- A `PT.LogBuffer` keeps the latest records, which a `PT.LogView` shows as a pane.

## Live output

A live region is redrawn in place at the bottom of the terminal, and everything printed meanwhile appears above it:

```julia
bar = PT.ProgressBar(; total = n, description = "Propagating")

PT.live() do region
    PT.update!(region) do
        PT.VStack(PT.Panel(status(sim); title = "Status"), bar)
    end

    for k in 1:n
        step!(sim)
        PT.next!(bar)
    end
end
```

`PT.update!(region, el)` replaces what the region shows. With a function instead of an element, as above, the element is built for each frame.

!!! warning
    A view function must only build elements; it must never print.

## Extending

A new element is a subtype of `PT.AbstractElement` with the four fields above and two methods:

- `PT.measure_content(el, ctx)`: the natural size of the content;
- `PT.render_content(el, ctx, width, height)`: the lines of the content.

Layout, themes, and the ASCII fallback then work as for the built-in elements. To show an existing type, defining `PT.element(x)` is enough:

```julia
PT.element(v::Vec3) = PT.KeyValue(["x" => v.x, "y" => v.y, "z" => v.z])
```

---

*See the documentation in `docs/` for the complete reference.*
