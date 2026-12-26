# StyledStrings.jl selects the escape sequences from the terminal announced by these
# variables, which are read only once. Hence, set them before anything is printed, so that
# the outputs are the same on every machine.
ENV["COLORTERM"] = "truecolor"
ENV["TERM"]      = "xterm-256color"

using Dates
using Logging
using Test

using ColorTypes
using FileIO
using Makie
using NodeJS_22_jll
using PrettyTerminals
using ProgressLogging
using StyledStrings
using TerminalPager
using resvg_jll

import PrettyTerminals as PT
import StyledStrings: Face

############################################################################################
#                                         Helpers                                          #
############################################################################################

# Directory with the expected outputs.
const REFERENCE_DIR = joinpath(@__DIR__, "references")

# If `true`, the reference files are rewritten with the current outputs instead of compared.
const UPDATE_REFERENCES = get(ENV, "PRETTY_TERMINALS_UPDATE_REFERENCES", "false") == "true"

"""
    render_string(el; kwargs...) -> String

Render `el` without colors in a display with 24 lines and 60 columns. The keywords are
passed to `pretty_terminal` and can override these defaults.
"""
function render_string(
    el; display_size = (24, 60), color = false, unicode = true, kwargs...
)
    return pretty_terminal(String, el; display_size, color, unicode, kwargs...)
end

"""
    test_reference(name::String, el; kwargs...) -> Nothing

Test that the output of `el`, rendered by `render_string` with the keywords, is equal to
the content of the reference file `name`.
"""
function test_reference(name::String, el; kwargs...)
    path   = joinpath(REFERENCE_DIR, name * ".txt")
    output = render_string(el; kwargs...)

    if UPDATE_REFERENCES
        write(path, output)
        @test true
    else
        @test isfile(path)
        isfile(path) && @test output == read(path, String)
    end

    return nothing
end

"""
    context(; kwargs...) -> PT.RenderContext

Create a render context that does not depend on the environment. The keywords override the
defaults: 24 × 60 cells, no color, Unicode, not interactive.
"""
function context(;
    display_size = (24, 60), color = false, unicode = true, theme = PT.Theme(), kwargs...
)
    return PT.RenderContext(
        devnull; display_size, color, unicode, interactive = false, theme, kwargs...
    )
end

"""
    mutable struct ResizableIO <: IO

Stream that writes to `buffer` and reports the display size `size`, which can be changed
to simulate a terminal being resized.
"""
mutable struct ResizableIO <: IO
    buffer::IOBuffer
    size::Tuple{Int, Int}
end

Base.displaysize(io::ResizableIO) = io.size
Base.write(io::ResizableIO, x::UInt8) = write(io.buffer, x)
Base.unsafe_write(io::ResizableIO, p::Ptr{UInt8}, n::UInt) = unsafe_write(io.buffer, p, n)
Base.flush(::ResizableIO) = nothing

"""
    struct SampleFormat

Format type that the package does not know, used to test third-party formats in themes.
"""
struct SampleFormat
    value::Union{Nothing, Int}
end

SampleFormat(; value = nothing) = SampleFormat(value)

"""
    struct Temperature

Type with a conversion to an element, used to test the `element` hook.
"""
struct Temperature
    value::Float64
end

PT.element(t::Temperature) = PT.TextBlock("$(t.value) °C")

"""
    struct Stars <: PT.AbstractElement

Minimal third-party element that shows `content` stars. It implements only the content
area.
"""
struct Stars <: PT.AbstractElement
    content::Int
    layout::PT.Layout
    format::Nothing
    style::Nothing
end

Stars(n::Int; kwargs...) = Stars(n, PT.Layout(; kwargs...), nothing, nothing)

PT.measure_content(el::Stars, ::PT.RenderContext) = PT.Measurement(1, el.content)

function PT.render_content(el::Stars, ::PT.RenderContext, width::Int, ::Union{Nothing, Int})
    return PT.RenderedBlock(["★"^el.content])
end

"""
    struct Probe <: PT.AbstractElement

Element with one character that counts in `content` how many times it is rendered.
"""
struct Probe <: PT.AbstractElement
    content::Base.RefValue{Int}
    layout::PT.Layout
    format::Nothing
    style::Nothing
end

Probe(; kwargs...) = Probe(Ref(0), PT.Layout(; kwargs...), nothing, nothing)

PT.measure_content(::Probe, ::PT.RenderContext) = PT.Measurement(1, 1)

function PT.render_content(el::Probe, ::PT.RenderContext, ::Int, ::Union{Nothing, Int})
    el.content[] += 1
    return PT.RenderedBlock(["x"])
end

############################################################################################
#                                          Tests                                           #
############################################################################################

# The images of the mathematical expressions are kept in a directory of the tests instead
# of the scratch space of the package.
PT._MATH_CACHE_DIRECTORY[] = mktempdir()

# The tests never open panes in the multiplexer in which they may run, and the files of the
# panes are kept in a directory of the tests.
PT._PANE_BACKEND[]   = nothing
PT._PANE_DIRECTORY[] = mktempdir()

@testset "PrettyTerminals" verbose = true begin
    include("./types.jl")
    include("./text.jl")
    include("./solver.jl")
    include("./theme.jl")
    include("./context.jl")
    include("./api.jl")
    include("./elements.jl")
    include("./images.jl")
    include("./math.jl")
    include("./display.jl")
    include("./panes.jl")
    include("./invariants.jl")
    include("./pretty_terminal.jl")
    include("./live.jl")
    include("./progress.jl")
    include("./logging.jl")
end
