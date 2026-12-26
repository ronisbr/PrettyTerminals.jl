## Description #############################################################################
#
# Showcase of PrettyTerminals.jl: every element, the layout system, themes, custom
# elements, progress indicators, logging, and a live dashboard.
#
# Run it from the root of the repository with:
#
#     julia --project=. examples/showcase.jl
#
# Pass `fast` as an argument to skip the pauses of the animated parts:
#
#     julia --project=. examples/showcase.jl fast
#
############################################################################################

using Dates
using Logging
using PrettyTerminals
using StyledStrings

import PrettyTerminals as PT
import StyledStrings: Face

############################################################################################
#                                         Helpers                                          #
############################################################################################

# Time between two steps of the animated parts [s].
const STEP_TIME = "fast" in ARGS ? 0.0 : 0.04

"""
    section(title::String) -> Nothing

Print the heading of a section of the showcase with the `title`.
"""
function section(title::String)
    println()
    pretty_terminal(
        PT.Rule(
            title;
            title_alignment = :c,
            line = :double,
            style = PT.RuleStyle(; title = Face(; foreground = :cyan, weight = :bold)),
        ),
    )
    println()

    return nothing
end

"""
    show_case(description::String, el) -> Nothing

Print the `description` followed by the element `el` and an empty line.
"""
function show_case(description::String, el; kwargs...)
    pretty_terminal(PT.TextBlock(styled"{bold:▸ $description}"))
    pretty_terminal(el; kwargs...)
    println()

    return nothing
end

############################################################################################
#                                           Text                                           #
############################################################################################

section("Text")

text = "The quick brown fox jumps over the lazy dog. "^2

show_case(
    "TextBlock: wrapped and centered in 40 columns",
    PT.TextBlock(text; width = PT.Fixed(40), alignment = :c),
)

show_case(
    "TextBlock: styled string beneath a default face",
    PT.TextBlock(
        styled"Italic by default, with an {red:explicit} and a {bold,green:bold} word.";
        style = PT.TextBlockStyle(; text = Face(; slant = :italic)),
    ),
)

show_case(
    "Overflow: wrap, crop, and ellipsis in 24 columns",
    PT.HStack(
        PT.TextBlock(text; overflow = :wrap, width = PT.Fixed(24)),
        PT.TextBlock(text; overflow = :crop, width = PT.Fixed(24)),
        PT.TextBlock(text; overflow = :ellipsis, width = PT.Fixed(24));
        gap = 3,
        divider = :single,
    ),
)

show_case("Wide characters are measured correctly", PT.Panel("日本語のテキスト 🚀"))

############################################################################################
#                                     Rules and Panels                                     #
############################################################################################

section("Rules and Panels")

show_case(
    "Rule: lines and title alignments",
    PT.VStack(
        PT.Rule(),
        PT.Rule("Left"),
        PT.Rule("Centered"; title_alignment = :c, line = :double),
        PT.Rule("Right"; title_alignment = :r, line = :thick);
        width = PT.Fixed(60),
    ),
)

show_case(
    "Panel: title and subtitle",
    PT.Panel("Content"; title = "Title", subtitle = "Subtitle", width = PT.Fixed(40)),
)

borders = (:rounded, :single, :double, :thick, :ascii)

show_case(
    "Panel: borders",
    PT.HStack(
        (PT.Panel(":$b"; border = b, width = PT.Fixed(13)) for b in borders)...; gap = 1
    ),
)

show_case(
    "Panel: inner padding and colored border",
    PT.HStack(
        PT.Panel("default"),
        PT.Panel("tight"; inner_padding = (;)),
        PT.Panel("roomy"; inner_padding = (; top = 1, bottom = 1, left = 3, right = 3)),
        PT.Panel(
            "styled";
            title = "Alert",
            style = PT.PanelStyle(;
                border = Face(; foreground = :red),
                title  = Face(; foreground = :red, weight = :bold),
            ),
        );
        gap = 1,
    ),
)

