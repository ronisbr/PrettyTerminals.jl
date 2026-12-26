## Description #############################################################################
#
# Themes: default formats and styles of the elements, and their resolution.
#
############################################################################################

public Theme,
    with_theme,
    set_default_theme!,
    default_theme,
    default_element_theme,
    ascii_element_theme

"""
    struct Theme

Bundle of default `*Format` and `*Style` objects. A theme covers shapes and faces only;
layout defaults belong to each element.

    Theme(; kwargs...) -> Theme

Create a theme from format and style objects, each passed by a keyword that is the
snake-case name of its type, e.g. `panel_format` for a `PanelFormat` and `hstack_style`
for an `HStackStyle`. Types defined by other packages follow the same rule, without any
registration.

Fields left as `nothing` in an object are not set by the theme and fall through to the
next level. The resolution order, field by field, is: value on the element, theme in
effect ([`with_theme`](@ref) or the `theme` keyword of [`pretty_terminal`](@ref)), global
default theme ([`set_default_theme!`](@ref)), and package default
([`default_element_theme`](@ref)).

# Extended help

## Throws

- `ArgumentError`: If a keyword does not match the type of its value.

## Examples

```julia
theme = Theme(;
    panel_format = PanelFormat(; border = :double),
    panel_style  = PanelStyle(; border = Face(; foreground = :magenta)),
)

with_theme(theme) do
    pretty_terminal(Panel("Hello"))
end
```
"""
struct Theme
    # == Private Fields ====================================================================

    _entries::Dict{DataType, Any}

    # == Constructors ======================================================================

    function Theme(; kwargs...)
        entries = Dict{DataType, Any}()

        for (k, v) in kwargs
            key = _theme__key(typeof(v))

            k === key || throw(
                ArgumentError(
                    "The keyword `$k` does not match its value of type `$(typeof(v))`, " *
                    "which must be passed as `$key`.",
                ),
            )

            entries[typeof(v)] = v
        end

        return new(entries)
    end
end

"""
    Theme(base::Theme; kwargs...) -> Theme

Create a theme from the theme `base`, in which the format and style objects passed by
keyword replace the fields that they set and keep the others. Fields that are named
tuples, such as the options of the blocks in a [`MarkdownTextFormat`](@ref), are merged
keyword by keyword.

# Extended help

## Examples

```julia
format = MarkdownTextFormat(; code = (; line_numbers = true))
theme  = Theme(theme__nano(); markdown_text_format = format)
```
"""
function Theme(base::Theme; kwargs...)
    theme = Theme(; kwargs...)

    for (T, entry) in base._entries
        mine = get(theme._entries, T, nothing)

        theme._entries[T] = mine isa T ? _theme__merge(mine, entry) : entry
    end

    return theme
end

function Base.show(io::IO, theme::Theme)
    names = sort!([string(_theme__key(T)) for T in keys(theme._entries)])
    print(io, "Theme(", join(names, ", "), ")")
    return nothing
end

"""
    default_element_theme(::Type{T}) -> T

Return the package default of the format or style type `T`. This is the last level of the
theme resolution.

# Implementation

Every `*Format` and `*Style` type must have a method that returns an object with all the
fields that the element needs set. The fallback calls `T()`, which leaves every field of a
keyword-defined structure as `nothing`.
"""
default_element_theme(::Type{T}) where {T} = T()

"""
    ascii_element_theme(::Type{T}) -> Union{Nothing, T}

Return the ASCII counterpart of the format type `T`, or `nothing` if the format has no
characters that need replacing. When the terminal does not support Unicode, the fields set
in this preset replace those of the resolved format.

# Implementation

A `*Format` type whose defaults use non-ASCII characters must have a method returning a
preset in which only the character-related fields are set.
"""
ascii_element_theme(::Type{T}) where {T} = nothing

"""
    with_theme(f::Function, theme::Theme) -> Any

Call `f()` with `theme` in effect for all the rendering done inside it, and return its
result. The scope is task-local, so it composes with `with_logger` and with other tasks.
"""
with_theme(f::Function, theme::Theme) = Base.ScopedValues.with(f, _SCOPED_THEME => theme)

