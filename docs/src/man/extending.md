# Extending

```@meta
CurrentModule = PrettyTerminals
```

```@setup extending
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

A new element subtypes [`AbstractElement`](@ref), provides the four fields, and implements
two methods for its content area. It then inherits sizing, padding, margin, alignment,
overflow, nesting, live updates, and [`pretty_terminal`](@ref).

## The protocol

| Function                    | Implemented by | Purpose                                             |
|:----------------------------|:---------------|:----------------------------------------------------|
| [`measure_content`](@ref)   | each element   | Range of widths of the content area.                |
| [`render_content`](@ref)    | each element   | Lines of the content area at a given width.         |
| [`measure`](@ref)           | the package    | Adds padding, margin, and the size limits.          |
| [`render`](@ref)            | the package    | Resolves the size and applies the whole layout.     |

The element author writes only the content area. Containers and wrappers call
[`measure`](@ref) and [`render`](@ref) on their children from inside their own methods.

## A complete element

The element below shows a rating as stars. It has a format (the characters) and a style
(the faces), both resolved against the theme:

```@example extending
@kwdef struct RatingFormat
    full::Union{Nothing, String}  = nothing
    empty::Union{Nothing, String} = nothing
end

@kwdef struct RatingStyle
    full::Union{Nothing, Face}  = nothing
    empty::Union{Nothing, Face} = nothing
end

struct Rating <: PT.AbstractElement
    content::Int            # Number of full stars.
    layout::PT.Layout
    format::RatingFormat
    style::RatingStyle
    maximum::Int            # Extra field: data that is none of the four parts.
end

function Rating(n::Int; maximum::Int = 5, style = RatingStyle(), kwargs...)
    # A real element would also accept the format fields as flat keywords.
    return Rating(n, PT.Layout(; kwargs...), RatingFormat(), style, maximum)
end

# Package defaults and ASCII counterpart of the format.
PT.default_element_theme(::Type{RatingFormat}) = RatingFormat(; full = "★", empty = "☆")
PT.default_element_theme(::Type{RatingStyle})  = RatingStyle(; full = Face(; foreground = :yellow))
PT.ascii_element_theme(::Type{RatingFormat})  = RatingFormat(; full = "*", empty = "-")

PT.measure_content(el::Rating, ::PT.RenderContext) = PT.Measurement(1, el.maximum)

function PT.render_content(el::Rating, ctx::PT.RenderContext, width::Int, height)
    fmt  = PT.themed_format(el, ctx)
    sty  = PT.themed_style(el, ctx)
    line = styled"{$(sty.full):$(fmt.full^el.content)}" * fmt.empty^(el.maximum - el.content)

    return PT.RenderedBlock([line])
end
nothing # hide
```

It now behaves like any other element:

```@example extending
pretty_terminal(
    PT.Panel(
        PT.KeyValue([
            "default"  => Rating(3),
            "centered" => Rating(4; width = PT.Fixed(11), alignment = :c),
            "cropped"  => Rating(2; width = PT.Fixed(3), overflow = :ellipsis),
        ]);
        title = "Ratings",
    ),
)
```

```@example extending
pretty_terminal(Rating(3); unicode = false)
```

```@example extending
theme = PT.Theme(; rating_format = RatingFormat(; full = "●", empty = "○"))

pretty_terminal(Rating(3; padding = (; left = 4)); theme)
```

## Rules for elements

- The fields `content`, `layout`, `format`, and `style` are reserved and mean the same in
  every element. Use `nothing` for a part with nothing to configure.
- Elements are immutable. Things that evolve live in separate state objects, which are
  turned into elements for each frame.
- [`render_content`](@ref) returns a [`RenderedBlock`](@ref), which is always a rectangle.
  The block may be narrower than the width received; the generic code places it according
  to the alignment. Elements that stretch, such as rules, return a block exactly as wide
  as the width received.
- Elements never query the environment. Everything they need is in the
  [`RenderContext`](@ref).
- Widths are display widths (`textwidth`), never numbers of characters.
- Format and style types have keyword constructors in which every field defaults to
  `nothing`, plus methods of [`default_element_theme`](@ref). Formats whose defaults are not ASCII
  also have a method of [`ascii_element_theme`](@ref).
- No format field may have the name of a [`Layout`](@ref) field, so that both can be given
  as flat keywords.

## Layout defaults

Layout defaults belong to each element, not to the theme. They are given by methods:

| Function                     | Fallback  | Example                                    |
|:-----------------------------|:----------|:-------------------------------------------|
| [`default_width`](@ref)      | `Fit()`   | `Fill(1)` for rules and gauges.            |
| [`default_height`](@ref)     | `Fit()`   | `Fixed(8)` for log views.                  |
| [`default_overflow`](@ref)   | `:crop`   | `:wrap` for text.                          |

## Converting your types

To let a type be used directly as content, add a method to [`element`](@ref):

```@example extending
struct Vec3
    x::Float64
    y::Float64
    z::Float64
end

PT.element(v::Vec3) = PT.KeyValue(["x" => v.x, "y" => v.y, "z" => v.z])

pretty_terminal(PT.Panel(Vec3(1.0, 2.0, 3.0); title = "r_i"))
```
