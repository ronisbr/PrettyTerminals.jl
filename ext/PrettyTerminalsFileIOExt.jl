module PrettyTerminalsFileIOExt

using ColorTypes
using FileIO
using PrettyTerminals

"""
    _decode(bytes::Vector{UInt8}) -> Union{Nothing, Matrix{UInt32}}

Decode the image file with the `bytes` to a matrix of pixels given as `0xTTRRGGBB`, where
`TT` is the transparency. Return `nothing` if the file is not an image with two
dimensions. The package that reads the format, such as **ImageIO.jl**, must be installed.
"""
function _decode(bytes::Vector{UInt8})
    image = FileIO.load(IOBuffer(bytes))

    image isa AbstractMatrix{<:Colorant} || return nothing

    # The conversion lives in the extension for **ColorTypes.jl**, which is loaded whenever
    # this one is.
    ext = Base.get_extension(PrettyTerminals, :PrettyTerminalsColorTypesExt)

    return ext._pixels(image)
end

function __init__()
    PrettyTerminals._IMAGE_DECODER[] = _decode
    return nothing
end

end # module PrettyTerminalsFileIOExt
