## Description #############################################################################
#
# Conversion of text decorated with ANSI escape sequences to annotated strings. It is used
# to bring the output of other packages into the pipeline, where text must be free of
# escape sequences so that widths can be computed.
#
############################################################################################

# Names of the basic ANSI colors, in the order of their codes: first the eight normal ones and
# then the eight bright ones.
const _ANSI_COLORS = (
    :black,
    :red,
    :green,
    :yellow,
    :blue,
    :magenta,
    :cyan,
    :white,
    :bright_black,
    :bright_red,
    :bright_green,
    :bright_yellow,
    :bright_blue,
    :bright_magenta,
    :bright_cyan,
    :bright_white,
)

# Attribute of a face that is changed by each code of the select graphic rendition sequences,
# with its value, which is `nothing` if the code removes the attribute.
const _ANSI_ATTRIBUTES = Dict{Int, Tuple{Symbol, Any}}(
    1 => (:weight, :bold),
    2 => (:weight, :light),
    3 => (:slant, :italic),
    4 => (:underline, true),
    7 => (:inverse, true),
    9 => (:strikethrough, true),
    22 => (:weight, nothing),
    23 => (:slant, nothing),
    24 => (:underline, nothing),
    27 => (:inverse, nothing),
    29 => (:strikethrough, nothing),
    39 => (:foreground, nothing),
    49 => (:background, nothing),
    ((29 + k) => (:foreground, _ANSI_COLORS[k]) for k in 1:8)...,
    ((39 + k) => (:background, _ANSI_COLORS[k]) for k in 1:8)...,
    ((81 + k) => (:foreground, _ANSI_COLORS[k]) for k in 9:16)...,
    ((91 + k) => (:background, _ANSI_COLORS[k]) for k in 9:16)...,
)

"""
    _ansi_to_styled(str::AbstractString) -> StyledLine

Convert `str`, which may contain ANSI escape sequences, to a styled line. The select
graphic rendition sequences (colors and text attributes) become face annotations; every
other escape sequence is removed.
"""
function _ansi_to_styled(str::AbstractString)
    '\e' in str || return _styled(str)

    parts = Any[]
    state = Dict{Symbol, Any}()
    buf   = IOBuffer()
    i     = firstindex(str)
    n     = lastindex(str)

    while i <= n
        c = str[i]

        if c != '\e'
            print(buf, c)
            i = nextind(str, i)
            continue
        end

        # Close the current run of text before the state changes.
        _ansi__flush!(parts, buf, state)

        j = nextind(str, i)

        if j > n || str[j] != '['
            # Not a control sequence introducer; drop the escape character only.
            i = j
            continue
        end

        # Read the parameters up to the final byte of the sequence.
        k = nextind(str, j)

        while k <= n && !('@' <= str[k] <= '~')
            k = nextind(str, k)
        end

        k > n && break
        str[k] == 'm' &&
            _ansi__apply_sgr!(state, SubString(str, nextind(str, j), prevind(str, k)))
        i = nextind(str, k)
    end

    _ansi__flush!(parts, buf, state)

    return _concat_all(parts)
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _ansi__flush!(parts::Vector{Any}, buf::IOBuffer, state::Dict{Symbol, Any}) -> Nothing

Move the text accumulated in `buf` to `parts`, annotated with the face described by the
attributes in `state`.
"""
function _ansi__flush!(parts::Vector{Any}, buf::IOBuffer, state::Dict{Symbol, Any})
    text = String(take!(buf))
    isempty(text) && return nothing
    push!(parts, isempty(state) ? text : _apply_face(text, _face(; state...)))
    return nothing
end

"""
    _ansi__apply_sgr!(state::Dict{Symbol, Any}, parameters::AbstractString) -> Nothing

Update the face attributes in `state` with the select graphic rendition `parameters`,
which are the numbers between `ESC [` and `m`.
"""
function _ansi__apply_sgr!(state::Dict{Symbol, Any}, parameters::AbstractString)
    codes = Int[something(tryparse(Int, p), 0) for p in split(parameters, ';')]
    i = 1

    while i <= length(codes)
        code = codes[i]

        if code == 0
            empty!(state)
        elseif haskey(_ANSI_ATTRIBUTES, code)
            key, value = _ANSI_ATTRIBUTES[code]
            isnothing(value) ? delete!(state, key) : (state[key] = value)
        elseif code == 38 || code == 48
            # Extended colors: `5;n` selects from the 256-color palette and `2;r;g;b` is a
            # 24-bit color.
            key  = code == 38 ? :foreground : :background
            mode = get(codes, i + 1, 0)

            if mode == 5
                state[key] = _ansi__palette_color(get(codes, i + 2, 0))
                i += 2
            elseif mode == 2
                rgb = (get(codes, i + 2, 0), get(codes, i + 3, 0), get(codes, i + 4, 0))
                state[key] = StyledStrings.SimpleColor(clamp.(rgb, 0, 255)...)
                i += 4
            end
        end

        i += 1
    end

    return nothing
end

"""
    _ansi__palette_color(index::Int) -> Union{Symbol, StyledStrings.SimpleColor}

Return the color at `index` in the 256-color palette: a named color for the first 16
entries and an RGB color for the color cube and the gray ramp.
"""
function _ansi__palette_color(index::Int)
    index = clamp(index, 0, 255)
    index < 16 && return _ANSI_COLORS[index + 1]

    if index < 232
        # Entry of the 6 × 6 × 6 color cube.
        levels  = (0, 95, 135, 175, 215, 255)
        r, rest = divrem(index - 16, 36)
        g, b    = divrem(rest, 6)
        return StyledStrings.SimpleColor(levels[r + 1], levels[g + 1], levels[b + 1])
    end

    gray = 8 + 10 * (index - 232)

    return StyledStrings.SimpleColor(gray, gray, gray)
end
