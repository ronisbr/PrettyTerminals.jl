## Description #############################################################################
#
# Code shared by the element constructors: conversion of content to elements, lowering of
# flat keywords to the canonical objects, and the compact `show`.
#
############################################################################################

public element

"""
    element(x) -> AbstractElement

Convert `x` to an element. Elements are returned unchanged and strings become a
[`TextBlock`](@ref). This function is called on everything passed as content to an element
or to [`pretty_terminal`](@ref), and fails for types without a conversion.

# Implementation

A type can make itself usable as content by adding a method that returns an element:

```julia
PrettyTerminals.element(x::MyType) = PrettyTerminals.TextBlock(describe(x))
```

# Extended help

## Throws

- `ArgumentError`: If there is no conversion for the type of `x`.
"""
element(el::AbstractElement) = el
element(str::AbstractString) = TextBlock(str)

function element(@nospecialize(x))
    return throw(
        ArgumentError(
            "An object of type `$(typeof(x))` cannot be used as content. Pass a string " *
            "or an element, or add a method to `PrettyTerminals.element` for this type.",
        ),
    )
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

# Layout of the elements that do not set any field of it.
const _DEFAULT_LAYOUT = Layout()

"""
    _lower_options(::Type{F}, layout, format, kwargs) where {F} -> Layout, Union{Nothing, F}

Build the canonical layout and format objects of an element from the arguments of its
constructor. `layout` and `format` are the canonical objects or `nothing`; `kwargs` are
the flat keywords, each of which must be a field of `Layout` or of the format type `F`. Use
`F = Nothing` for elements without a format.

# Extended help

## Throws

- `ArgumentError`: If a keyword is unknown, or if a canonical object is given together
    with flat keywords for the same part.
"""
Base.@nospecializeinfer function _lower_options(
    ::Type{F},
    @nospecialize(layout),
    @nospecialize(format),
    @nospecialize(kwargs::Base.Pairs),
) where {F}
    # NOTE: The type of `kwargs` contains the names and the types of the keywords. This
    # function is compiled once for each format instead of once for each combination of
    # keywords; hence, it must only read them in ways that do not depend on that type.
    keywords = values(kwargs)
    names    = Symbol[fieldname(typeof(keywords), i) for i in 1:nfields(keywords)]

    for k in names
        (hasfield(Layout, k) || hasfield(F, k)) && continue

        fields = (fieldnames(Layout)..., fieldnames(F)...)
        throw(
            ArgumentError(
                "Unknown keyword `$k`. The valid layout and format keywords are: " *
                "$(join(("`$f`" for f in fields), ", ")).",
            ),
        )
    end

    lowered_layout = _lower_part(
        _DEFAULT_LAYOUT, layout, names, keywords, "layout", "`Layout`"
    )
    F === Nothing && return lowered_layout, nothing

    return lowered_layout, _lower_part(F(), format, names, keywords, "format", "format")
end

"""
    _lower_part(
        default::T,
        object,
        names::Vector{Symbol},
        keywords::NamedTuple,
        name::String,
        label::String,
    ) where {T} -> T

Return the canonical `object` of type `T` or, if it is `nothing`, the object `default` with
the fields given in `keywords`. The `names` of the keywords can include fields of the other
part, which are ignored. Giving both is an error, which calls the keyword of the object
`name` and the object itself `label`.
"""
Base.@nospecializeinfer function _lower_part(
    default::T,
    @nospecialize(object),
    names::Vector{Symbol},
    @nospecialize(keywords::NamedTuple),
    name::String,
    label::String,
) where {T}
    if !any(k -> hasfield(T, k), names)
        return isnothing(object) ? default : object::T
    end

    if !isnothing(object)
        given = join(("`$k`" for k in names if hasfield(T, k)), ", ")
        throw(
            ArgumentError(
                "The keyword `$name` cannot be combined with flat $name keywords " *
                "($given). Set these fields in the $label object instead.",
            ),
        )
    end

    fields = Any[getfield(default, i) for i in 1:fieldcount(T)]

    for (i, k) in enumerate(names)
        hasfield(T, k) && (fields[Base.fieldindex(T, k)] = getfield(keywords, i))
    end

    # The positional constructor is compiled only once, unlike the keyword constructor,
    # which is compiled for each combination of keywords.
    return T(fields...)::T
