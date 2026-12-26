## Description #############################################################################
#
# Show the manual of PrettyTerminals.jl, which is the Markdown file `examples/manual.md`,
# with many options changed: headings, colors, code blocks, admonitions, lists, quotes,
# tables, and rules. See `examples/manual.jl` for the same document with the defaults.
#
# The colors are 24-bit and were chosen for a terminal with a dark background.
#
# Run it from the root of the repository with:
#
#     julia --project=. examples/manual_custom.jl
#
############################################################################################

using PrettyTerminals

import PrettyTables
import PrettyTerminals as PT
import StyledStrings: Face

manual = read(joinpath(@__DIR__, "manual.md"), String)

############################################################################################
#                                         Palette                                          #
############################################################################################

# A dark palette with neutral grays and a single accent, given as `0xRRGGBB`.
const INK     = 0x16161e
const TEXT    = 0xc0caf5
const BRIGHT  = 0xe6e9f5
const MUTED   = 0x565f89
const SURFACE = 0x1f2335
const RAISED  = 0x2a2f45
const ACCENT  = 0x7aa2f7
const SOFT    = 0x9ece6a

############################################################################################
#                                         Headings                                         #
############################################################################################

# The headings are bands that cross the document: the background of a heading covers its
# inner padding and its whole width. The title is a tall band in the accent, the sections
# are thin bands in a raised gray with a mark in the accent, and the subsections are plain
# text in the accent. Every band has a margin of one column to its right; hence, it ends
# one column before the edge of the document.
title = PT.HeadingStyle(;
    text       = Face(; foreground = INK, weight = :bold),
    background = Face(; background = ACCENT),
)

section = PT.HeadingStyle(;
    text       = Face(; foreground = BRIGHT, weight = :bold),
    bar        = Face(; foreground = ACCENT),
    background = Face(; background = RAISED),
)

subsection = PT.HeadingStyle(; text = Face(; foreground = ACCENT, weight = :bold))

headings = (
    (;
        underline     = :none,
        width         = PT.Fill(),
        margin        = (; right = 1),
        inner_padding = (; top = 1, bottom = 1, left = 3),
        style         = title,
    ),
    (;
        bar           = "▌",
        underline     = :none,
        width         = PT.Fill(),
        margin        = (; right = 1),
        inner_padding = (; right = 2),
        style         = section,
    ),
    (; style = subsection),
)

############################################################################################
#                                          Blocks                                          #
############################################################################################

# Each kind of block takes the keywords of its standalone element.

# Code blocks are bands with a background a little lighter than the terminal, instead of
# panels with a border. Their lines are numbered in a muted color, and the language is
# hidden. The face of the band also sets the color of the code that has no highlighting.
line_number = PT.CodeStyle(; line_number = Face(; foreground = MUTED))
band        = PT.PanelStyle(; background = Face(; foreground = TEXT, background = SURFACE))

code = (; line_numbers = true, style = line_number)

code_panel = (;
    border        = :none,
    width         = PT.Fill(),
    margin        = (; right = 1),
    inner_padding = (; top = 1, bottom = 1, left = 2, right = 2),
    style         = band,
)

# Admonitions take the whole width, with a thin muted border and a title in the accent.
callout = PT.PanelStyle(;
    border = Face(; foreground = MUTED), title = Face(; foreground = ACCENT, weight = :bold)
)

admonition = (; width = PT.Fill(), inner_padding = (; left = 2, right = 2), style = callout)

# Lists have a small marker in the accent.
marker = PT.ListStyle(; marker = Face(; foreground = ACCENT))

bullet_list   = (; marker = "•", style = marker)
numbered_list = (; style = marker)

# Tables have no vertical lines and no outer border: only a muted line under the labels,
# which are in the accent. Their format and style are those of PrettyTables.jl.
table_format = PrettyTables.TextTableFormat(;
    horizontal_line_at_beginning = false,
    horizontal_line_after_data_rows = false,
    vertical_line_at_beginning = false,
    vertical_lines_at_data_columns = :none,
    vertical_line_after_data_columns = false,
)

table_style = PrettyTables.TextTableStyle(;
    first_line_column_label = Face(; foreground = ACCENT, weight = :bold),
    table_border            = Face(; foreground = MUTED),
)

table = (; format = table_format, style = table_style)

# Rules are muted.
rule = (; style = PT.RuleStyle(; line = Face(; foreground = RAISED)))

############################################################################################
#                                     Format and Style                                     #
############################################################################################

format = PT.MarkdownTextFormat(;
    headings,
    quote_bar     = "▎",
    code_language = :none,
    code,
    code_panel,
    admonition,
    bullet_list,
    numbered_list,
    rule,
    table,
)

# Inline text: strong text is bright, emphasis is soft green, and inline code is the
# accent over the same background as the code blocks.
style = PT.MarkdownTextStyle(;
    bold       = Face(; foreground = BRIGHT, weight = :bold),
    italic     = Face(; foreground = SOFT, slant = :italic),
    code       = Face(; foreground = ACCENT, background = SURFACE),
    link       = Face(; foreground = ACCENT, underline = true),
    quote_bar  = Face(; foreground = ACCENT),
    quote_text = Face(; foreground = MUTED, slant = :italic),
)

############################################################################################
#                                          Output                                          #
############################################################################################

# The document has a fixed width and no frame; hence, the bands of the headings and of the
# code blocks give its structure.
pretty_terminal(
    PT.MarkdownText(manual; format, style, width = PT.Fixed(92), margin = (; left = 2))
)
