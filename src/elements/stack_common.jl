## Description #############################################################################
#
# Code shared by the horizontal and vertical stacks.
#
############################################################################################

# Valid divider shapes of the containers.
const _DIVIDER_SHAPES = (:none, _LINE_SHAPES...)

"""
    _stack__separator_size(gap::Int, divider::Symbol) -> Int

Return the number of cells between two children of a stack with the given `gap` and
`divider` shape. A divider needs at least one cell.
"""
_stack__separator_size(gap::Int, divider::Symbol) = divider === :none ? gap : max(gap, 1)
