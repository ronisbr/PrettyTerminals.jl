module PrettyTerminals

using Base64
using Dates
using JuliaSyntaxHighlighting
using Logging
using StyledStrings

using PrecompileTools
using PrettyTables

import Markdown
import REPL
import Scratch
import SHA

import StyledStrings: Face
import StyledStrings: AnnotatedString
import StyledStrings: annotations
import StyledStrings: annotatedstring

############################################################################################
#                                         Includes                                         #
############################################################################################

include("./text/ansi.jl")
include("./text/latex.jl")
include("./text/styled.jl")
include("./text/text.jl")

include("./types.jl")
include("./theme.jl")
include("./context.jl")
include("./render.jl")

include("./layout/blocks.jl")
include("./layout/solver.jl")

include("./presets/borders.jl")

# The shared code must be loaded before the elements that use it in their presets.
include("./elements/common.jl")
include("./elements/stack_common.jl")

include("./elements/badge.jl")
include("./elements/bar.jl")
include("./elements/code.jl")
include("./elements/gauge.jl")
include("./elements/grid.jl")
include("./elements/heading.jl")
include("./elements/hstack.jl")
include("./elements/image.jl")
include("./elements/key_value.jl")
include("./elements/list.jl")
include("./elements/markdown_text.jl")
include("./elements/math.jl")
include("./elements/panel.jl")
include("./elements/rule.jl")
include("./elements/spacer.jl")
include("./elements/sparkline.jl")
include("./elements/table.jl")
include("./elements/text_block.jl")
include("./elements/tree.jl")
include("./elements/vstack.jl")

include("./live/live_region.jl")
include("./live/progress.jl")

include("./logging/log_record.jl")
include("./logging/log_view.jl")
include("./logging/pretty_logger.jl")

include("./presets/themes.jl")

include("./pretty_terminal.jl")
include("./pane.jl")
include("./display.jl")
include("./show.jl")

include("./precompile.jl")

function __init__()
    # Make sure that the cursor is shown again if Julia exits during a live session.
    atexit(_live__restore_all)
    return nothing
end

end # module PrettyTerminals