end

"""
    _pairs(data::Union{AbstractVector, Tuple, NamedTuple, AbstractDict}) -> Vector{Pair{Any, Any}}

Return the keys and the values of `data`: the fields of a named tuple, the entries of a
dictionary, or the pairs of a collection.
"""
Base.@nospecializeinfer function _pairs(
    @nospecialize(data::Union{AbstractVector, Tuple, NamedTuple, AbstractDict})
)
    # NOTE: The type of a pair contains the types of its key and value; hence, the fields
    # are read directly, which needs no compilation for each type of data.
    pairs = Pair{Any, Any}[]

    if data isa NamedTuple
        for i in 1:nfields(data)
            push!(pairs, Pair{Any, Any}(fieldname(typeof(data), i), getfield(data, i)))
        end

        return pairs
    end

    for item in data
        if item isa Pair
            push!(pairs, Pair{Any, Any}(getfield(item, 1), getfield(item, 2)))
        else
            k, v = item
            push!(pairs, Pair{Any, Any}(k, v))
        end
    end

    return pairs
end

"""
    _label(x) -> StyledLine

Return the first line of the text that represents the key `x`.
"""
function _label(@nospecialize(x))
    return first(_split_lines(x isa AbstractString ? _styled(x) : _styled(string(x))))
end

"""
    _elements(items::Tuple) -> Vector{AbstractElement}

Convert each one of the `items` with [`element`](@ref).
"""
Base.@nospecializeinfer function _elements(@nospecialize(items::Tuple))
    content = AbstractElement[]

    for i in 1:nfields(items)
        push!(content, element(getfield(items, i)))
    end

    return content
end

"""
    _show_compact_content(io::IO, content) -> Nothing

Print to `io` a one-line summary of the `content` of an element.
"""
_show_compact_content(io::IO, ::Nothing) = nothing
_show_compact_content(io::IO, el::AbstractElement) = show(io, el)

function _show_compact_content(io::IO, str::AbstractString)
    # Only the beginning of the first line is shown.
    plain = _plain(str)
    line  = String(first(split(plain, '\n')))
    short = _crop(_styled(line), 31).string
    show(io, short == plain ? short : short * "…")
    return nothing
end

function _show_compact_content(io::IO, children::Union{AbstractArray, Tuple})
    n = length(children)
    print(io, n, n == 1 ? " item" : " items")
    return nothing
end

_show_compact_content(io::IO, @nospecialize(x)) = print(io, summary(x))

# Method of `element` that rejects types without a conversion.
const _ELEMENT_FALLBACK = which(element, Tuple{Any})

"""
    _value_element(value) -> AbstractElement

Convert `value` to an element for display as a datum. Values with an [`element`](@ref)
conversion use it; any other value becomes text with its compact representation.
"""
function _value_element(@nospecialize(value))
    value isa AbstractElement && return value
    which(element, Tuple{typeof(value)}) === _ELEMENT_FALLBACK || return element(value)
    return TextBlock(sprint(print, value; context = :compact => true))
end

"""
    _measure_widest(elements::Vector{AbstractElement}, ctx::RenderContext, extra::Int = 0) -> Measurement

Return the measurement of a column with the `elements`, which is as wide as the widest one
plus `extra` cells.
"""
function _measure_widest(
    elements::Vector{AbstractElement}, ctx::RenderContext, extra::Int = 0
)
    lo = 0
    hi = 0

    for el in elements
        m  = measure(el, ctx)
        lo = max(lo, m.minimum)
        hi = max(hi, m.maximum)
    end

    return Measurement(lo + extra, hi + extra)
end

"""
    _break_line(line::StyledLine, width::Int, overflow::Symbol, ctx::RenderContext) -> Vector{StyledLine}

Break the `line` into lines with at most `width` cells, as set by `overflow`: `:wrap` keeps
all the text, `:ellipsis` keeps the first line and marks the continuation, and `:crop` only
keeps the first line.
"""
function _break_line(line::StyledLine, width::Int, overflow::Symbol, ctx::RenderContext)
    overflow === :wrap && return _wrap(line, width)
    mark = overflow === :ellipsis ? _ellipsis(ctx) : ""
    return StyledLine[_crop(line, width; mark)]
end