"""
    set_default_theme!(theme::Theme) -> Nothing

Set the global default theme to `theme`. It is consulted after the theme in effect and
before the package defaults.
"""
function set_default_theme!(theme::Theme)
    _GLOBAL_THEME[] = theme
    return nothing
end

"""
    default_theme() -> Theme

Return the global default theme.
"""
default_theme() = _GLOBAL_THEME[]

############################################################################################
#                                    Private Functions                                     #
############################################################################################

# Theme set by `with_theme` for the current scope.
const _SCOPED_THEME = Base.ScopedValues.ScopedValue{Union{Nothing, Theme}}(nothing)

# Global default theme.
const _GLOBAL_THEME = Ref{Theme}(Theme())

"""
    _theme__key(T::DataType) -> Symbol

Return the snake-case name of the type `T`, e.g. `:panel_format` for `PanelFormat` and
`:hstack_format` for `HStackFormat`.
"""
function _theme__key(T::DataType)
    name = string(nameof(T))
    buf  = IOBuffer()
    prev = ' '

    for c in name
        isuppercase(c) && islowercase(prev) && print(buf, '_')
        print(buf, lowercase(c))
        prev = c
    end

    return Symbol(String(take!(buf)))
end

"""
    _theme__merge(a::T, b::T) where {T} -> T

Return a copy of `a` in which every field that is `nothing` takes the value from `b`.
Fields that are named tuples in both are merged keyword by keyword, with the keywords of `a`
having precedence.
"""
function _theme__merge(a::T, b::T) where {T}
    n = fieldcount(T)
    n == 0 && return a
    values = ntuple(i -> _theme__merge_value(getfield(a, i), getfield(b, i)), n)
    return T(values...)
end

"""
    _theme__merge_value(a, b) -> Any

Return the value of a field given the value `a` with precedence and the fallback `b`.
"""
_theme__merge_value(a, b) = something(a, Some(b))
_theme__merge_value(a::NamedTuple, b::NamedTuple) = merge(b, a)

# Tuples of named tuples are merged entry by entry; the entries that only one has are kept.
function _theme__merge_value(a::Tuple{Vararg{NamedTuple}}, b::Tuple{Vararg{NamedTuple}})
    return ntuple(max(length(a), length(b))) do i
        i > length(a) && return b[i]
        i > length(b) && return a[i]
        return merge(b[i], a[i])
    end
end

"""
    _theme__merge_ascii(preset::T, resolved::T) where {T} -> T

Return a copy of the format `resolved` in which every field set in the ASCII `preset`
takes the value from the preset. Fields whose resolved value is `:none` are kept, because
a shape that is not drawn needs no replacement.
"""
function _theme__merge_ascii(preset::T, resolved::T) where {T}
    values = ntuple(fieldcount(T)) do i
        p = getfield(preset, i)
        r = getfield(resolved, i)
        return (isnothing(p) || r === :none) ? r : p
    end

    return T(values...)
end

"""
    _theme__resolve(obj::T, theme::Theme, unicode::Bool) where {T} -> T

Fill the unset fields of the format or style `obj` from `theme`, the global default theme,
and the package default, in this order. If `unicode` is `false`, the ASCII preset of the
type is applied on top.
"""
function _theme__resolve(obj::T, theme::Theme, unicode::Bool) where {T}
    resolved = obj

    for level in (theme, _GLOBAL_THEME[])
        entry = get(level._entries, T, nothing)
        entry isa T && (resolved = _theme__merge(resolved, entry))
    end

    resolved = _theme__merge(resolved, default_element_theme(T)::T)

    if !unicode
        preset = ascii_element_theme(T)
        preset isa T && (resolved = _theme__merge_ascii(preset, resolved))
    end

    return resolved
end

_theme__resolve(::Nothing, ::Theme, ::Bool) = nothing
