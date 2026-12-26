## Description #############################################################################
#
# Create the figures of the text about special relativity, `examples/relativity.md`:
#
#   - `lorentz_factor.png`: the Lorentz factor as a function of the speed;
#   - `spacetime.png`: a spacetime diagram with the axes of two observers.
#
# The figures are drawn with CairoMakie.jl using the dark theme of SatelliteAnalysis.jl.
# Those packages are not dependencies of PrettyTerminals.jl. Hence, run this script from
# the root of the repository with a temporary environment:
#
#     julia -e 'using Pkg; Pkg.activate(; temp = true);
#               Pkg.add(["CairoMakie", "SatelliteAnalysis"]);
#               include("examples/figures/make_figures.jl")'
#
############################################################################################

using CairoMakie
using SatelliteAnalysis

# Size of the figures, which are exported with twice this number of pixels.
const FIGURE_SIZE = (800, 400)

# Speed of the moving observer of the spacetime diagram, as a fraction of that of light.
const β = 0.5

"""
    lorentz_factor(colors::Vector) -> Figure

Plot the Lorentz factor as a function of the speed, using the `colors` of the theme. The
points mark the values that are in the table of the text.
"""
function lorentz_factor(colors::Vector)
    fig = Figure(; size = FIGURE_SIZE)

    ax = Axis(
        fig[1, 1];
        xlabel = L"\beta = v / c",
        ylabel = L"\gamma",
        xticks = 0:0.2:1,
        yticks = 1:7,
        limits = (0, 1.03, 0.7, 7.3),
    )

    speeds = range(0, sqrt(1 - 1 / 7.3^2); length = 500)

    vlines!(ax, 1; color = colors[2], linestyle = :dash, label = "Speed of light")
    lines!(ax, speeds, @. 1 / sqrt(1 - speeds^2); color = colors[1], label = L"\gamma")

    marks = [0.5, 0.9]

    scatter!(ax, marks, @. 1 / sqrt(1 - marks^2); color = colors[3], markersize = 14)

    axislegend(ax; position = :lt)

    return fig
end

"""
    spacetime(colors::Vector) -> Figure

Draw a spacetime diagram with the axes of an observer at rest and of an observer that
moves with the speed `β`, using the `colors` of the theme. The dashed lines are the paths
of two light rays.
"""
function spacetime(colors::Vector)
    fig = Figure(; size = FIGURE_SIZE)

    ax = Axis(
        fig[1, 1];
        xlabel = L"x",
        ylabel = L"c t",
        aspect = DataAspect(),
        limits = (-1.3, 1.3, 0, 1.3),
    )

    # Paths of the light rays that leave the origin.
    lines!(ax, [-1.3, 0, 1.3], [1.3, 0, 1.3]; color = colors[2], linestyle = :dash)

    # Axes of the moving observer: both lean toward the light ray by the same angle.
    lines!(ax, [0, 1.3 * β], [0, 1.3]; color = colors[1])
    lines!(ax, [0, 1.3], [0, 1.3 * β]; color = colors[1])

    # Events that are simultaneous for the moving observer, but not for the one at rest.
    events_x = [0.4, 0.8]
    events_t = @. 0.5 + β * (events_x - 0.4)

    lines!(ax, events_x, events_t; color = colors[3], linestyle = :dot)
    scatter!(ax, events_x, events_t; color = colors[3], markersize = 14)

    # The labels are placed beside the lines that they name.
    text!(ax, 0.54, 1.2; text = L"c t'", align = (:right, :center))
    text!(ax, 1.2, 0.52; text = L"x'", align = (:center, :top))
    text!(ax, 1.1, 0.98; text = "light", align = (:left, :center), color = colors[2])

    return fig
end

with_theme(SatelliteAnalysis.makie_theme(:dark)) do
    colors = SatelliteAnalysis.makie_palette(3; variant = :dark)

    for (name, plot) in ("lorentz_factor" => lorentz_factor, "spacetime" => spacetime)
        path = joinpath(@__DIR__, name * ".png")
        save(path, plot(colors); px_per_unit = 2)
        println("Wrote ", path)
    end
end
