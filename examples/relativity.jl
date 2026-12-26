## Description #############################################################################
#
# Show a short text about special relativity, the Markdown file `examples/relativity.md`,
# which has equations and figures.
#
# The equations are written in LaTeX with dollar signs. They are shown as Unicode text,
# or as typeset images if the terminal draws images (kitty, Ghostty, rex, iTerm2, WezTerm,
# VS Code) and NodeJS_22_jll.jl and resvg_jll.jl are installed.
#
# The figures are the files in `examples/figures`, created by `make_figures.jl` in that
# directory. Those terminals show them with nothing else installed. The other terminals
# show them with half blocks if FileIO.jl and ImageIO.jl are installed, and replace them
# by their descriptions otherwise.
#
# Run it from the root of the repository with:
#
#     julia --project=. examples/relativity.jl
#
# The way of drawing the images is detected from the terminal. To force one, pass `kitty`,
# `iterm2`, `blocks`, or `none` as an argument:
#
#     julia --project=. examples/relativity.jl kitty
#
# The optional packages are not dependencies of PrettyTerminals.jl. To try the example
# with them, use a temporary environment:
#
#     julia -e 'using Pkg; Pkg.activate(; temp = true); Pkg.develop(; path = ".");
#               Pkg.add(["FileIO", "ImageIO", "NodeJS_22_jll", "resvg_jll"]);
#               include("examples/relativity.jl")'
#
############################################################################################

using PrettyTerminals

import PrettyTerminals as PT
import StyledStrings: Face

# The optional packages are loaded if they are installed.
for package in (:FileIO, :ImageIO, :NodeJS_22_jll, :resvg_jll)
    try
        @eval import $package
    catch
    end
end

text = read(joinpath(@__DIR__, "relativity.md"), String)

############################################################################################
#                                          Format                                          #
############################################################################################

# The title is a band, and the sections have a bar.
title = PT.HeadingStyle(;
    text       = Face(; foreground = 0x16161e, weight = :bold),
    background = Face(; background = 0x7aa2f7),
)

section = PT.HeadingStyle(; text = Face(; foreground = 0x7aa2f7, weight = :bold))

headings = (
    (;
        underline     = :none,
        width         = PT.Fill(),
        inner_padding = (; top = 1, bottom = 1, left = 3),
        style         = title,
    ),
    (; bar = "▌", underline = :none, style = section),
)

# The equations are centered in the document.
math = (; width = PT.Fill(), alignment = :c)

# The figures are regions with a border, centered by their margins. The picture takes the
# whole region, and the caption of each figure, which is the title after its path in the
# Markdown file, is in the bottom border.
image = (;
    width  = PT.Fill(),
    margin = (; left = 9, right = 9),
    border = :rounded,
    style  = PT.ImageStyle(; border = Face(; foreground = 0x565f89)),
)

############################################################################################
#                                          Output                                          #
############################################################################################

# Way of drawing the images: the first argument, or the one detected from the terminal.
graphics = isempty(ARGS) ? nothing : Symbol(first(ARGS))

pretty_terminal(
    PT.MarkdownText(
        text;
        image_root = @__DIR__,
        headings,
        math,
        image,
        width  = PT.Fixed(84),
        margin = (; left = 2),
    );
    graphics,
)
