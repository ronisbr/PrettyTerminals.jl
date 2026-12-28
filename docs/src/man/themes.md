# Themes

```@meta
CurrentModule = PrettyTerminals
```

```@setup themes
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

A [`Theme`](@ref) bundles default format and style objects. It covers shapes and faces
only; layout defaults belong to each element.

```@example themes
theme = PT.Theme(;
    panel_format = PT.PanelFormat(; border = :double, title_alignment = :c),
    panel_style  = PT.PanelStyle(; border = Face(; foreground = :magenta)),
    rule_format  = PT.RuleFormat(; line = :double),
)

el = PT.VStack(PT.Rule("Themed"), PT.Panel("Hello"; title = "Title"); width = PT.Fixed(30))

PT.with_theme(theme) do
    pretty_terminal(el)
end
```

The keyword of each object is the snake-case name of its type, for example `panel_format`
for a `PanelFormat`. Types defined by other packages follow the same rule, without any
registration.

## Resolution order

Formats and styles are resolved field by field, in this order:

1. The value set on the element.
2. The theme in effect: the `theme` keyword of [`pretty_terminal`](@ref), or the theme
   set by [`with_theme`](@ref).
3. The global default theme, set by [`set_default_theme!`](@ref).
4. The package default, returned by [`default_element_theme`](@ref).

A field that is `nothing` falls through to the next level. Hence, an element overrides only
what it sets:

```@example themes
PT.with_theme(theme) do
    pretty_terminal(PT.Panel("Hello"; title = "Title", border = :rounded, width = PT.Fixed(30)))
end
```

[`with_theme`](@ref) is task-local, so it composes with `with_logger` and with concurrent
tasks.

## Built-in themes

| Theme                   | Description                                             |
|:------------------------|:--------------------------------------------------------|
| [`theme__default`](@ref) | Sets nothing; everything uses the package defaults.     |
| [`theme__ascii`](@ref)   | Every shape uses only ASCII characters.                 |
| [`theme__nano`](@ref)    | Function: every element in the colors of a nano palette. |

```@example themes
pretty_terminal(el; theme = PT.theme__ascii)
```

## ASCII fallback

When the terminal does not support Unicode, each format automatically falls back to its
ASCII counterpart, declared by [`ascii_element_theme`](@ref). Only the character-related fields
are replaced; alignments and other options are kept. The keyword `unicode` of
[`pretty_terminal`](@ref) forces either behavior:

```@example themes
pretty_terminal(PT.Panel(PT.Tree(PT.TreeNode("root", ["a", "b"])); title = "ASCII"); unicode = false)
```

## Colors

The default faces use the 16 basic terminal colors, so they follow the palette of the
terminal. To change them, set the style in a theme:

```@example themes
PT.with_theme(PT.Theme(; rule_style = PT.RuleStyle(; line = Face(; foreground = :green)))) do
    pretty_terminal(PT.Rule("Green"; width = PT.Fixed(30)))
end
```

A face set in a style replaces the default face of that part as a whole.

## Deriving a theme

A theme can be created from another one. The objects that are passed replace the fields
that they set, and everything else is kept:

```julia
format = PT.MarkdownTextFormat(; code = (; line_numbers = true))
theme  = PT.Theme(PT.theme__nano(:wood); markdown_text_format = format)
```

Here, the new theme is the nano one with numbered lines in the code blocks. Fields that
are named tuples, such as `code`, are merged keyword by keyword.

## The nano themes

[`theme__nano`](@ref) creates a theme from one of the palettes of
[nano-theme.nvim](https://github.com/ronisbr/nano-theme.nvim). Each palette has ten
semantic colors, and the theme uses them for every element: the borders, the guides, and
the other recessive parts are *faded*; the marks, the bars, and the links are *salient*;
the titles are *strong*; the warnings are *popout*; and the errors are *critical*.

```julia
pretty_terminal(el; theme = PT.theme__nano())                      # :default, dark
pretty_terminal(el; theme = PT.theme__nano(:wood))                 # dark
pretty_terminal(el; theme = PT.theme__nano(:ocean; mode = :light))
```

To use it everywhere without passing it to each call, make it the global default theme,
for example in the file `~/.julia/config/startup.jl`:

```julia
PT.set_default_theme!(PT.theme__nano())
```

The variants are listed by [`nano_variants`](@ref):

```@example themes
PT.nano_variants()
```

Each variant has a dark and a light palette, selected by the keyword `mode`, which is
`:dark` by default. The colors have 24 bits and assume that the background of the terminal
is the one of the palette, or one close to it.

In a [`MarkdownText`](@ref), the headings have the default bars in the salient color, the
code blocks are bands without a border, and the tables have only a line under their labels.
The Julia code is highlighted with the colors of the palette:

```julia
pretty_terminal(PT.MarkdownText(read("README.md", String)); theme = PT.theme__nano())
```

`PT.theme__nano()` is the theme of the documentation shown by [`display_docs!`](@ref).
