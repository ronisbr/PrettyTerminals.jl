## Description #############################################################################
#
# Spacer element: a blank area sized only by its layout.
#
############################################################################################

public Spacer

"""
    struct Spacer <: AbstractElement

Blank area sized only by its layout.

    Spacer(; kwargs...) -> Spacer

Create a spacer. It is empty unless its layout gives it a size: a height makes blank
lines in a vertical stack, and a width makes a gap in a horizontal stack, which is flexible
if the width is `Fill`.

| Part      | Value                                                          |
|:----------|:---------------------------------------------------------------|
| `content` | `nothing`.                                                     |
| `layout`  | Width `Fit()`, which is zero; height `Fit()`, which is zero.   |
| `format`  | `nothing`.                                                     |
| `style`   | `nothing`.                                                     |

# Keywords

- `layout::Union{Nothing, Layout}`: Geometry. It cannot be combined with flat layout
    keywords.
    (**Default**: `nothing`)
- Any field of [`Layout`](@ref) can be passed as a flat keyword.

# Extended help

## Examples

```julia
VStack("above", Spacer(; height = Fixed(1)), "below")

HStack("left", Spacer(; width = Fill()), "right"; width = Fill())
```
"""
struct Spacer <: AbstractElement
    content::Nothing
    layout::Layout
    format::Nothing
    style::Nothing
end

function Spacer(; layout::Union{Nothing, Layout} = nothing, kwargs...)
    lowered_layout, _ = _lower_options(Nothing, layout, nothing, kwargs)
    return Spacer(nothing, lowered_layout, nothing, nothing)
end

measure_content(::Spacer, ::RenderContext) = Measurement(0, 0)

function render_content(::Spacer, ::RenderContext, width::Int, height::Union{Nothing, Int})
    return _blank_block(width, something(height, 0))
end
