## Description #############################################################################
#
# Colorful example of PrettyTerminals.jl: a Markdown document rendered with a vivid theme,
# and elements whose content is built with styled strings.
#
# Run it from the root of the repository with:
#
#     julia --project=. examples/colorful.jl
#
############################################################################################

using PrettyTerminals
using StyledStrings

import PrettyTerminals as PT
import StyledStrings: Face

############################################################################################
#                                         Helpers                                          #
############################################################################################

"""
    rainbow_color(x::Real) -> UInt32

Return the color of the rainbow at the position `x` ∈ [0, 1] as `0xRRGGBB`.
"""
function rainbow_color(x::Real)
    # Three sinusoids 120° apart give a smooth and bright color wheel.
    channel(shift) = round(UInt32, 255 * (0.55 + 0.45 * cos(2π * (x - shift))))

    return channel(0) << 16 | channel(1 / 3) << 8 | channel(2 / 3)
end

"""
    rainbow(text::AbstractString; bold::Bool = true) -> AnnotatedString

Paint each character of the `text` with the next color of the rainbow.

# Keywords

- `bold::Bool`: Whether the text is bold.
    (**Default**: `true`)
"""
function rainbow(text::AbstractString; bold::Bool = true)
    n      = max(length(text), 2)
    weight = bold ? :bold : :normal

    return mapreduce(*, enumerate(text)) do (k, c)
        face = Face(; foreground = rainbow_color((k - 1) / n), weight)
        styled"{$face:$c}"
    end
end

"""
    swatch(color::Symbol) -> AnnotatedString

Create a sample of the named `color`: a filled block followed by its name.
"""
function swatch(color::Symbol)
    block = Face(; background = color)
    name  = Face(; foreground = color, weight = :bold)

    return styled"{$block:    } {$name:$color}"
end

############################################################################################
#                                          Theme                                           #
############################################################################################

markdown_text_style = PT.MarkdownTextStyle(;
    bold       = Face(; foreground = :bright_red, weight = :bold),
    italic     = Face(; foreground = :bright_green, slant = :italic),
    code       = Face(; foreground = :black, background = :bright_yellow),
    link       = Face(; foreground = :bright_blue, underline = true),
    quote_bar  = Face(; foreground = :bright_magenta),
    quote_text = Face(; foreground = :magenta, slant = :italic),
)

panel_style = PT.PanelStyle(;
    border   = Face(; foreground = :bright_blue),
    title    = Face(; foreground = :bright_yellow, weight = :bold),
    subtitle = Face(; foreground = :bright_green, slant = :italic),
)

rule_style = PT.RuleStyle(;
    line  = Face(; foreground = :bright_magenta),
    title = Face(; foreground = :bright_magenta, weight = :bold),
)

key_value_style = PT.KeyValueStyle(;
    key       = Face(; foreground = :bright_cyan, weight = :bold),
    separator = Face(; foreground = :bright_black),
)

gauge_style = PT.GaugeStyle(;
    filled = Face(; foreground = :bright_green),
    track  = Face(; foreground = :bright_black),
    label  = Face(; foreground = :bright_yellow),
)

bar_style = PT.BarStyle(;
    bar   = Face(; foreground = :bright_cyan),
    label = Face(; foreground = :bright_yellow),
    value = Face(; foreground = :bright_white, weight = :bold),
)

# The headings are `Heading` elements: each level has its keywords, here the look and the
# face of the text.
heading(color) = PT.HeadingStyle(; text = Face(; foreground = color, weight = :bold))

headings = (
    (; rule = :double, style = heading(:bright_magenta)),
    (; bar = "▌", underline = :none, style = heading(:bright_cyan)),
    (; bar = "▎", style = heading(:bright_yellow)),
)

# The theme has one keyword per format and style type: the name of the type in snake case.
theme = PT.Theme(;
    markdown_text_style,
    markdown_text_format = PT.MarkdownTextFormat(; headings, quote_bar = "┃"),
    panel_style,
    rule_style,
    key_value_style,
    gauge_style,
    bar_style,
    list_style = PT.ListStyle(; marker = Face(; foreground = :bright_red)),
    tree_style = PT.TreeStyle(; guide = Face(; foreground = :bright_green)),
    code_style = PT.CodeStyle(; line_number = Face(; foreground = :bright_magenta)),
    sparkline_style = PT.SparklineStyle(; line = Face(; foreground = :bright_red)),
    hstack_style = PT.HStackStyle(; divider = Face(; foreground = :bright_magenta)),
)

############################################################################################
#                                         Content                                          #
############################################################################################

