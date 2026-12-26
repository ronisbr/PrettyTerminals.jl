module PrettyTerminalsMathJaxExt

using Base64
using LazyArtifacts
using NodeJS_22_jll
using PrettyTerminals
using resvg_jll

# Version of MathJax in the artifacts of the package.
const _MATHJAX_VERSION = "4.1.3"

# Script that typesets expressions with MathJax.
const _SCRIPT = joinpath(@__DIR__, "mathjax_typeset.js")

"""
    _typeset(sources::Vector{String}, inks::Vector{UInt32}, paths::Vector{String}, font_size::Int, cell_width::Int, cell_height::Int) -> Vector{Bool}

Typeset the LaTeX expressions `sources` with MathJax and write each of them as a PNG file
to the corresponding entry of `paths`, with the color of the corresponding entry of `inks`,
given as `0xRRGGBB`, and a transparent background. The font has `font_size` pixels, and the
size of each image is a whole number of cells with `cell_width` × `cell_height` pixels.

Return whether each expression was typeset; an expression that is not valid LaTeX is not.
MathJax is downloaded when this function is called for the first time.
"""
function _typeset(
    sources::Vector{String},
    inks::Vector{UInt32},
    paths::Vector{String},
    font_size::Int,
    cell_width::Int,
    cell_height::Int,
)
    mathjax = joinpath(artifact"mathjax", "package")
    font    = joinpath(artifact"mathjax_newcm_font", "package")
    done    = fill(false, length(sources))

    mktempdir() do directory
        # Each line of the file of jobs has the color and the expression of one image. The
        # expression is encoded, because it can have any character.
        jobs = joinpath(directory, "jobs.tsv")

        open(jobs, "w") do io
            for (source, ink) in zip(sources, inks)
                color = string(ink & 0x00ffffff; base = 16, pad = 6)
                println(io, '#', color, '\t', base64encode(source))
            end
        end

        # All the expressions are typeset by one process, which writes an SVG file for
        # each valid expression.
        sizes   = (font_size, cell_width, cell_height)
        command = `$(node()) $_SCRIPT $mathjax $font $jobs $directory $sizes`

        run(pipeline(command; stdout = devnull))

        for (i, path) in enumerate(paths)
            svg = joinpath(directory, "$i.svg")
            isfile(svg) || continue

            # The image is moved to its place only when it is complete.
            png = joinpath(directory, "$i.png")
            run(pipeline(`$(resvg()) $svg $png`; stdout = devnull))
            mv(png, path; force = true)

            done[i] = true
        end
    end

    return done
end

function __init__()
    PrettyTerminals._MATH_ENGINE[] = (;
        id = "mathjax-" * _MATHJAX_VERSION, typeset = _typeset
    )

    return nothing
end

end # module PrettyTerminalsMathJaxExt
