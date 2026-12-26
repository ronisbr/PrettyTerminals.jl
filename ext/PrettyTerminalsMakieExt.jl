module PrettyTerminalsMakieExt

using Makie
using PrettyTerminals

import PrettyTerminals: _figure_details

"""
    _figure_details(x::Union{Makie.Figure, Makie.FigureAxisPlot, Makie.Scene}, info::NamedTuple) -> Vector{Any}

Return the elements shown under the figure `x` of **Makie.jl** in the debugging mode of the
display of figures: the backend, the size and the layout of the figure, the image, the
time taken to render it, the tree of its blocks with their plots, and the number of atomic
plots.
"""
function _figure_details(
    x::Union{Makie.Figure, Makie.FigureAxisPlot, Makie.Scene}, info::NamedTuple
)
    scene  = Makie.get_scene(x)
    figure = x isa Makie.FigureAxisPlot ? x.figure : x
    times  = info.unicode ? "×" : "x"
    width  = first(size(scene))
    area   = join(size(scene), " $times ")

    image = PrettyTerminals._figure_details__image(info)

    # The backend does not always report how many pixels it draws per unit of the figure.
    # Hence, it is obtained from the image.
    if width > 0 && last(info.pixels) > 0
        image *= ", px_per_unit $(round(last(info.pixels) / width; digits = 2))"
    end

    rows = Pair{String, String}["Backend" => _backend()]

    if figure isa Makie.Figure
        layout = join(size(figure.layout), " $times ")
        push!(rows, "Figure" => "$area, layout $layout")
    else
        push!(rows, "Scene" => area)
    end

    push!(rows, "Image" => image)
    push!(rows, "Render" => PrettyTerminals._figure_details__render(info))

    tree = if figure isa Makie.Figure
        nodes = [_block_node(block, info.unicode) for block in figure.content]
        PrettyTerminals.TreeNode("Figure", nodes)
    else
        _scene_node(scene)
    end

    n = length(Makie.collect_atomic_plots(scene))

    return Any[
        PrettyTerminals.KeyValue(rows),
        PrettyTerminals.Tree(tree),
        "$n atomic plot$(n == 1 ? "" : "s")",
    ]
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _backend() -> String

Return the name and the version of the active backend of **Makie.jl**, followed by the
version of **Makie.jl** itself.
"""
function _backend()
    backend = Makie.current_backend()
    makie   = "Makie $(pkgversion(Makie))"

    ismissing(backend) && return "none ($makie)"

    version = pkgversion(backend)
    name    = string(nameof(backend))

    return isnothing(version) ? "$name ($makie)" : "$name $version ($makie)"
end

"""
    _block_node(block, unicode::Bool) -> PrettyTerminals.TreeNode

Return the node of the tree for the `block` of a figure: its position in the layout, its
type, its title, and its limits, with one child for each of its plots. If `unicode` is
`false`, only ASCII characters are used.
"""
function _block_node(block, unicode::Bool)
    T     = typeof(block)
    parts = String[]

    content = Makie.GridLayoutBase.gridcontent(block)

    if !isnothing(content)
        push!(parts, "[$(_span(content.span.rows)), $(_span(content.span.cols))]")
    end

    push!(parts, string(nameof(T)))

    if hasfield(T, :title)
        title = Makie.to_value(block.title)
        title isa AbstractString && !isempty(title) && push!(parts, "\"$title\"")
    end

    label = join(parts, " ")

    if hasfield(T, :finallimits)
        limits = _limits(Makie.to_value(block.finallimits), unicode)
        isempty(limits) || (label *= "  " * limits)
    end

    plots = if hasfield(T, :scene) && block.scene isa Makie.Scene
        String[_plot_name(plot) for plot in block.scene.plots]
    else
        String[]
    end

    return PrettyTerminals.TreeNode(label, plots)
end

"""
    _scene_node(scene::Makie.Scene) -> PrettyTerminals.TreeNode

Return the node of the tree for the `scene`, with one child for each of its plots and of
its child scenes.
"""
function _scene_node(scene::Makie.Scene)
    nodes = Any[_plot_name(plot) for plot in scene.plots]
    append!(nodes, _scene_node(child) for child in scene.children)

    return PrettyTerminals.TreeNode("Scene", nodes)
end

"""
    _plot_name(plot) -> String

Return the name of the function that creates the `plot`, such as `lines`.
"""
_plot_name(plot) = string(nameof(Makie.plotfunc(plot)))

"""
    _span(range::AbstractUnitRange) -> String

Return the rows or the columns of a layout in the `range` as an index: `2` or `1:2`.
"""
function _span(range::AbstractUnitRange)
    return length(range) == 1 ? string(first(range)) : "$(first(range)):$(last(range))"
end

"""
    _limits(rect, unicode::Bool) -> String

Return the limits of the axes in the rectangle `rect`, such as `x 0…10, y -1…1`. If
`unicode` is `false`, only ASCII characters are used.
"""
function _limits(rect, unicode::Bool)
    (hasproperty(rect, :origin) && hasproperty(rect, :widths)) || return ""

    to     = unicode ? "…" : ".."
    names  = ("x", "y", "z")
    limits = String[]

    for (name, low, span) in zip(names, rect.origin, rect.widths)
        push!(limits, "$name $(_number(low))$to$(_number(low + span))")
    end

    return join(limits, ", ")
end

"""
    _number(value::Real) -> String

Return the `value` with at most four significant digits and without a fractional part that
is zero.
"""
function _number(value::Real)
    isfinite(value) || return string(value)

    rounded = round(Float64(value); sigdigits = 4)

    return isinteger(rounded) && abs(rounded) < 1e15 ? string(Int(rounded)) :
           string(rounded)
end

end # module PrettyTerminalsMakieExt
