## Description #############################################################################
#
# Tests of the `Image` element: the ways of drawing, the sizes, the image files, the
# extensions for the image packages, and the images in Markdown.
#
############################################################################################

@testset "Images" verbose = true begin
    # Image with 4 × 2 pixels: one color per pixel.
    pixels = [
        0xff0000 0x00ff00 0x0000ff 0xffffff
        0xffff00 0x00ffff 0xff00ff 0x000000
    ]

    png = PT._image__encode_png(UInt32.(pixels))

    @testset "Ways of Drawing" begin
        image = PT.Image(pixels; alt = "Colors")

        test_reference("image__blocks", image; color = true)
        test_reference("image__kitty", image; color = true, graphics = :kitty)
        test_reference("image__iterm2", image; color = true, graphics = :iterm2)
        test_reference("image__none", image; color = true, graphics = :none)

        # Without colors, or without Unicode for the half blocks, the text is shown.
        @test render_string(image) == "[image: Colors]\n"
        @test render_string(image; graphics = :kitty) == "[image: Colors]\n"
        @test render_string(image; color = true, unicode = false) ==
            render_string(image; color = true, graphics = :none)
        @test render_string(PT.Image(pixels)) == "[image]\n"

        # The element selects its own way of drawing, but a protocol of the terminal is
        # used only if the context has one.
        blocks = render_string(image; color = true)

        @test render_string(PT.Image(pixels; graphics = :kitty); color = true) == blocks
        @test render_string(
            PT.Image(pixels; alt = "Colors", graphics = :none); color = true
        ) == render_string(image; color = true, graphics = :none)
        @test render_string(
            PT.Image(pixels; graphics = :blocks); color = true, graphics = :kitty
        ) == blocks
        @test render_string(
            PT.Image(pixels; graphics = :iterm2); color = true, graphics = :kitty
        ) == render_string(image; color = true, graphics = :iterm2)

        @test_throws ArgumentError PT.Image(pixels; graphics = :sixel)
        @test_throws ArgumentError render_string(image; color = true, graphics = :sixel)
    end

    @testset "Sizes" begin
        # A matrix has one column for each column of pixels, and two rows of pixels for
        # each line.
        @test render_string(PT.Image(pixels); color = true) |> x -> count('\n', x) == 1

        test_reference("image__wide", PT.Image(pixels; width = PT.Fixed(8)); color = true)
        test_reference(
            "image__height_limit",
            PT.Image(pixels; width = PT.Fixed(8), height = PT.Fixed(1));
            color = true,
        )

        # The image never takes more than the available width.
        big = PT.Image(fill(0x336699, 40, 200))
        out = render_string(big; color = true, display_size = (24, 30))

        @test all(l -> textwidth(replace(l, r"\e\[[0-9;]*m" => "")) == 30, split(out))

        # Transparent pixels are not colored.
        clear = PT._image__from_pixels(UInt32[0xff000000 0x00ff0000; 0x0000ff00 0xff000000])

        test_reference("image__transparent", clear; color = true)

        # An image is a rectangle like any other element.
        test_reference(
            "image__in_panel",
            PT.Panel(PT.Image(pixels; alt = "Colors"); title = "Image");
            color = true,
            graphics = :kitty,
        )
        test_reference(
            "image__in_hstack",
            PT.HStack("Left", PT.Image(pixels), "Right"; gap = 1);
            color = true,
            graphics = :iterm2,
        )
    end

    @testset "Region" begin
        # Picture with 16 × 4 cells at its natural size.
        picture = fill(0x336699, 8, 16)

        # The layout sizes the region, and `fit` sizes the picture inside it.
        test_reference(
            "image__fit_contain", PT.Image(picture; width = PT.Fixed(24)); color = true
        )
        test_reference(
            "image__fit_natural",
            PT.Image(picture; width = PT.Fixed(24), fit = :natural, alignment = :c);
            color = true,
        )
        test_reference(
            "image__fit_stretch",
            PT.Image(picture; width = PT.Fixed(24), height = PT.Fixed(2), fit = :stretch);
            color = true,
        )
        test_reference(
            "image__fit_natural_small",
            PT.Image(picture; width = PT.Fixed(8), fit = :natural);
            color = true,
        )

        # Without a definite height, the stretched picture keeps its proportions.
        @test render_string(
            PT.Image(picture; width = PT.Fixed(24), fit = :stretch); color = true
        ) == render_string(PT.Image(picture; width = PT.Fixed(24)); color = true)

        # The border is around the region, and the alignments place the picture in it.
        test_reference(
            "image__border",
            PT.Image(
                picture;
                width = PT.Fixed(30),
                height = PT.Fixed(8),
                border = :rounded,
                fit = :natural,
                alignment = :r,
                vertical_alignment = :b,
            );
            color = true,
        )
        test_reference(
            "image__border_natural", PT.Image(picture; border = :double); color = true
        )
        test_reference(
            "image__border_ascii",
            PT.Image(picture; alt = "Blue", border = :rounded, caption = "Caption");
            color = true,
            unicode = false,
        )

        # The caption is in the bottom border, or under the picture without a border.
        test_reference(
            "image__caption_border",
            PT.Image(
                picture;
                width = PT.Fixed(30),
                border = :rounded,
                fit = :natural,
                alignment = :c,
                caption = "Lorentz factor",
            );
            color = true,
        )
        test_reference(
            "image__caption", PT.Image(picture; caption = "Lorentz factor"); color = true
        )
        test_reference(
            "image__caption_long",
            PT.Image(
                picture;
                width = PT.Fill(),
                fit = :natural,
                alignment = :c,
                caption = "A long caption that is wider than the picture",
            );
            color = true,
            display_size = (24, 40),
        )
        test_reference(
            "image__caption_alt",
            PT.Image(picture; alt = "Blue", caption = "Lorentz factor"),
        )
        test_reference(
            "image__caption_kitty",
            PT.Image(picture; border = :single, caption = "Blue");
            color = true,
            graphics = :kitty,
        )

        @test_throws ArgumentError PT.Image(picture; fit = :cover)
        @test_throws ArgumentError PT.Image(picture; border = :wavy)
    end

    @testset "Files" begin
        @test PT._image__probe(png) == (:png, (2, 4))
        @test PT._image__probe(UInt8[b"GIF89a"..., 0x10, 0x00, 0x08, 0x00]) ==
            (:gif, (8, 16))

        jpeg = UInt8[
            0xff,
            0xd8,
            0xff,
            0xe0,
            0x00,
            0x04,
            0x00,
            0x00,
            0xff,
            0xc0,
            0x00,
            0x11,
            0x08,
            0x00,
            0x20,
            0x00,
            0x40,
            0x03,
        ]

        @test PT._image__probe(jpeg) == (:jpeg, (32, 64))
        @test PT._image__probe(UInt8[1, 2, 3]) == (:unknown, (0, 0))

        mktempdir() do dir
            path = joinpath(dir, "colors.png")
            write(path, png)

            # The file is sent to the terminal as it is.
            file = PT.Image(path; width = PT.Fixed(4))

            @test file.alt == "colors.png"
            @test render_string(file; color = true, graphics = :kitty) ==
                render_string(PT.Image(pixels); color = true, graphics = :kitty)
            @test render_string(
                PT.Image(png; width = PT.Fixed(4)); color = true, graphics = :iterm2
            ) == render_string(PT.Image(pixels); color = true, graphics = :iterm2)

            # The natural size of a file assumes cells of 8 × 16 pixels.
            @test PT.measure(PT.Image(path), context(; color = :truecolor)).maximum == 1

            # A file that does not exist is replaced by its alternative text.
            missing_file = PT.Image(joinpath(dir, "nothing.png"))

            @test render_string(missing_file; color = true, graphics = :kitty) ==
                "\e[90m[image: nothing.png]\e[39m\n"

            # The text is wrapped if the width of the image is too small for it.
            narrow = PT.Image(
                joinpath(dir, "nothing.png"); alt = "A B", width = PT.Fixed(8)
            )

            @test render_string(narrow) == "[image:\nA B]\n"
        end
    end

    @testset "Image Packages" begin
        # A matrix of colors is the same as a matrix of integers.
        colors = [
            RGB(1, 0, 0) RGB(0, 1, 0) RGB(0, 0, 1) RGB(1, 1, 1)
            RGB(1, 1, 0) RGB(0, 1, 1) RGB(1, 0, 1) RGB(0, 0, 0)
        ]

        @test render_string(PT.Image(colors); color = true) ==
            render_string(PT.Image(pixels); color = true)

        clear = [RGBA(0, 0, 0, 0) RGBA(1, 0, 0, 1); RGBA(0, 1, 0, 1) RGBA(0, 0, 0, 0)]

        @test render_string(PT.Image(clear); color = true) ==
            read(joinpath(REFERENCE_DIR, "image__transparent.txt"), String)

        @test render_string(PT.Image(Gray.([0.0 1.0])); color = true) ==
            render_string(PT.Image([0x000000 0xffffff]); color = true)

        # The PNG files written by the package are read back by the image packages.
        @test RGB.(FileIO.load(IOBuffer(png))) == colors

        # With the image packages, a file can be drawn with half blocks.
        @test render_string(PT.Image(png; width = PT.Fixed(4)); color = true) ==
            render_string(PT.Image(pixels); color = true)

        # Bytes that are not an image are replaced by the alternative text.
        @test render_string(PT.Image(UInt8[1, 2, 3]; alt = "Broken"); color = true) ==
            "\e[90m[image: Broken]\e[39m\n"
    end

    @testset "Context" begin
        @test context(; color = :truecolor).graphics === :blocks
        @test context().graphics === :none
        @test context(; color = :truecolor, unicode = false).graphics === :none

        ctx = PT.RenderContext(devnull; color = :truecolor, graphics = :kitty)

        @test ctx.graphics === :kitty
        @test PT.RenderContext(devnull; graphics = :kitty).graphics === :none
        @test_throws ArgumentError PT.RenderContext(devnull; graphics = :sixel)

        variables = ("TMUX", "KITTY_WINDOW_ID", "TERM", "TERM_PROGRAM", "LC_TERMINAL")
        clean     = [v => nothing for v in variables]

        detect(pairs...) =
            withenv(() -> PT._context__detect_graphics(true), clean..., pairs...)

        @test detect() === :blocks
        @test detect("KITTY_WINDOW_ID" => "1") === :kitty
        @test detect("TERM" => "xterm-kitty") === :kitty
        @test detect("TERM" => "xterm-ghostty") === :kitty
        @test detect("TERM_PROGRAM" => "rex") === :kitty
        @test detect("TERM" => "xterm-rex") === :kitty
        @test detect("TERM_PROGRAM" => "iTerm.app") === :iterm2
        @test detect("TERM_PROGRAM" => "WezTerm") === :iterm2
        @test detect("TERM_PROGRAM" => "vscode") === :iterm2
        @test detect("LC_TERMINAL" => "iTerm2") === :iterm2
        @test detect("KITTY_WINDOW_ID" => "1", "TMUX" => "/tmp/tmux") === :blocks

        # An output that is not a terminal never receives a protocol.
        withenv("KITTY_WINDOW_ID" => "1") do
            @test PT._context__detect_graphics(false) === :blocks
            @test PT.RenderContext(IOBuffer(); color = :truecolor).graphics === :blocks
        end
    end

    @testset "Escape Sequences in Lines" begin
        line = PT._attach_escape("abc", "<", ">")
        io   = IOBuffer()

        PT._write_line(io, PT._concat("x", line, "y"), :truecolor)
        @test String(take!(io)) == "x<abc>y"

        # Without colors, no escape sequence is written.
        PT._write_line(io, PT._concat("x", line, "y"), :none)
        @test String(take!(io)) == "xabcy"

        # Cells that must be skipped are replaced by a movement of the cursor, unless the
        # line was cropped.
        skip = PT._attach_escape("   ", "<", ">"; skip = true)

        PT._write_line(io, PT._concat("x", skip, "y"), :truecolor)
        @test String(take!(io)) == "x<\e[3C>y"

        PT._write_line(io, PT._crop(PT._concat("x", skip, "y"), 3), :truecolor)
        @test String(take!(io)) == "x  "
    end

    @testset "Markdown" begin
        mktempdir() do dir
            mkpath(joinpath(dir, "figures"))
            write(joinpath(dir, "figures", "colors.png"), png)

            markdown = """
            Text with ![an inline image](figures/colors.png) inside.

            ![Colors](figures/colors.png)

            ![Remote](https://example.com/image.png)

            ![](figures/nothing.png)
            """

            # Without colors, every image is its alternative text.
            @test render_string(PT.MarkdownText(markdown; image_root = dir)) == """
            Text with an inline image inside.

            [image: Colors]

            [image: Remote]

            [image: nothing.png]
            """

            test_reference(
                "markdown__image",
                PT.MarkdownText(
                    markdown; image_root = dir, image = (; width = PT.Fixed(4))
                );
                color = true,
                graphics = :kitty,
            )

            # A title in quotes after the path is the caption.
            titled = "![Colors](figures/colors.png \"The colors\")"

            @test render_string(PT.MarkdownText(titled; image_root = dir)) ==
                "[image: Colors]\n  The colors\n"

            test_reference(
                "markdown__image_caption",
                PT.MarkdownText(
                    titled;
                    image_root = dir,
                    image = (; border = :rounded, width = PT.Fixed(20)),
                );
                color = true,
                graphics = :kitty,
            )

            # Without the root, the path is relative to the current directory.
            cd(dir) do
                @test render_string(
                    PT.MarkdownText(markdown); color = true, graphics = :kitty
                ) == render_string(
                    PT.MarkdownText(markdown; image_root = dir);
                    color = true,
                    graphics = :kitty,
                )
            end
        end
    end
end
