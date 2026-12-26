## Description #############################################################################
#
# Compact `show` methods of the configuration types: sizes, insets, layouts, formats, and
# styles.
#
############################################################################################

Base.show(io::IO, size::Fixed) = print(io, "Fixed(", size.value, ")")
Base.show(io::IO, ::Fit) = print(io, "Fit()")
Base.show(io::IO, size::Fill) = print(io, "Fill(", size.weight, ")")

function Base.show(io::IO, size::Fraction)
    print(io, "Fraction(", numerator(size.value), "//", denominator(size.value), ")")
    return nothing
end

function Base.show(io::IO, insets::Insets)
    _show_fields(io, insets, Insets())
    return nothing
end

function Base.show(io::IO, layout::Layout)
    _show_fields(io, layout, _DEFAULT_LAYOUT)
    return nothing
end

function Base.show(io::IO, m::Measurement)
    print(io, "Measurement(", m.minimum, ", ", m.maximum, ")")
    return nothing
end

function Base.show(io::IO, block::RenderedBlock)
    print(io, "RenderedBlock(", block.width, " × ", length(block.lines), ")")
    return nothing
end

function Base.show(io::IO, ctx::RenderContext)
    print(
        io,
        "RenderContext(",
        ctx.display_size,
        ", color = :",
        ctx.color,
        ", unicode = ",
        ctx.unicode,
        ", interactive = ",
        ctx.interactive,
        ")",
    )

    return nothing
end

# Every format and style type shows only the fields that are set.
for T in (
    :BadgeFormat,
    :BadgeStyle,
    :BarFormat,
    :BarStyle,
    :CodeFormat,
    :CodeStyle,
    :GaugeFormat,
    :GaugeStyle,
    :HStackFormat,
    :HStackStyle,
    :KeyValueFormat,
    :KeyValueStyle,
    :ListFormat,
    :ListStyle,
    :LogFormat,
    :LogStyle,
    :MarkdownTextFormat,
    :MarkdownTextStyle,
    :PanelFormat,
    :PanelStyle,
    :ProgressFormat,
    :ProgressStyle,
    :RuleFormat,
    :RuleStyle,
    :SparklineFormat,
    :SparklineStyle,
    :TextBlockStyle,
    :TreeFormat,
    :TreeStyle,
    :VStackFormat,
    :VStackStyle,
)
    @eval function Base.show(io::IO, obj::$T)
        _show_fields(io, obj, nothing)
        return nothing
    end
end

############################################################################################
#                                    Private Functions                                     #
############################################################################################

# Layout with every field at its default.
const _DEFAULT_LAYOUT = Layout()

"""
    _show_fields(io::IO, obj, reference) -> Nothing

Print `obj` to `io` as a call to its keyword constructor with only the fields that differ
from those of `reference`, an object of the same type. If `reference` is `nothing`, the
fields that are not `nothing` are printed.
"""
function _show_fields(io::IO, @nospecialize(obj), @nospecialize(reference))
    T = typeof(obj)
    print(io, nameof(T), "(")
    first_field = true

    for name in fieldnames(T)
        value = getfield(obj, name)

        if isnothing(reference)
            isnothing(value) && continue
        else
            value == getfield(reference, name) && continue
        end

        print(io, first_field ? "; " : ", ", name, " = ")
        show(io, value)
        first_field = false
    end

    print(io, ")")

    return nothing
end
