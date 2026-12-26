## Description #############################################################################
#
# Deterministic, single-pass distribution of a length among items with typed sizes.
#
############################################################################################

"""
    _solve_sizes(sizes::Vector{AbstractSize}, measurements::Vector{Measurement}, total::Int) -> Vector{Int}

Distribute the length `total` among items. Item `i` has the size `sizes[i]` and can occupy
between `measurements[i].minimum` and `measurements[i].maximum` cells. Gaps must already be
discounted from `total`.

The result is deterministic. If even the minimum lengths do not fit, the sum of the
returned lengths exceeds `total` and the caller must apply its overflow rule.

# Extended help

The algorithm is:

1. `Fixed` items get their measured length; `Fraction(r)` items get `floor(r * total)`,
   not below their minimum.
2. `Fit` items provisionally get their maximum.
3. If space is left, it is split among the `Fill` items by weight, using largest-remainder
   rounding from left to right.
4. If space is missing, `Fill` items get their minimum and `Fit` items shrink from maximum
   toward minimum in proportion to `maximum - minimum`.
"""
function _solve_sizes(
    sizes::Vector{AbstractSize}, measurements::Vector{Measurement}, total::Int
)
    n      = length(sizes)
    total  = max(total, 0)
    result = zeros(Int, n)
    fills  = findall(s -> s isa Fill, sizes)

    # Assign the lengths that do not depend on the leftover space. The `Fill` items are
    # left with nothing for now.
    for i in 1:n
        s = sizes[i]
        m = measurements[i]

        if s isa Fixed
            result[i] = m.maximum
        elseif s isa Fraction
            result[i] = max(floor(Int, s.value * total), m.minimum)
        elseif s isa Fit
            result[i] = m.maximum
        end
    end

    remainder    = total - sum(result)
    fill_minimum = sum(i -> measurements[i].minimum, fills; init = 0)

    if remainder >= fill_minimum
        # Split the leftover space among the `Fill` items by weight.
        weights = Int[sizes[i].weight for i in fills]
        shares  = _split_by_weight(remainder, weights)

        for (k, i) in enumerate(fills)
            result[i] = shares[k]
        end
    else
        # The `Fill` items fall to their minimum and the `Fit` items shrink in proportion
        # to how much each one can shrink.
        for i in fills
            result[i] = measurements[i].minimum
        end

        fits = findall(s -> s isa Fit, sizes)
        slack = Int[measurements[i].maximum - measurements[i].minimum for i in fits]
        avail = sum(slack; init = 0)
        missing_space = fill_minimum - remainder

        if avail > 0
            cuts = _split_by_weight(min(missing_space, avail), slack)

            for (k, i) in enumerate(fits)
                result[i] -= cuts[k]
            end
        end
    end

    return result
end

"""
    _split_by_weight(amount::Int, weights::Vector{Int}) -> Vector{Int}

Split the non-negative `amount` into integer parts proportional to `weights`. The parts
always sum to `amount`; the units lost by rounding down are given to the largest
remainders, from left to right in case of ties.
"""
function _split_by_weight(amount::Int, weights::Vector{Int})
    total = sum(weights; init = 0)
    parts = zeros(Int, length(weights))
    total <= 0 && return parts

    remainders = zeros(Int, length(weights))

    for i in eachindex(weights)
        parts[i], remainders[i] = divrem(amount * weights[i], total)
    end

    # Hand out the missing units to the largest remainders. The sort is stable; hence, ties
    # are resolved from left to right.
    missing_units = amount - sum(parts)
    order = sortperm(remainders; rev = true, alg = MergeSort)

    for k in 1:missing_units
        parts[order[k]] += 1
    end

    return parts
end
