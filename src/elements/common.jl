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

# Names of the layout fields, which are accepted as flat keywords by every element.
const _LAYOUT_FIELDS = fieldnames(Layout)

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
function _lower_options(::Type{F}, layout, format, kwargs) where {F}
    format_fields = F === Nothing ? () : fieldnames(F)
    layout_kwargs = Pair{Symbol, Any}[]
    format_kwargs = Pair{Symbol, Any}[]

    for (k, v) in kwargs
        if k in _LAYOUT_FIELDS
            push!(layout_kwargs, k => v)
        elseif k in format_fields
            push!(format_kwargs, k => v)
        else
            valid = join(("`$f`" for f in (_LAYOUT_FIELDS..., format_fields...)), ", ")
            throw(
                ArgumentError(
                    "Unknown keyword `$k`. The valid layout and format keywords are: " *
                    "$valid.",
                ),
            )
        end
    end

    if !isnothing(layout) && !isempty(layout_kwargs)
        given = join(("`$(first(p))`" for p in layout_kwargs), ", ")
        throw(
            ArgumentError(
                "The keyword `layout` cannot be combined with flat layout keywords " *
                "($given). Set these fields in the `Layout` object instead.",
            ),
        )
    end

    if !isnothing(format) && !isempty(format_kwargs)
        given = join(("`$(first(p))`" for p in format_kwargs), ", ")
        throw(
            ArgumentError(
                "The keyword `format` cannot be combined with flat format keywords " *
                "($given). Set these fields in the format object instead.",
            ),
        )
    end

    lowered_layout = isnothing(layout) ? Layout(; layout_kwargs...) : layout::Layout

    if F === Nothing
        isnothing(format) ||
            throw(ArgumentError("This element has no format; `format` must be `nothing`."))
        return lowered_layout, nothing
    end

    return lowered_layout, isnothing(format) ? F(; format_kwargs...) : format::F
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
