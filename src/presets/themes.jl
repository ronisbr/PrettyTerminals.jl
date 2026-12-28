## Description #############################################################################
#
# Built-in themes.
#
############################################################################################

public theme__default, theme__ascii, theme__nano, nano_variants

"""
    const theme__default

Theme that sets nothing, so every format and style falls through to the package defaults.
"""
const theme__default = Theme()

"""
    const theme__ascii

Theme in which every shape uses only ASCII characters, regardless of what the terminal
supports.
"""
const theme__ascii = Theme(;
    panel_format         = PanelFormat(; border = :ascii),
    rule_format          = RuleFormat(; line = :ascii),
    hstack_format        = HStackFormat(; divider = :ascii),
    vstack_format        = VStackFormat(; divider = :ascii),
    tree_format          = TreeFormat(; guides = :ascii),
    list_format          = ListFormat(; marker = "*"),
    badge_format         = badge_format__brackets,
    bar_format           = bar_format__ascii,
    gauge_format         = gauge_format__ascii,
    sparkline_format     = sparkline_format__ascii,
    markdown_text_format = markdown_text_format__ascii,
    progress_format      = progress_format__ascii,
    log_format           = log_format__ascii,
)

"""
    theme__nano(variant::Symbol = :default; kwargs...) -> Theme

Create the theme of the `variant` of the nano palettes, which styles every element with
the ten semantic colors of the palette: the foreground, the background, three levels of
recessive backgrounds (highlight, subtle, and very faded), and the faded, salient,
strong, popout, and critical colors. The variants are listed by [`nano_variants`](@ref).

In a [`MarkdownText`](@ref), the headings have the default bars in the salient color, the
code blocks are bands without a border, and the tables have only a line under their labels.
It is the theme of the documentation shown by [`display_docs!`](@ref).

!!! note

    The colors have 24 bits and assume that the background of the terminal is the one of
    the palette, or one close to it. The theme never paints that background.

# Keywords

- `mode::Symbol`: Palette of the variant: `:dark` or `:light`.
    (**Default**: `:dark`)

# Extended help

## Throws

- `ArgumentError`: If the `variant` or the `mode` does not exist.

## Examples

```julia
pretty_terminal(element; theme = theme__nano(:wood))
pretty_terminal(element; theme = theme__nano(:ocean; mode = :light))
```
"""
function theme__nano(variant::Symbol = :default; mode::Symbol = :dark)
    haskey(_NANO_PALETTES, variant) || throw(
        ArgumentError(
            "The nano variant `:$variant` does not exist. The variants are: " *
            join(("`:$name`" for name in nano_variants()), ", ") *
            ".",
        ),
    )

    _check_symbol(:mode, mode, _NANO_MODES)

    return _nano__theme(_NANO_PALETTES[variant][mode])
end

"""
    nano_variants() -> NTuple{N, Symbol}

Return the names of the variants of the nano palettes, which can be passed to
[`theme__nano`](@ref).
"""
nano_variants() = keys(_NANO_PALETTES)

############################################################################################
#                                    Private Functions                                     #
############################################################################################

"""
    _nano_palette(colors::Vararg{UInt32, 10}) -> NamedTuple

Return the palette with the ten semantic `colors` of a nano variant, given as `0xRRGGBB`
in this order: foreground, background, highlight, subtle, very faded, faded, salient,
strong, popout, and critical.
"""
function _nano_palette(colors::Vararg{UInt32, 10})
    return NamedTuple{_NANO_COLORS}(colors)
end

