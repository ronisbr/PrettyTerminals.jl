## Description #############################################################################
#
# Show the manual of PrettyTerminals.jl, which is the Markdown file `examples/manual.md`,
# with the default options. See `examples/manual_custom.jl` for the same document with
# many options changed.
#
# Run it from the root of the repository with:
#
#     julia --project=. examples/manual.jl
#
############################################################################################

using PrettyTerminals

import PrettyTerminals as PT

manual = read(joinpath(@__DIR__, "manual.md"), String)

# Nothing is configured: the document has the default look and the width of the terminal.
pretty_terminal(PT.MarkdownText(manual))
