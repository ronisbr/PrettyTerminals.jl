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
| Color      | `color`        | `:color` of the stream, `NO_COLOR`, `COLORTERM`, `TERM`          | Plain text; no escape sequences       |
| Unicode    | `unicode`      | `LC_ALL`, `LC_CTYPE`, `LANG`                                     | ASCII shapes                          |

Escape sequences are emitted only when colors are enabled. Hence, output sent to a file or
a pipe is clean text, and `pretty_terminal(String, el; color = false)` is stable across
machines, which makes it suitable for reference tests:

```@repl printing
pretty_terminal(String, PT.Rule("Title"); display_size = (24, 20), color = false, unicode = false)
```

Lines never end with padding spaces, except when the spaces carry styling such as a
background.
