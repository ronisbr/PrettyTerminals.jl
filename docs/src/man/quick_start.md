# Quick Start

```@meta
CurrentModule = PrettyTerminals
```

## Loading the package

The package exports a single name, [`pretty_terminal`](@ref), so that it never clashes
with other packages. Everything else is public and is reached through the module. We
recommend a short alias:

```@example quick
using PrettyTerminals
import PrettyTerminals as PT
nothing # hide
```

## Printing an element

An element is created by its constructor and printed with [`pretty_terminal`](@ref):

```@example quick
pretty_terminal(PT.Panel("Hello, world!"; title = "Greeting"))
```

Strings are elements too: they are converted to a [`TextBlock`](@ref).

```@example quick
pretty_terminal(PT.Panel("A panel is as wide as its content by default."))
```

In the REPL, an element is rendered when it is displayed, so `pretty_terminal` is not
needed for exploration:

```@example quick
PT.Rule("Displayed"; width = PT.Fixed(40))
```

## Options

Every element takes the same geometry options, such as the width, the padding, and the
alignment, and its own shape options, such as the border of a panel:

```@example quick
pretty_terminal(
    PT.Panel(
        "Centered in a wide panel.";
        title = "Options",
        width = PT.Fixed(50),
        alignment = :c,
        border = :double,
    ),
)
```

Colors and text attributes come from faces. Text can also carry its own styling, written
with the `styled"…"` markup of StyledStrings.jl:

```@example quick
using StyledStrings
import StyledStrings: Face

pretty_terminal(
    PT.Panel(
        styled"{green:All systems} {bold:nominal}.";
        title = "Styled",
        style = PT.PanelStyle(; border = Face(; foreground = :blue)),
    ),
)
```

## Composing

Containers are elements whose content is other elements:

```@example quick
left  = PT.Panel(PT.List(["Position", "Velocity", "Attitude"]); title = "State")
right = PT.Panel(PT.KeyValue(["mass" => "120 kg", "area" => "1.2 m²"]); title = "Body")

pretty_terminal(
    PT.VStack(PT.Rule("Spacecraft"), PT.HStack(left, right; gap = 2); width = PT.Fixed(50)),
)
```

## Where to go next

- [The Element Model](@ref) explains the four parts of an element.
- [Layout and Sizes](@ref) explains how space is distributed.
- The [Elements](@ref) section has one page per element, with its parts, defaults, and
  examples.
- [Live Output](@ref), [Progress](@ref), and [Logging](@ref) cover long-running programs.
