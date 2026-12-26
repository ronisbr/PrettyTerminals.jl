# Image

```@meta
CurrentModule = PrettyTerminals
```

```@setup image
using PrettyTerminals
import PrettyTerminals as PT
```

[`Image`](@ref) shows a picture, given as a file or as a matrix of pixels, inside a
region. The region is a rectangle of cells like every other element; hence, it can be
placed in panels, stacks, grids, and Markdown documents.

| Part      | Value                                                        |
|:----------|:-------------------------------------------------------------|
| `content` | The image.                                                   |
| `layout`  | Size of the region. Width `Fit()`: the natural size of the picture. |
| `format`  | [`ImageFormat`](@ref): `graphics`, `fit`, `border`.          |
| `style`   | [`ImageStyle`](@ref): `alt`, `border`, `caption`.            |

```julia
pretty_terminal(PT.Image("ground_track.png"; alt = "Ground track", width = PT.Fixed(40)))
```

To show the figures of the plotting packages in the terminal, see
[Figures in the terminal](@ref).

## Ways of drawing

An image is drawn in one of four ways:

| `graphics` | How it is drawn                                               | Where |
|:-----------|:--------------------------------------------------------------|:------|
| `:kitty`   | Graphics protocol of kitty, with one placeholder per cell     | kitty, Ghostty, rex |
| `:iterm2`  | Inline images of iTerm2                                       | iTerm2, WezTerm, VS Code |
| `:blocks`  | Half blocks with two colors: two pixels per cell              | Any output with colors and Unicode |
| `:none`    | The alternative text, as `[image: <alt>]`                     | Everywhere |

The way is detected from the environment when the output is a terminal. Any other output,
such as a string or a file, uses the half blocks, and so do live regions and terminals
inside tmux. Without colors, the alternative text is shown; hence, the output with
`color = false` is plain text.

The keyword `graphics` of [`pretty_terminal`](@ref) sets the way for the whole output, and
the format field `graphics` sets it for one image. An image asks for `:kitty` or `:iterm2`
in vain if the output is not drawn with a protocol of the terminal: the half blocks are
used.

```julia
pretty_terminal(el; graphics = :blocks)

PT.Image("ground_track.png"; graphics = :none)
```

## Matrices of pixels

A matrix of integers is an image in which each entry is a pixel given as `0xRRGGBB`, and
the first row is the top. No other package is needed:

```@example image
# Hue from left to right, and brightness from top to bottom.
function pixel(i, j)
    h = 6 * (j - 1) / 48
    x = 1 - abs(h % 2 - 1)
    v = 1 - (i - 1) / 16

    r, g, b = h < 1 ? (1, x, 0) : h < 2 ? (x, 1, 0) : h < 3 ? (0, 1, x) :
              h < 4 ? (0, x, 1) : h < 5 ? (x, 0, 1) : (1, 0, x)

    byte(c) = UInt32(round(255 * v * c))

    return byte(r) << 16 | byte(g) << 8 | byte(b)
end

pixels = [pixel(i, j) for i in 1:16, j in 1:48]

pretty_terminal(
    PT.Panel(PT.Image(pixels; alt = "Colors"); title = "Matrix of pixels"); color = true
)
```

The examples of this page pass `color = true` because the output of the documentation is
not a terminal; without colors, the alternative text would be shown.

With **ColorTypes.jl** loaded, for example by `using Colors`, a matrix of colors is also
accepted, and its transparency is kept:

```julia
using Colors

pretty_terminal(PT.Image([RGB(1, 0, 0) RGB(0, 1, 0); RGB(0, 0, 1) RGBA(0, 0, 0, 0)]))
```

## Files and image packages

The protocols of the terminals receive the file as it is: kitty reads PNG files, and
iTerm2 reads PNG, JPEG, and GIF files. Nothing else is needed for them.

The half blocks need the pixels of the image, and so does kitty for a file that is not a
PNG. The files are decoded only if **FileIO.jl** and a package that reads the format are
loaded:

```julia
using PrettyTerminals, FileIO, ImageIO
```

Without them, a file that cannot be sent to the terminal is replaced by its alternative
text. The same happens with a file that does not exist or that cannot be read; no error is
thrown.

## Region and picture

The layout sets the size of the region, and the format field `fit` sets the size of the
picture inside it:

| `fit`      | Size of the picture                                              |
|:-----------|:-----------------------------------------------------------------|
| `:contain` | As large as the region allows, keeping its proportions (default) |
| `:natural` | Its own size, reduced only if it does not fit in the region      |
| `:stretch` | The whole region, without keeping its proportions                |

The fields `alignment` and `vertical_alignment` of the layout place the picture in the
region. Hence, a picture is centered with a region that takes the available width and
`fit = :natural`:

```@example image
small = pixels[1:8, 1:16]

pretty_terminal(
    PT.VStack(
        PT.Image(small; width = PT.Fixed(40), border = :single),
        PT.Image(small; width = PT.Fixed(40), border = :single, fit = :natural, alignment = :c),
        PT.Image(
            small; width = PT.Fixed(40), height = PT.Fixed(4), border = :single, fit = :stretch
        ),
    );
    color = true,
)
```

Without a width, the region has the natural size of the picture, and it is never wider
than the available width. The natural size of a file assumes cells of 8 × 16 pixels, and
that of a matrix is one column for each column of pixels and one line for each two rows.
The height of the region follows from the picture unless the layout sets it, and
`:stretch` is the same as `:contain` in a region without a definite height.

## Border and caption

The format field `border` draws a border around the region, with the same shapes as those
of a [`Panel`](@ref). The keyword `caption` is a text embedded in the bottom border; in a
region without a border, it is shown under the picture, centered on it:

```@example image
pretty_terminal(
    PT.HStack(
        PT.Image(
            small;
            width     = PT.Fixed(30),
            border    = :rounded,
            fit       = :natural,
            alignment = :c,
            caption   = "With a border",
        ),
        PT.Image(small; caption = "Without a border");
        gap = 3,
    );
    color = true,
)
```

## Alternative text

The alternative text is the keyword `alt`, or the name of the file without it. Its face is
the field `alt` of the style:

```@example image
pretty_terminal(PT.Image("ground_track.png"; alt = "Ground track"))
```

## Defaults

The built-in defaults, used for every field that neither the element nor a theme sets:

```@repl image
PT.default_element_theme(PT.ImageFormat)
PT.default_element_theme(PT.ImageStyle)
```

See [`Image`](@ref) for the complete list of keywords.
