# Printing

```@meta
CurrentModule = PrettyTerminals
```

```@setup printing
using PrettyTerminals
import PrettyTerminals as PT
```

## `pretty_terminal`

[`pretty_terminal`](@ref) is the entry point, parallel to `pretty_table`:

```julia
pretty_terminal(el; kwargs...)              # To `stdout`.
pretty_terminal(io, el; kwargs...)          # To a stream.
pretty_terminal(String, el; kwargs...)      # To a string.
```

```@repl printing
pretty_terminal(String, PT.Panel("x"); color = false)
```

## Standard display

| Call                 | Result                                                      |
|:---------------------|:------------------------------------------------------------|
| `display(el)`        | Renders the element, sized from the display.                |
| `print(io, el)`      | Renders the element, so string interpolation works.         |
| `show(io, el)`       | Compact one-line summary, used inside containers and errors. |

```@repl printing
el = PT.Panel("Hello")
print(el)
show(el)
[el, PT.Rule("Title")]
```

## Terminal capabilities

Capabilities are read once per call into a [`RenderContext`](@ref); elements never query
the environment themselves. Each one can be set by a keyword of
[`pretty_terminal`](@ref):

| Capability | Keyword        | Detected from                                                    | When missing                          |
|:-----------|:---------------|:-----------------------------------------------------------------|:--------------------------------------|
| Size       | `display_size` | `displaysize(io)`                                                | 24 × 80                               |
| Color      | `color`        | `:color` of the stream, `NO_COLOR`                               | Plain text; no escape sequences       |
| Unicode    | `unicode`      | `LC_ALL`, `LC_CTYPE`, `LANG`                                     | ASCII shapes                          |

Escape sequences are emitted only when colors are enabled. Hence, output sent to a file or
a pipe is clean text, and `pretty_terminal(String, el; color = false)` is stable across
machines, which makes it suitable for reference tests:

```@repl printing
pretty_terminal(String, PT.Rule("Title"); display_size = (24, 20), color = false, unicode = false)
```

Lines never end with padding spaces, except when the spaces carry styling such as a
background.

### Number of colors

The keyword `color` only turns the colors on or off. The escape sequences are written by
**StyledStrings.jl**, which selects them from two environment variables:

- `COLORTERM` must be `truecolor` to show the exact RGB colors, such as those of the nano
  themes and of the images drawn with half blocks. Otherwise, the nearest of 256 colors is
  usually shown.
- `TERM` must name a terminal known by the system. Otherwise, italic text is underlined, and
  strikethrough and reverse text are not shown.

Most terminals set both variables, but `COLORTERM` is usually lost in a remote session. In
this case, set it in the configuration of the shell of the remote machine:

```bash
export COLORTERM=truecolor
```

Julia reads these variables only once per session. Hence, they must be set before anything
is printed with colors.