############################################################################################
#                                          Layout                                          #
############################################################################################

section("Layout")

row(width) = PT.Panel(string(width); width)

show_case(
    "Widths in a vertical stack of 70 columns",
    PT.VStack(
        row(PT.Fixed(30)),
        row(PT.Fit()),
        row(PT.Fraction(1 // 2)),
        row(PT.Fill());
        width = PT.Fixed(70),
    ),
)

show_case(
    "Widths in a horizontal stack: the remaining space is split by weight",
    PT.HStack(
        PT.Panel("Fixed(14)"; width = PT.Fixed(14)),
        PT.Panel("Fill(1)"; width = PT.Fill(1)),
        PT.Panel("Fill(2)"; width = PT.Fill(2)),
        PT.Panel("Fit()");
        width = PT.Fixed(70),
    ),
)

show_case(
    "Heights and vertical alignment",
    PT.HStack(
        PT.Panel("one\ntwo\nthree\nfour"),
        PT.Panel("fit"),
        PT.Panel("fill"; height = PT.Fill()),
        PT.Panel("middle"; height = PT.Fill(), vertical_alignment = :m),
        PT.Panel("bottom"; height = PT.Fill(), vertical_alignment = :b);
        gap = 1,
    ),
)

show_case(
    "Alignment, padding, and margin",
    PT.Panel(
        PT.TextBlock(
            "content";
            width = PT.Fixed(24),
            alignment = :r,
            padding = (; top = 1, right = 2),
        );
        margin = (; left = 6),
    ),
)

show_case(
    "Spacer: push apart and add blank lines",
    PT.Panel(
        PT.VStack(
            PT.HStack("left", PT.Spacer(; width = PT.Fill()), "right"; width = PT.Fill()),
            PT.Spacer(; height = PT.Fixed(1)),
            "below a blank line";
            width = PT.Fill(),
        );
        width = PT.Fixed(44),
    ),
)

a = PT.Panel("A\nB\nC")
b = PT.Panel("b")

show_case(
    "HStack: gap, divider, and cross alignment",
    PT.HStack(a, b, "text"; gap = 3, divider = :single, cross_alignment = :m),
)

show_case(
    "VStack: gap and cross alignment",
    PT.VStack("first", b, "a longer last line"; gap = 1, cross_alignment = :c),
)

cell(text) = PT.Panel(text; width = PT.Fill(), height = PT.Fill())

show_case(
    "Grid: sized columns with rows of equal height",
    PT.Grid(
        [cell("position") cell("velocity\n[km/s]"); cell("attitude") cell("rate")];
        columns = [PT.Fixed(16), PT.Fill()],
        gap = (; columns = 1),
        width = PT.Fixed(48),
    ),
)

############################################################################################
#                                     Structured Data                                      #
############################################################################################

section("Structured Data")

pairs = ["t" => 120.0, "step" => 0.5, "frame" => :J2000, "status" => PT.Badge("OK")]

show_case(
    "KeyValue: default, and right-aligned keys with another separator",
    PT.HStack(
        PT.KeyValue(pairs),
        PT.KeyValue(pairs; key_alignment = :r, separator = " =");
        gap = 6,
    ),
)

items = ["Position", "Velocity", ["Inertial", "Rotating"], "Attitude"]

show_case(
    "List: markers",
    PT.HStack(
        PT.List(items),
        PT.List(items; marker = :number),
        PT.List(items; marker = :alpha),
        PT.List(items; marker = :roman),
        PT.List(items; marker = "->");
        gap = 4,
    ),
)

root = PT.TreeNode(
    "src",
    [
        PT.TreeNode("text", ["wrap.jl", "crop.jl"]),
        PT.TreeNode(PT.Badge("new"; format = PT.badge_format__brackets), ["live.jl"]),
        "types.jl",
    ],
)

show_case(
    "Tree: guides and indentation",
    PT.HStack(
        PT.Tree(root),
        PT.Tree(root; guides = :rounded, indent = 4),
        PT.Tree(root; format = PT.TreeFormat(; guides = :double));
        gap = 6,
    ),
)

data = ["Position" 7000.0 "km"; "Velocity" 7.5 "km/s"; "Inclination" 98.2 "°"]

show_case(
    "Table: PrettyTables.jl output as an element",
    PT.Panel(
        PT.Table(
            data; column_labels = ["Quantity", "Value", "Unit"], alignment = [:l, :r, :l]
        );
        title = "Orbit",
    ),
)

show_case(
    "Badge: styles and formats",
    PT.HStack(
        PT.Badge(
            "PASS";
            style = PT.BadgeStyle(;
                badge = Face(; foreground = :black, background = :green)
            ),
        ),
        PT.Badge(
            "FAIL";
            style = PT.BadgeStyle(; badge = Face(; foreground = :white, background = :red)),
        ),
        PT.Badge("SKIP"; format = PT.badge_format__brackets);
        gap = 1,
    ),
)

############################################################################################
#                                    Code and Markdown                                     #
############################################################################################

section("Code and Markdown")

source = """
function propagate!(orbp, Δt::Number)
    # Advance the mean elements and convert to the inertial frame.
    r_i, v_i = sgp4!(orbp.sgp4d, Δt / 60)
    return r_i, v_i
end"""

show_case(
    "Code: syntax highlighting with line numbers",
    PT.Panel(PT.Code(source; language = "julia", line_numbers = true); title = "sgp4.jl"),
)

markdown = """
# Orbit propagator

The propagator uses the *SGP4* model with **TLE** inputs. Call `propagate!` to advance.

## Steps

1. Parse the TLE.
2. Initialize the propagator:
    - mean elements;
    - drag terms.
3. Propagate.

> The output frame is TEME.

```julia
r_i, v_i = propagate!(orbp, 60.0)
```

| Quantity | Unit |
|:---------|:-----|
| Position | km   |
| Velocity | km/s |

!!! note
    The time is given in seconds from the epoch.
"""

show_case("MarkdownText: default", PT.MarkdownText(markdown; width = PT.Fixed(70)))

show_case(
    "MarkdownText: level-1 headings as rules",
    PT.MarkdownText(
        "# Heading\n\nSome text."; headings = ((; rule = :thick),), width = PT.Fixed(40)
    ),
)

############################################################################################
#                                          Charts                                          #
############################################################################################

section("Charts")

show_case(
    "Bar: horizontal bar chart",
    PT.Bar(["Drag" => 3.2, "SRP" => 0.6, "Gravity gradient" => 4.1, "Magnetic" => 1.9]),
)

show_case(
    "Bar: fixed maximum and width",
    PT.Bar((; a = 25, b = 50, c = 75); maximum = 100, width = PT.Fixed(50)),
)

show_case(
    "Gauge: formats",
    PT.VStack(
        PT.Gauge(0.58; label = "Disk  "),
        PT.Gauge(0.91; label = "Memory", format = PT.gauge_format__blocks),
        PT.Gauge(0.25; label = "CPU   ", format = PT.gauge_format__ascii);
        width = PT.Fixed(56),
    ),
)

series = [sin(t) * exp(-t / 20) for t in 0:0.25:40]

show_case(
    "Sparkline: full series, averaged to 30 columns, and inside other elements",
    PT.KeyValue([
        "damped"   => PT.Sparkline(series),
        "averaged" => PT.Sparkline(series; width = PT.Fixed(30)),
        "ramp"     => PT.Sparkline(1:20),
    ]),
)

############################################################################################
#                                          Themes                                          #
############################################################################################

section("Themes")

themed = PT.VStack(
    PT.Rule("Themed"),
    PT.Panel(PT.Tree(PT.TreeNode("root", ["a", "b"])); title = "Title");
    width = PT.Fixed(36),
)

theme = PT.Theme(;
    panel_format = PT.PanelFormat(; border = :double, title_alignment = :c),
    panel_style  = PT.PanelStyle(; border = Face(; foreground = :magenta)),
    rule_format  = PT.RuleFormat(; line = :double),
    rule_style   = PT.RuleStyle(; line = Face(; foreground = :magenta)),
)

show_case("Without a theme", themed)

pretty_terminal(PT.TextBlock(styled"{bold:▸ Inside `with_theme`}"))

PT.with_theme(theme) do
    pretty_terminal(themed)

    # What the element sets has precedence over the theme.
    return pretty_terminal(
        PT.Panel("The element wins"; border = :rounded, width = PT.Fixed(36))
    )
end

println()

show_case("Theme of one call: `theme = PT.theme__ascii`", themed; theme = PT.theme__ascii)
show_case("Terminal without Unicode: `unicode = false`", themed; unicode = false)

############################################################################################
#                                         Printing                                         #
############################################################################################

section("Printing")

str = pretty_terminal(
    String,
    PT.Panel("To a string"; title = "String");
    display_size = (24, 30),
    color = false,
)

show_case(
    "Rendering to a string, without colors and with a given display size",
    PT.Code(repr(str); language = "julia"),
)

io = IOBuffer()
pretty_terminal(io, PT.Rule("To a stream"); display_size = (24, 30), unicode = false)

show_case("Rendering to a stream, in ASCII", PT.TextBlock(String(take!(io))))

pretty_terminal(PT.TextBlock(styled"{bold:▸ `show` is compact; `print` renders}"))
show(stdout, PT.Panel("Hello"; title = "Title"))
println()
print(PT.Panel("Hello"; title = "Title"))
println()

############################################################################################
#                                     Custom Elements                                      #
############################################################################################

section("Custom Elements")

# == Conversion of an Existing Type ========================================================

struct Vec3
    x::Float64
    y::Float64
    z::Float64
end

PT.element(v::Vec3) = PT.KeyValue(["x" => v.x, "y" => v.y, "z" => v.z])

show_case(
    "`PT.element` converts a type into elements",
    PT.HStack(
        PT.Panel(Vec3(7000.0, 0.0, 0.0); title = "r_i [km]"),
        PT.Panel(Vec3(0.0, 7.5, 0.0); title = "v_i [km/s]");
        gap = 1,
    ),
)

# == New Element ===========================================================================

@kwdef struct RatingFormat
    full::Union{Nothing, String}  = nothing
    empty::Union{Nothing, String} = nothing
end

@kwdef struct RatingStyle
    full::Union{Nothing, Face}  = nothing
    empty::Union{Nothing, Face} = nothing
end

struct Rating <: PT.AbstractElement
    content::Int
    layout::PT.Layout
    format::RatingFormat
    style::RatingStyle
    maximum::Int
end

function Rating(n::Int; maximum::Int = 5, style = RatingStyle(), kwargs...)
    return Rating(n, PT.Layout(; kwargs...), RatingFormat(), style, maximum)
end

PT.default_element_theme(::Type{RatingFormat}) = RatingFormat(; full = "★", empty = "☆")

function PT.default_element_theme(::Type{RatingStyle})
    return RatingStyle(; full = Face(; foreground = :yellow))
end

PT.ascii_element_theme(::Type{RatingFormat}) = RatingFormat(; full = "*", empty = "-")

PT.measure_content(el::Rating, ::PT.RenderContext) = PT.Measurement(1, el.maximum)

function PT.render_content(el::Rating, ctx::PT.RenderContext, width::Int, height)
    fmt  = PT.themed_format(el, ctx)
    sty  = PT.themed_style(el, ctx)
    full = fmt.full^el.content
    line = styled"{$(sty.full):$full}" * fmt.empty^(el.maximum - el.content)

    return PT.RenderedBlock([line])
end

ratings = PT.Panel(
    PT.KeyValue([
        "default"  => Rating(3),
        "centered" => Rating(4; width = PT.Fixed(11), alignment = :c),
        "cropped"  => Rating(2; width = PT.Fixed(3), overflow = :ellipsis),
    ]);
    title = "Ratings",
)

show_case("A new element gets layout, themes, and the ASCII fallback", ratings)
show_case("The same, in ASCII", ratings; unicode = false)

show_case(
    "The same, with a theme",
    ratings;
    theme = PT.Theme(; rating_format = RatingFormat(; full = "●", empty = "○")),
)

############################################################################################
#                                         Logging                                          #
############################################################################################

section("Logging")

pretty_terminal(PT.TextBlock(styled"{bold:▸ PrettyLogger with the standard macros}"))

with_logger(PT.PrettyLogger(stdout; min_level = Logging.Debug)) do
    @info "Propagation started" orbit = :sso step = 0.5
    @warn "Eclipse entry" duration = "35 min"
    @error "Wheel saturation" wheel = 3 speed = "6000 rpm"
    @debug "Jacobian updated"

    try
        sqrt(-1)
    catch e
        @error "Step failed" step = 12 exception = e
    end
end

println()
pretty_terminal(PT.TextBlock(styled"{bold:▸ Simulation time and the `_time` override}"))

sim_time = Ref(0.0)

with_logger(PT.PrettyLogger(stdout; time_source = () -> sim_time[])) do
    sim_time[] = 1500.0
    @info "Step done"
    @info "Eclipse entry found" _time = 1432.7
end

println()

record(format) = PT.LogRecord(
    :info,
    "Propagation started",
    ["orbit" => :sso, "step" => 0.5];
    time = DateTime(2026, 1, 1, 12, 0, 1),
    source = "Main sim.jl:12",
    format,
)

show_case("LogRecord: tree arrangement (default)", record(PT.log_format__tree))
show_case("LogRecord: inline arrangement", record(PT.log_format__inline))
show_case("LogRecord: columns arrangement", record(PT.log_format__columns))

show_case(
    "LogRecord: custom format",
    record(
        PT.LogFormat(;
            show_source  = true,
            time_format  = "yyyy-mm-dd HH:MM:SS",
            level_labels = [Logging.Info => "NOTE"],
            guides       = :rounded,
        ),
    ),
)

show_case(
    "LogRecord: values with several lines and nested elements",
    PT.LogRecord(
        :info,
        "State",
        [
            "mode"   => :nominal,
            "matrix" => "1 0 0\n0 1 0\n0 0 1",
            "orbit"  => PT.KeyValue(["a" => "7000 km", "e" => 0.001]),
        ];
        time = 120.0,
    ),
)

buffer = PT.LogBuffer(100)

with_logger(PT.PrettyLogger(stdout; buffer, time_source = () -> 12.5)) do
    for k in 1:8
        @info "Step $k done"
    end
end

show_case(
    "LogBuffer and LogView: the latest records in a pane",
    PT.HStack(
        PT.Panel(
            PT.LogView(buffer; height = PT.Fixed(4)); title = "Log", width = PT.Fill()
        ),
        PT.Panel(
            PT.KeyValue(["t" => "120 s", "dt" => "0.5 s"]);
            title = "Status",
            height = PT.Fill(),
        );
        gap = 1,
        width = PT.Fixed(64),
    ),
)

############################################################################################
#                                         Progress                                         #
############################################################################################

section("Progress")

line(; kwargs...) = PT.ProgressLine(;
    description = "Propagating", count = 58, total = 100, elapsed = 12, kwargs...
)

show_case(
    "ProgressLine: the element behind every bar and spinner",
    PT.VStack(
        line(),
        line(; columns = [:description, :count, :bar, :eta]),
        line(; columns = [:bar, :percentage], filled = "█", track = "░", track_start = "░"),
        PT.ProgressLine(; description = "Loading", elapsed = 3.4),
        PT.ProgressLine(;
            description = "Done", count = 100, total = 100, elapsed = 75, done = true
        );
        width = PT.Fixed(64),
    ),
)

pretty_terminal(PT.TextBlock(styled"{bold:▸ Animated: iterator, manual bar, and spinner}"))

for k in PT.progress(1:60; description = "Iterator")
    sleep(STEP_TIME)
end

bar = PT.ProgressBar(; total = 40, description = "Manual")

for k in 1:40
    sleep(STEP_TIME)
    PT.next!(bar; description = k < 20 ? "Manual (first half)" : "Manual (second half)")
end

PT.finish!(bar)

spinner = PT.start!(PT.Spinner(; description = "Loading ephemeris"))
sleep(30 * STEP_TIME)
PT.finish!(spinner)

# Bars started together are stacked, and messages are printed above them.
first_bar  = PT.ProgressBar(; total = 50, description = "Case 1")
second_bar = PT.ProgressBar(; total = 25, description = "Case 2", transient = true)

PT.start!(first_bar)
PT.start!(second_bar)

for k in 1:50
    sleep(STEP_TIME)
    PT.next!(first_bar)
    k % 2 == 0 && PT.next!(second_bar)
    k == 25 && pretty_terminal(PT.TextBlock("Printed above the bars at half-way."))
    k == 50 && PT.finish!(second_bar)
end

PT.finish!(first_bar)

############################################################################################
#                                       Live Output                                        #
############################################################################################

section("Live Output")

"""
    status_panel(k::Int, n::Int, history::Vector{Float64}) -> PT.Panel

Create the status panel of the dashboard for the step `k` of `n`, with the `history` of
the altitude.
"""
function status_panel(k::Int, n::Int, history::Vector{Float64})
    mode =
        k < n ÷ 2 ? PT.Badge("SUN") :
        PT.Badge("ECLIPSE"; format = PT.badge_format__brackets)

    return PT.Panel(
        PT.VStack(
            PT.KeyValue([
                "t"        => "$(round(0.5k; digits = 1)) s",
                "altitude" => "$(round(history[end]; digits = 2)) km",
                "mode"     => mode,
                "trend"    => PT.Sparkline(history; width = PT.Fixed(20)),
            ]),
            PT.Spacer(; height = PT.Fixed(1)),
            PT.Gauge(k / n; label = "Battery");
            width = PT.Fill(),
        );
        title = "Status",
        width = PT.Fixed(40),
        height = PT.Fill(),
    )
end

n          = 150
history    = Float64[]
log_buffer = PT.LogBuffer(200)
sim_bar    = PT.ProgressBar(; total = n, description = "Propagating")
sim_step   = Ref(0)

with_logger(
    PT.PrettyLogger(stdout; buffer = log_buffer, time_source = () -> 0.5sim_step[])
) do
    PT.live() do region
        # The view is called for each frame; it must only build elements.
        PT.update!(region) do
            return PT.VStack(
                PT.Rule("Simulation"; title_alignment = :c),
                PT.HStack(
                    PT.Panel(
                        PT.LogView(log_buffer; height = PT.Fixed(8));
                        title = "Log",
                        width = PT.Fill(),
                    ),
                    status_panel(sim_step[], n, history);
                    gap = 1,
                    width = PT.Fill(),
                ),
                sim_bar;
                width = PT.Fill(),
            )
        end

        for k in 1:n
            sleep(STEP_TIME)

            sim_step[] = k
            push!(history, 700 + 5sin(k / 8) * exp(-k / 100))

            # Records go to the buffer shown in the log pane.
            k % 10 == 0 && @info "Checkpoint" step = k
            k == n ÷ 2 && @warn "Eclipse entry"

            # Printed permanently above the region, in the scrollback.
            k == 100 && pretty_terminal(PT.TextBlock(styled"{green:✔} Two thirds done."))

            # Advance the bar, which also requests a draw of the region.
            PT.next!(sim_bar)
        end

        # Mark the bar as done so that the final frame shows it completed.
        return PT.finish!(sim_bar)
    end
end

println()
pretty_terminal(PT.Panel(styled"{bold,green:Showcase finished.}"; border = :double))
