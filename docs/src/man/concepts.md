# The Element Model

```@meta
CurrentModule = PrettyTerminals
```

```@setup concepts
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

## Four parts

Every element is an immutable structure with the same four fields, which mean the same
thing everywhere:

| Field     | Type                          | Purpose                                      |
|:----------|:------------------------------|:---------------------------------------------|
| `content` | depends on the element        | What is shown.                               |
| `layout`  | [`Layout`](@ref)              | Geometry only: sizes, padding, alignment.    |
| `format`  | `<Element>Format` or `nothing` | Shapes and characters.                       |
| `style`   | `<Element>Style` or `nothing`  | Faces: colors and text attributes.           |

The accessors [`content`](@ref), [`layout`](@ref), [`format`](@ref), and [`style`](@ref)
read them. Data that belongs to none of the parts, such as the title of a panel, lives in
extra fields documented with each element.

An element does not know how wide it will be. It is a description that is resolved at
print time against the width available, which is what allows the same panel to be printed
alone, inside a stack, or inside another panel.

## Canonical objects and shortcuts

The canonical way to build an element passes one object per part:

```@example concepts
el = PT.Panel(
    "Hello";
    layout = PT.Layout(; width = PT.Fixed(30)),
    format = PT.PanelFormat(; border = :thick, title_alignment = :c),
    style  = PT.PanelStyle(; border = Face(; foreground = :blue)),
    title  = "Greeting",
)

pretty_terminal(el)
```

Every field of [`Layout`](@ref) and of the element's own format can also be given as a
flat keyword, which is lowered to the canonical form:

```@example concepts
pretty_terminal(
    PT.Panel("Hello"; width = PT.Fixed(30), border = :thick, title_alignment = :c, title = "Greeting"),
)
```

The rules are:

- The canonical object of a part cannot be combined with flat keywords of the same part.
  `Panel("x"; layout = Layout(), width = Fixed(3))` throws an `ArgumentError`.
- Style fields are never flattened, because names such as `border` would be ambiguous
  between the shape and the face.
- [`Table`](@ref) is the exception: its other keywords are forwarded to `pretty_table`,
  so its geometry is passed only in `layout`.

## Enumerations and presets

Options with a closed set of values are symbols, validated when the element is created.
The error lists the valid values:

```@repl concepts
PT.Panel("x"; border = :wavy)
```

Formats that set several fields together have presets, which are constants named
`<element>_format__<name>`:

```@example concepts
pretty_terminal(PT.Gauge(0.6; format = PT.gauge_format__blocks, width = PT.Fixed(30)))
```

## `nothing` means "not set"

Every field of a format or style object defaults to `nothing`, which means "use the
default". Only what is set on the element overrides the theme; everything else falls
through. This is explained in [Themes](@ref).

```@repl concepts
PT.PanelFormat(; border = :double)
```

## Content conversion

Anything given as content is converted by [`element`](@ref). Elements pass through,
strings become text, and any other type is rejected unless it has a conversion:

```@example concepts
struct Temperature
    value::Float64
end

PT.element(t::Temperature) = PT.TextBlock(styled"{bold:$(t.value)} °C")

pretty_terminal(PT.Panel(Temperature(21.5); title = "Sensor"))
```

Elements that show data, such as [`KeyValue`](@ref), are more lenient with their values:
those without a conversion are shown with their compact text representation.
