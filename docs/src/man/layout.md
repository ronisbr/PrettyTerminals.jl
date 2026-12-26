# Layout and Sizes

```@meta
CurrentModule = PrettyTerminals
```

```@setup layout
using PrettyTerminals
import PrettyTerminals as PT
```

[`Layout`](@ref) holds the geometry of an element and nothing else. It is the same type
for every element, and one function applies it. Hence, sizing, padding, margin, alignment,
and overflow behave identically everywhere.

## Box model

```
<------------------- available width (from parent) ------------------->
 margin
 +--------------------- box: resolved width ----------------------+
 | padding                                                        |
 |   +------------------- content area ------------------------+  |
 |   | rendered by the element (text, border + child, ...)     |  |
 |   +---------------------------------------------------------+  |
 +----------------------------------------------------------------+
```

- `width` and `height` refer to the box: padding included, margin excluded. Hence,
  `Fixed(40)` occupies exactly 40 columns plus the margin.
- `alignment` and `vertical_alignment` place the content inside the box when the box is
  larger than the content.
- `padding` and `margin` are named tuples with any of the keys `top`, `right`, `bottom`,
  and `left`. Missing sides are zero.

```@example layout
pretty_terminal(
    PT.Panel(
        PT.TextBlock("content"; width = PT.Fixed(21), alignment = :r, padding = (; top = 1, right = 2));
        margin = (; left = 4),
    ),
)
```

!!! note

    A [`Panel`](@ref) draws its border inside its own content area. The space between the
    border and the child is the format field `inner_padding`; the `padding` of the layout
    is outside the border, as for every other element.

## Sizes

The width and the height are one of four sizes:

| Size                    | Meaning                                              |
|:------------------------|:-----------------------------------------------------|
| [`Fixed`](@ref)`(n)`    | Exactly `n` cells.                                   |
| [`Fit`](@ref)`()`       | Shrink to the content.                               |
| [`Fill`](@ref)`(w)`     | Share the leftover space by weight.                  |
| [`Fraction`](@ref)`(r)` | The fraction `r` of the inner size of the parent.    |

When the size is `nothing`, the element chooses: text and panels fit their content, rules
and gauges fill the width. `min_width`, `max_width`, `min_height`, and `max_height` limit
the result.

```@example layout
row(width) = PT.Panel(string(width); width)

pretty_terminal(
    PT.VStack(
        row(PT.Fixed(30)),
        row(PT.Fit()),
        row(PT.Fraction(1 // 2)),
        row(PT.Fill());
        width = PT.Fixed(60),
    ),
)
```

## Distribution in a row

A horizontal container distributes its inner width in a single deterministic pass:

1. `Fixed` children get their size and `Fraction` children get their share of the inner
   width.
2. `Fit` children provisionally get the width they need to avoid wrapping.
3. If space is left, it is split among the `Fill` children by weight.
4. If space is missing, `Fill` children fall to their minimum and `Fit` children shrink
   toward their minimum in proportion to how much each one can shrink.
5. If space is still missing, the row is cut on the right.

```@example layout
pretty_terminal(
    PT.HStack(
        PT.Panel("Fixed(14)"; width = PT.Fixed(14)),
        PT.Panel("Fill(1)"; width = PT.Fill(1)),
        PT.Panel("Fill(2)"; width = PT.Fill(2)),
        PT.Panel("Fit()");
        width = PT.Fixed(70),
    ),
)
```

## Height

Terminal output flows into the scrollback, so the height is `Fit()` unless stated.
`Fixed(h)` pads or cuts. `Fill` and `Fraction` heights apply where the parent has a
definite height: in the row of an [`HStack`](@ref) or of a [`Grid`](@ref), where they
stretch the element to the tallest sibling, and in a [`VStack`](@ref) with a fixed height.

```@example layout
pretty_terminal(
    PT.HStack(
        PT.Panel("one\ntwo\nthree"),
        PT.Panel("fit"),
        PT.Panel("fill"; height = PT.Fill()),
        PT.Panel("bottom"; height = PT.Fill(), vertical_alignment = :b),
    ),
)
```

## Overflow

The field `overflow` says what happens to content larger than the box: `:wrap` (word
wrap), `:crop` (hard cut), or `:ellipsis` (cut with a continuation mark). When it is
`nothing`, each element chooses: prose wraps, code is cut with a mark, and everything else
is cut.

```@example layout
text = "The quick brown fox jumps over the lazy dog."

pretty_terminal(
    PT.VStack(
        PT.TextBlock(text; overflow = :wrap),
        PT.TextBlock(text; overflow = :crop),
        PT.TextBlock(text; overflow = :ellipsis);
        width = PT.Fixed(24),
        gap = 1,
    ),
)
```

Widths are always display widths, so wide and combining characters are handled:

```@example layout
pretty_terminal(PT.Panel("日本語のテキスト"; width = PT.Fixed(14)))
```