"""
    _nano__theme(p::NamedTuple) -> Theme

Return the theme that styles every element with the colors of the nano palette `p`.
"""
function _nano__theme(p::NamedTuple)
    # Recurring faces. The recessive parts, such as borders and guides, are faded; the
    # marks that guide the eye are salient; and the titles are strong.
    faded   = _face(; foreground = p.faded)
    salient = _face(; foreground = p.salient)
    strong  = _face(; foreground = p.strong, weight = :bold)
    track   = _face(; foreground = p.subtle)

    # == Markdown ==========================================================================

    # The headings have the bars of the defaults, which are salient. The title is also
    # salient, and the text of the other levels is strong.
    title   = HeadingStyle(; text = _face(; foreground = p.salient, weight = :bold))
    section = HeadingStyle(; text = strong, bar = salient)

    headings = ((; style = title), (; style = section), (; style = section))

    # The face of the band of the code also sets the color of the code that has no
    # highlighting.
    band = PanelStyle(;
        background = _face(; foreground = p.foreground, background = p.highlight)
    )

    code_panel = (;
        border        = :none,
        width         = Fill(),
        margin        = (; left = 1, right = 1),
        inner_padding = (; top = 1, bottom = 1, left = 2, right = 2),
        style         = band,
    )

    callout = PanelStyle(;
        border = faded, title = _face(; foreground = p.salient, weight = :bold)
    )

    admonition = (;
        width = Fill(), inner_padding = (; left = 2, right = 2), style = callout
    )

    text_table_format = TextTableFormat(;
        horizontal_line_at_beginning     = false,
        horizontal_line_after_data_rows  = false,
        vertical_line_at_beginning       = false,
        vertical_lines_at_data_columns   = :none,
        vertical_line_after_data_columns = false,
    )

    text_table_style = TextTableStyle(;
        first_line_column_label = _face(; foreground = p.salient, weight = :bold),
        table_border            = faded,
    )

    markdown_text_format = MarkdownTextFormat(;
        headings,
        quote_bar     = "▎",
        code_language = :none,
        code_panel,
        admonition,
        rule  = (; style = RuleStyle(; line = track)),
        table = (; format = text_table_format, style = text_table_style),
    )

    markdown_text_style = MarkdownTextStyle(;
        bold       = strong,
        italic     = _face(; slant = :italic),
        code       = _face(; foreground = p.popout, background = p.highlight),
        link       = _face(; foreground = p.salient, underline = true),
        quote_bar  = salient,
        quote_text = _face(; foreground = p.faded, slant = :italic),
    )

    # == Code ==============================================================================

    # The other faces of the syntax highlighting inherit from these ones.
    syntax = (;
        julia_keyword           = salient,
        julia_macro             = salient,
        julia_number            = salient,
        julia_bool              = salient,
        julia_symbol            = salient,
        julia_type              = _face(; foreground = p.strong),
        julia_funcall           = _face(; foreground = p.strong),
        julia_funcdef           = strong,
        julia_string            = _face(; foreground = p.popout),
        julia_regex             = _face(; foreground = p.popout),
        julia_cmd               = _face(; foreground = p.popout),
        julia_cmd_delim         = _face(; foreground = p.popout),
        julia_backslash_literal = _face(; foreground = p.popout, weight = :bold),
        julia_comment           = _face(; foreground = p.faded, slant = :italic),
        julia_error             = _face(; foreground = p.critical),
        repl_prompt_julia       = _face(; foreground = p.salient, weight = :bold),
        code                    = _face(; foreground = p.popout),
    )

    # == Other Elements ====================================================================

    table_style = TableStyle(;
        title = strong,
        subtitle = faded,
        first_line_column_label = _face(; foreground = p.salient, weight = :bold),
        column_label = faded,
        first_line_merged_column_label = _face(; foreground = p.salient, weight = :bold),
        merged_column_label = faded,
        row_number_label = faded,
        row_number = faded,
        stubhead_label = strong,
        row_label = strong,
        row_group_label = strong,
        summary_row_label = strong,
        footnote = faded,
        source_note = faded,
    )

    log_style = LogStyle(;
        debug  = _face(; foreground = p.faded, weight = :bold),
        info   = _face(; foreground = p.salient, weight = :bold),
        warn   = _face(; foreground = p.popout, weight = :bold),
        error  = _face(; foreground = p.critical, weight = :bold),
        time   = faded,
        key    = faded,
        guide  = faded,
        source = faded,
    )

    progress_style = ProgressStyle(;
        filled     = salient,
        track      = track,
        spinner    = salient,
        percentage = strong,
        time       = faded,
    )

    badge = _face(; foreground = p.background, background = p.salient, weight = :bold)

    caption = _face(; foreground = p.faded, slant = :italic)

    return Theme(;
        panel_style     = PanelStyle(; border = faded, title = strong, subtitle = faded),
        rule_style      = RuleStyle(; line = faded, title = strong),
        heading_style   = HeadingStyle(; text = strong, bar = salient, line = faded),
        hstack_style    = HStackStyle(; divider = faded),
        vstack_style    = VStackStyle(; divider = faded),
        tree_style      = TreeStyle(; guide = faded),
        list_style      = ListStyle(; marker = salient),
        key_value_style = KeyValueStyle(; key = strong, separator = faded),
        badge_style     = BadgeStyle(; badge),
        bar_style       = BarStyle(; bar = salient, value = faded),
        gauge_style     = GaugeStyle(; filled = salient, track),
        sparkline_style = SparklineStyle(; line = salient),
        code_style      = CodeStyle(; line_number = faded, syntax),
        image_style     = ImageStyle(; alt = faded, border = faded, caption),
        math_style      = MathStyle(; text = _face(; foreground = p.popout)),
        table_style,
        log_style,
        progress_style,
        markdown_text_format,
        markdown_text_style,
    )