markdown = """
# Mission report

The **propagation** finished in *nominal* conditions. The orbit was computed with
`propagate!` and compared with the [reference ephemeris](https://example.com).

## Summary

- The spacecraft entered **eclipse** three times.
- The wheels stayed *below* the saturation limit:
    - maximum speed of `5200 rpm`;
    - no momentum dump was required.
- All the telemetry frames were **received**.

### Steps

1. Parse the *TLE*.
2. Initialize the propagator.
3. Propagate and **log** the events.

> Space is big. You just won't believe how vastly, hugely, mind-bogglingly big it is.

```julia
for k in PT.progress(1:n; description = "Propagating")
    r_i, v_i = propagate!(orbp, 60.0k)
end
```

| Quantity    | Value  | Unit |
|:------------|-------:|:-----|
| Altitude    |  700.0 | km   |
| Inclination |   98.2 | °    |
| Period      |   98.8 | min  |

!!! note
    The times are given in seconds from the epoch.

!!! warning
    The drag model is **not** valid below 200 km.
"""

palette = PT.Grid(
    reshape(
        [
            swatch(c) for c in (
                :red,
                :green,
                :yellow,
                :blue,
                :magenta,
                :cyan,
                :bright_red,
                :bright_green,
                :bright_yellow,
                :bright_blue,
                :bright_magenta,
                :bright_cyan,
            )
        ],
        6,
        2,
    );
    gap = (; columns = 3),
)

status = PT.KeyValue([
    "state"    => styled"{bold,bright_green:● NOMINAL}",
    "eclipse"  => styled"{bold,bright_yellow:◐ PENUMBRA}",
    "wheels"   => styled"{bright_cyan:5200 rpm} {bright_black:of} {bright_red:6000 rpm}",
    "link"     => styled"{black,(background=bright_green): LOCKED } {italic:S-band}",
    "attitude" => PT.Sparkline([sin(t) * exp(-t / 15) for t in 0:0.5:30]),
])

tree = PT.Tree(
    PT.TreeNode(
        styled"{bold,bright_magenta:spacecraft}",
        [
            PT.TreeNode(
                styled"{bright_cyan:AOCS}",
                [
                    styled"{bright_green:✔} star tracker",
                    styled"{bright_green:✔} gyros",
                    styled"{bright_red:✘} {strikethrough:magnetometer}",
                ],
            ),
            PT.TreeNode(
                styled"{bright_yellow:power}",
                [styled"{bright_green:✔} battery", styled"{bright_yellow:⚠} solar array"],
            ),
        ],
    ),
)

checks = PT.List([
    styled"{bright_green:Orbit} determination {bold:converged}",
    styled"{bright_yellow:Thermal} margins are {underline:tight}",
    [
        styled"{bright_red:Radiator} at {bold:41 °C}",
        styled"{bright_blue:Tank} at {bold:9 °C}",
    ],
    styled"{bright_cyan:Downlink} with {italic,bright_magenta:no frame lost}",
])

gauges = PT.VStack(
    PT.Gauge(0.82; label = "Battery"),
    PT.Gauge(
        0.47;
        label = "Fuel   ",
        style = PT.GaugeStyle(; filled = Face(; foreground = :bright_yellow)),
    ),
    PT.Gauge(
        0.93;
        label = "Storage",
        style = PT.GaugeStyle(; filled = Face(; foreground = :bright_red)),
    );
    width = PT.Fill(),
)

############################################################################################
#                                          Output                                          #
############################################################################################

PT.with_theme(theme) do
    pretty_terminal(
        PT.Panel(
            PT.TextBlock(
                rainbow("★ PrettyTerminals.jl ★ Markdown and styled strings ★");
                width = PT.Fill(),
                alignment = :c,
            );
            border = :double,
            style = PT.PanelStyle(; border = Face(; foreground = :bright_magenta)),
            width = PT.Fixed(84),
        ),
    )

    pretty_terminal(
        PT.Panel(
            PT.MarkdownText(markdown; width = PT.Fill());
            title = "report.md",
            subtitle = "rendered with a theme",
            width = PT.Fixed(84),
        ),
    )

    pretty_terminal(
        PT.HStack(
            PT.Panel(status; title = "Status", width = PT.Fill(), height = PT.Fill()),
            PT.Panel(tree; title = "Equipment", height = PT.Fill());
            gap = 1,
            width = PT.Fixed(84),
        ),
    )

    pretty_terminal(
        PT.HStack(
            PT.Panel(checks; title = "Checks", width = PT.Fill(), height = PT.Fill()),
            PT.Panel(palette; title = "Palette", height = PT.Fill());
            gap = 1,
            width = PT.Fixed(84),
        ),
    )

    pretty_terminal(
        PT.Panel(
            PT.HStack(
                gauges,
                PT.Bar(["Drag" => 3.2, "SRP" => 0.6, "Gravity" => 4.1]; width = PT.Fill());
                gap = 3,
                divider = :single,
                width = PT.Fill(),
            );
            title = "Resources and torques",
            width = PT.Fixed(84),
        ),
    )

    return pretty_terminal(
        PT.Rule(rainbow("the end"); title_alignment = :c, width = PT.Fixed(84))
    )
end
