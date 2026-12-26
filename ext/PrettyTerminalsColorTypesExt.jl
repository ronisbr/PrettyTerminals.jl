module PrettyTerminalsColorTypesExt

using ColorTypes
using PrettyTerminals

import PrettyTerminals: Image

"""
    Image(pixels::AbstractMatrix{<:Colorant}; kwargs...) -> Image

Create an image from a matrix of colors, in which the first row is the top of the image.
Transparency is kept. The keywords are those of the other constructors of
[`Image`](@ref).
"""
function Image(pixels::AbstractMatrix{<:Colorant}; kwargs...)
    return PrettyTerminals._image__from_pixels(_pixels(pixels); kwargs...)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _pixels(colors::AbstractMatrix{<:Colorant}) -> Matrix{UInt32}

Convert the matrix of `colors` to pixels given as `0xTTRRGGBB`, where `TT` is the
transparency: 0 for an opaque pixel and 255 for an invisible one.
"""
function _pixels(colors::AbstractMatrix{<:Colorant})
    pixels = Matrix{UInt32}(undef, size(colors))

    for (k, color) in zip(eachindex(pixels), colors)
        c = convert(RGBA{Float64}, color)

        pixels[k] =
            UInt32(255 - _byte(alpha(c))) << 24 | UInt32(_byte(red(c))) << 16 |
            UInt32(_byte(green(c))) << 8 | UInt32(_byte(blue(c)))
    end

    return pixels
end

"""
    _byte(value::Real) -> Int

Convert the color component `value`, in the interval [0, 1], to an integer in the interval
[0, 255].
"""
_byte(value::Real) = round(Int, 255 * clamp(value, 0, 1))

end # module PrettyTerminalsColorTypesExt