end

############################################################################################
#                                      Nano Palettes                                       #
############################################################################################

# Names of the colors of a nano palette, in the order taken by `_nano_palette`.
const _NANO_COLORS = (
    :foreground,
    :background,
    :highlight,
    :subtle,
    :veryfaded,
    :faded,
    :salient,
    :strong,
    :popout,
    :critical,
)

# Modes of a nano variant.
const _NANO_MODES = (:dark, :light)

#! format: off

# Palettes of the variants of nano-theme.nvim, generated from its `palettes.json`.
const _NANO_PALETTES = (;
    amber = (;
        light = _nano_palette(
            0x2c1800, 0xfdf8e0, 0xf5ecbe, 0xe8dca0, 0xc8b870,
            0x806020, 0xa06010, 0x1a0c00, 0x1c4070, 0xb82000,
        ),
        dark  = _nano_palette(
            0xc89030, 0x0c0800, 0x1e1604, 0x302400, 0x3a2c00,
            0x786010, 0xf0c030, 0xffd060, 0xe06830, 0xff5030,
        ),
    ),
    blue = (;
        light = _nano_palette(
            0x243040, 0xf4f6fa, 0xe5eaf2, 0xdde4ee, 0xb0c0d4,
            0x5a7898, 0x1e6aa8, 0x101c2c, 0xa07000, 0xc02818,
        ),
        dark  = _nano_palette(
            0xc4ced8, 0x1e2430, 0x28303e, 0x333e50, 0x3c4e62,
            0x6a8aaa, 0x5aa0d0, 0xe8eef4, 0xe8a838, 0xf06040,
        ),
    ),
    default = (;
        light = _nano_palette(
            0x3a3d38, 0xfafaf7, 0xeeeee6, 0xe8e8e2, 0xc4c4bc,
            0x6e6c66, 0x6e4a85, 0x252520, 0xf09878, 0xe53500,
        ),
        dark  = _nano_palette(
            0xd4d0ca, 0x262624, 0x343432, 0x484846, 0x4e4e4c,
            0x969690, 0x7a9db8, 0xf0efeb, 0xd08770, 0xe8c46a,
        ),
    ),
    gilded = (;
        light = _nano_palette(
            0x1b1d22, 0xf6f3ec, 0xefe9dc, 0xe3dcc9, 0xcbc2ab,
            0x686c73, 0x996414, 0x0d1014, 0x387077, 0xb8331e,
        ),
        dark  = _nano_palette(
            0xd8d5cd, 0x0d1014, 0x181f29, 0x262e3a, 0x2e3744,
            0x828a96, 0xd8a24a, 0xe9e6df, 0x69a0a8, 0xff7058,
        ),
    ),
    gray = (;
        light = _nano_palette(
            0x1c1c1c, 0xf6f6f4, 0xe9e9e7, 0xe2e2e0, 0xc4c4c4,
            0x727272, 0x4a5060, 0x101010, 0x6a5a50, 0xcc2800,
        ),
        dark  = _nano_palette(
            0xc0c0c0, 0x1c1c1c, 0x262626, 0x303030, 0x383838,
            0x808080, 0x8a90a0, 0xececec, 0xb0a090, 0xf25050,
        ),
    ),
    green = (;
        light = _nano_palette(
            0x2a3c2a, 0xf6faf4, 0xe6efe3, 0xe0ebe0, 0xb8d0b8,
            0x5a7c5a, 0x3a7a48, 0x182818, 0x9a6020, 0xc03020,
        ),
        dark  = _nano_palette(
            0xc8d4c4, 0x222824, 0x2e3830, 0x3a4a3c, 0x4a5c46,
            0x7a9e7c, 0x6bae78, 0xeaf0e8, 0xc8a86a, 0xff6a50,
        ),
    ),
    ink = (;
        light = _nano_palette(
            0x1a1a18, 0xf8f8f4, 0xebebe6, 0xd0d0c8, 0xc0c0b8,
            0x6e6e6a, 0xa06020, 0x141414, 0x2e5e8a, 0xb82010,
        ),
        dark  = _nano_palette(
            0xc8c8c0, 0x0e0e10, 0x222224, 0x303032, 0x3c3c3e,
            0x707070, 0xd4924a, 0xf0f0ec, 0x78aacc, 0xff6648,
        ),
    ),
    jinx = (;
        light = _nano_palette(
            0x1f1a28, 0xfaf8f8, 0xf1eeed, 0xe6e1e0, 0xcbc4c3,
            0x6e687c, 0xa8228a, 0x0b54a8, 0x0e7488, 0xb82530,
        ),
        dark  = _nano_palette(
            0xc8c0dc, 0x0c0a1a, 0x1c1830, 0x2a2640, 0x2e2848,
            0x867ea8, 0xff1a8e, 0x1fb6ff, 0x2be0d8, 0xff5530,
        ),
    ),
    ocean = (;
        light = _nano_palette(
            0x22383b, 0xf3f8f7, 0xe7f0ee, 0xdce9e7, 0xb2cdcb,
            0x4a7376, 0x0f6e7c, 0x0e2124, 0xa05a28, 0xc0391e,
        ),
        dark  = _nano_palette(
            0xc3d7d5, 0x101e20, 0x1b2c2f, 0x27393d, 0x2f464a,
            0x729b9e, 0x55bec8, 0xe9f2f1, 0xdfa05f, 0xff6952,
        ),
    ),
    old_terminal = (;
        light = _nano_palette(
            0x0e400e, 0xd8eed8, 0xc8e4c8, 0xb4d4b4, 0x9ec49e,
            0x447244, 0x145214, 0x081808, 0x1a4a1a, 0xb02010,
        ),
        dark  = _nano_palette(
            0x80c080, 0x060e06, 0x0e200e, 0x122012, 0x183018,
            0x508050, 0x00aa00, 0x00ff00, 0x70c870, 0xff5040,
        ),
    ),
    orange = (;
        light = _nano_palette(
            0x3a2c18, 0xfaf6f0, 0xf2eae0, 0xe8dece, 0xcec0a8,
            0x8a7058, 0xa05c18, 0x1a1208, 0x2e6890, 0xc02800,
        ),
        dark  = _nano_palette(
            0xd4c8b0, 0x2c2016, 0x382a1c, 0x443420, 0x4e3c28,
            0x9a7c58, 0xd48a42, 0xf0eae0, 0x6a9ab8, 0xf25234,
        ),
    ),
    rose = (;
        light = _nano_palette(
            0x3b3134, 0xfbf7f6, 0xf3eceb, 0xebe1e0, 0xd5c6c6,
            0x75636a, 0xa63a62, 0x22191d, 0x2e7a70, 0xc42b3a,
        ),
        dark  = _nano_palette(
            0xd6cbd1, 0x201a1e, 0x2b242a, 0x392f37, 0x443841,
            0x9a8a92, 0xd98cac, 0xf0e7ec, 0x79bcaf, 0xf26d62,
        ),
    ),
    rougier = (;
        light = _nano_palette(
            0x37474f, 0xffffff, 0xfafafa, 0xeceff1, 0xcfd8dc,
            0x90a4ae, 0x673ab7, 0x263238, 0xffab91, 0xff6f00,
        ),
        dark  = _nano_palette(
            0xeceff4, 0x2e3440, 0x3b4252, 0x434c5e, 0x4c566a,
            0x677691, 0x81a1c1, 0xeceff4, 0xd08770, 0xebcb8b,
        ),
    ),
    violet = (;
        light = _nano_palette(
            0x352e42, 0xfaf8fc, 0xf1edf7, 0xe8e2f0, 0xcfc5dc,
            0x6f6382, 0x6d49a0, 0x1f1830, 0xa26320, 0xc22b36,
        ),
        dark  = _nano_palette(
            0xd3cce1, 0x1e1a28, 0x2a2438, 0x383048, 0x423a54,
            0x968cae, 0xab8de3, 0xefebf7, 0xd9a15c, 0xf26459,
        ),
    ),
    wood = (;
        light = _nano_palette(
            0x402f1c, 0xf6eee0, 0xefe4d2, 0xe6d8c2, 0xcdb893,
            0x806643, 0x9a5a24, 0x1f150a, 0x2e6a64, 0xb23a16,
        ),
        dark  = _nano_palette(
            0xdcc9ac, 0x241a12, 0x2f2318, 0x3a2c1e, 0x443422,
            0x9c7e58, 0xc89050, 0xefe4d2, 0xb5744a, 0xe0623a,
        ),
    ),
)

#! format: on
