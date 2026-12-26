## Description #############################################################################
#
# Tests of the mathematical expressions: the conversion of LaTeX to Unicode text, the
# `Math` element, the typeset images, and the expressions in Markdown.
#
############################################################################################

@testset "Math" verbose = true begin
    @testset "LaTeX to Unicode" begin
        convert = PT._latex_to_unicode

        # Symbols, subscripts, and superscripts.
        @test convert(raw"E = mc^2") == "E = mc²"
        @test convert(raw"\alpha + \beta \leq \Gamma") == "α + β ≤ Γ"
        @test convert(raw"x_1 + x_{n+1} + x^{n+1} + x_{ij}") == "x₁ + xₙ₊₁ + xⁿ⁺¹ + xᵢⱼ"
        @test convert(raw"e^{i\pi} + 1 = 0") == "e^(iπ) + 1 = 0"
        @test convert(raw"a^{b^c}") == "a^(bᶜ)"
        @test convert(raw"x^\infty") == "x^∞"

        # Fractions and roots.
        @test convert(raw"\frac{a}{b}") == "a/b"
        @test convert(raw"\frac{a+b}{c-d}") == "(a+b)/(c-d)"
        @test convert(raw"\frac{(a+b)}{2}") == "(a+b)/2"
        @test convert(raw"\frac{\sqrt{\pi}}{2}") == "√π/2"
        @test convert(raw"\sqrt{x+1}") == "√(x+1)"
        @test convert(raw"\frac{1}{\sqrt{1 - \beta^2}}") == "1/√(1 - β²)"
        @test convert(raw"\frac{f(x)}{g(x) + 1}") == "f(x)/(g(x) + 1)"
        @test convert(raw"\sqrt[3]{x} + \sqrt[4]{y} + \sqrt[n]{z}") == "∛x + ∜y + ⁿ√z"
        @test convert(raw"\int_0^\infty e^{-x^2} dx = \frac{\sqrt{\pi}}{2}") ==
            "∫₀^∞ e^(-x²) dx = √π/2"
        @test convert(raw"\sum_{i=1}^{n} i = \frac{n(n+1)}{2}") == "∑ᵢ₌₁ⁿ i = n(n+1)/2"

        # Functions, alphabets, accents, and text.
        @test convert(raw"\sin\theta + \sin x + \sin(x)") == "sin θ + sin x + sin(x)"
        @test convert(raw"\mathbb{R}^n \to \mathbb{R}") == "ℝⁿ → ℝ"
        @test convert(raw"\mathbf{A}\vec{x} = \hat{b}") == "𝐀x⃗ = b̂"
        @test convert(raw"\dot{q} + \overline{AB}") == "q̇ + A̅B̅"
        @test convert(raw"x \text{ if } x > 0") == "x if x > 0"
        @test convert(raw"\|x\|_2 \cdot \left( a \right)") == "‖x‖₂ ⋅ ( a )"

        # Spaces, line breaks, and unknown commands.
        @test convert("a   +\n  b") == "a + b"
        @test convert(raw"a \, b \quad c") == "a b c"
        @test convert(raw"\begin{aligned} a &= b \\ c &= d \end{aligned}") == "a = b\nc = d"
        @test convert(raw"\unknowncommand x") == raw"\unknowncommand x"
        @test convert(raw"\frac{a}") == "a/"
        @test convert("") == ""
    end

    @testset "Matrices and Environments" begin
        convert = PT._latex_to_unicode

        # The delimiters are as tall as the matrix, and the columns are centered.
        @test convert(raw"\begin{pmatrix} a & b \\ c & d \end{pmatrix}") == """
        ⎛ a  b ⎞
        ⎝ c  d ⎠"""

        @test convert(raw"""
                      A = \begin{bmatrix}
                          1 & 0 & 0 \\
                          0 & \cos\theta & -\sin\theta \\
                          0 & \sin\theta & \cos\theta
                      \end{bmatrix}""") == """
                                          ⎡ 1    0       0   ⎤
                                      A = ⎢ 0  cos θ  -sin θ ⎥
                                          ⎣ 0  sin θ   cos θ ⎦"""

        # The text beside a matrix is in its middle line.
        @test convert(raw"""
                      \begin{pmatrix} t' \\ x' \end{pmatrix} =
                      \gamma \begin{pmatrix} 1 & -\beta \\ -\beta & 1 \end{pmatrix}
                      \begin{pmatrix} t \\ x \end{pmatrix}""") == """
                                                             ⎛ t' ⎞     ⎛  1  -β ⎞ ⎛ t ⎞
                                                             ⎝ x' ⎠ = γ ⎝ -β   1 ⎠ ⎝ x ⎠"""

        @test convert(raw"\begin{vmatrix} a & b \\ c & d \end{vmatrix} = ad - bc") == """
        │ a  b │
        │ c  d │ = ad - bc"""

        @test convert(raw"\begin{matrix} 1 & 2 \\ 3 & 4 \end{matrix}") == "1  2\n3  4"

        @test convert(
            raw"\begin{Bmatrix} 1 \\ 2 \\ 3 \\ 4 \end{Bmatrix} + \begin{Vmatrix} a \\ b \end{Vmatrix}",
        ) == """
        ⎧ 1 ⎫
        ⎪ 2 ⎪   ║ a ║
        ⎨ 3 ⎬ + ║ b ║
        ⎩ 4 ⎭"""

        # A matrix inside another one.
        @test convert(
            raw"\begin{pmatrix} A & B \\ C & \begin{pmatrix} 1 & 2 \\ 3 & 4 \end{pmatrix} \end{pmatrix}",
        ) == """
        ⎛ A       B     ⎞
        ⎜     ⎛ 1  2 ⎞  ⎟
        ⎝ C   ⎝ 3  4 ⎠  ⎠"""

        # A matrix with one row has plain delimiters.
        @test convert(raw"\begin{pmatrix} a & b \end{pmatrix}") == "(a b)"

        # The cases have a brace to their left, and their columns start at the left.
        @test convert(
            raw"|x| = \begin{cases} x & \text{if } x \geq 0 \\ -x & \text{otherwise} \end{cases}",
        ) == """
              ⎧ x   if x ≥ 0
        |x| = ⎨
              ⎩ -x  otherwise"""

        @test convert(
            raw"f(x) = \begin{cases} 1 & x > 0 \\ 0 & x = 0 \\ -1 & x < 0 \end{cases}"
        ) == """
               ⎧ 1   x > 0
        f(x) = ⎨ 0   x = 0
               ⎩ -1  x < 0"""

        # The arrays have the alignment of their specification, and the delimiters written
        # with `\left` and `\right` are as tall as their content.
        @test convert(raw"\left[ \begin{array}{cc} a & b \\ c & d \end{array} \right]") ==
            """
⎡ a  b ⎤
⎣ c  d ⎦"""

        @test convert(raw"\begin{array}{lr} left & r \\ l & right \end{array}") == """
        left      r
        l     right"""

        @test convert(raw"\left( \begin{matrix} a \\ b \\ c \end{matrix} \right)^T") == """
        ⎛ a ⎞ᵀ
        ⎜ b ⎟
        ⎝ c ⎠"""

        @test convert(raw"\left. \frac{df}{dx} \right|_{x_0}") == "df/dx |_(x₀)"

        # In the other environments, the rows are aligned at the separator.
        @test convert(raw"\begin{aligned} x + y &= 10 \\ 2x &= 4 + y \end{aligned}") == """
        x + y = 10
           2x = 4 + y"""

        @test convert(raw"x + y &= 10 \\[2pt] 2x &= 4 + y") == """
        x + y = 10
           2x = 4 + y"""

        # With only one line, the rows are separated by semicolons and the cells by commas.
        inline = source -> convert(source; inline = true)

        @test inline(
            raw"\begin{pmatrix} \cos\theta & -\sin\theta \\ \sin\theta & \cos\theta \end{pmatrix}",
        ) == "(cos θ, -sin θ; sin θ, cos θ)"
        @test inline(raw"\begin{bmatrix} 1 & 0 \\ 0 & 1 \end{bmatrix}") == "[1, 0; 0, 1]"
        @test inline(raw"\begin{cases} x & x \geq 0 \\ -x & x < 0 \end{cases}") ==
            "{x, x ≥ 0; -x, x < 0"
        @test inline(raw"\begin{aligned} a &= b \\ c &= d \end{aligned}") == "a = b c = d"

        # An environment that is not closed, or an empty one, is not an error.
        @test convert(raw"\begin{pmatrix} a & b \\ c & d") == "⎛ a  b ⎞\n⎝ c  d ⎠"
        @test convert(raw"\begin{pmatrix} \end{pmatrix}") == ""
        @test convert(raw"a \right) b") == "a b"

        # The element does not wrap an expression with several lines.
        matrix = PT.Math(raw"\begin{pmatrix} a & b \\ c & d \end{pmatrix}")

        test_reference("math__matrix", PT.Panel(matrix; title = "Matrix"))
        @test render_string(matrix; display_size = (24, 5)) == "⎛ a  \n⎝ c  \n"
        @test render_string(matrix; unicode = false) ==
            raw"\begin{pmatrix} a & b \\ c & d \end{pmatrix}" * "\n"

        # In Markdown, a matrix in a sentence has one line.
        @test render_string(
            PT.MarkdownText(
                raw"The identity is $\begin{bmatrix} 1 & 0 \\ 0 & 1 \end{bmatrix}$."
            ),
        ) == "The identity is [1, 0; 0, 1].\n"
    end

    source = raw"\int_0^\infty e^{-x^2} dx = \frac{\sqrt{\pi}}{2}"

    @testset "Element" begin
        @test render_string(PT.Math(source)) == "∫₀^∞ e^(-x²) dx = √π/2\n"
        @test render_string(PT.Math(source; render = :unicode)) ==
            "∫₀^∞ e^(-x²) dx = √π/2\n"
        @test render_string(PT.Math(source; render = :source)) == source * "\n"
        @test render_string(PT.Math("E = mc^2"); color = true) == "\e[36mE = mc²\e[39m\n"

        test_reference("math__in_panel", PT.Panel(PT.Math("E = mc^2"); title = "Energy"))
        test_reference(
            "math__wrapped", PT.Math(source; width = PT.Fixed(12)); display_size = (24, 20)
        )
        test_reference(
            "math__lines", PT.Math(raw"\begin{aligned} a &= b \\ c &= d \end{aligned}")
        )

        style = PT.MathStyle(; text = Face(; foreground = :magenta, weight = :bold))

        @test render_string(PT.Math("x^2"; style); color = true) ==
            "\e[35m\e[1mx²\e[39m\e[22m\n"

        theme = PT.Theme(; math_format = PT.MathFormat(; render = :source))

        @test render_string(PT.Math("x^2"); theme) == "x^2\n"
        @test render_string(PT.Math("x^2"; render = :unicode); theme) == "x²\n"

        # Without Unicode, the source is shown.
        @test render_string(PT.Math("x^2 + \\alpha"); unicode = false) == "x^2 + \\alpha\n"
        @test_throws ArgumentError PT.Math("x"; render = :latex)
    end

    @testset "Typeset Images" begin
        # The images are kept in a directory of the tests instead of the scratch space.
        cache = mktempdir()
        PT._MATH_CACHE_DIRECTORY[] = cache

        matrix = raw"\begin{pmatrix} a & b \\ c & d \end{pmatrix}"

        # An expression is typeset when it is shown for the first time, which is logged,
        # and its image is read from the cache afterward.
        kitty = @test_logs (:info, "Typesetting 1 equation...") render_string(
            PT.Math(source); color = true, graphics = :kitty
        )

        @test startswith(kitty, "\e_Ga=T,U=1,q=2,f=100,")
        @test length(readdir(cache)) == 1

        again = @test_logs render_string(PT.Math(source); color = true, graphics = :kitty)

        @test again == kitty

        # The image has a whole number of cells, and it is a rectangle of that size.
        kind, dimensions = PT._image__probe(read(only(readdir(cache; join = true))))

        @test kind === :png
        @test dimensions[1] % 48 == 0
        @test dimensions[2] % 24 == 0
        @test count('\n', kitty) == dimensions[1] ÷ 48
        @test occursin(",c=$(dimensions[2] ÷ 24),r=$(dimensions[1] ÷ 48),", kitty)

        # Every expression of an element is typeset at once, and only those that are not
        # in the cache. The color is part of the identity of an image.
        style   = PT.MathStyle(; text = Face(; foreground = :magenta))
        several = PT.VStack(PT.Math(source), PT.Math(matrix), PT.Math(matrix; style))

        output = @test_logs (:info, "Typesetting 2 equations...") render_string(
            several; color = true, graphics = :kitty
        )

        @test count("\e_Ga=T", output) == 3
        @test length(readdir(cache)) == 3
        @test_logs render_string(several; color = true, graphics = :iterm2)

        # Environments such as the matrices are supported.
        @test occursin(
            "\e]1337;File=inline=1;",
            render_string(PT.Math(matrix); color = true, graphics = :iterm2),
        )

        # The image is used only with a protocol of the terminal, and only if it is wanted.
        unicode = "\e[36m∫₀^∞ e^(-x²) dx = √π/2\e[39m\n"

        @test render_string(PT.Math(source); color = true) == unicode
        @test render_string(
            PT.Math(source; render = :unicode); color = true, graphics = :kitty
        ) == unicode
        @test render_string(PT.Math(source); graphics = :kitty) ==
            "∫₀^∞ e^(-x²) dx = √π/2\n"
        @test render_string(
            PT.Math(source; render = :image); color = true, graphics = :kitty
        ) == kitty

        # An image that does not fit is shown as text.
        @test !occursin(
            "\e_G",
            render_string(
                PT.Math(source); color = true, graphics = :kitty, display_size = (24, 8)
            ),
        )

        # An expression that is not valid is shown as text, and it is not tried again.
        broken = PT.Math(raw"\frac{a}{")

        @test (@test_logs (:info, "Typesetting 1 equation...") render_string(
            broken; color = true, graphics = :kitty
        )) == "\e[36ma/\e[39m\n"
        @test (@test_logs render_string(broken; color = true, graphics = :kitty)) ==
            "\e[36ma/\e[39m\n"

        # Without the collection of the expressions, each one is typeset when it is needed.
        ctx = PT.RenderContext(
            devnull; color = :truecolor, graphics = :kitty, display_size = (24, 60)
        )

        block = @test_logs (:info, "Typesetting 1 equation...") PT.render(
            PT.Panel(PT.Math("x^2 + y^2")), ctx, 60
        )

        @test all(l -> textwidth(l) == block.width, block.lines)
        @test any(l -> occursin(PT._KITTY_PLACEHOLDER, l), block.lines)

        # The scale of the format selects the size of the font: by default, an
        # expression with one line takes two lines of the terminal.
        lines(el) = count('\n', render_string(el; color = true, graphics = :kitty))

        @test PT.default_element_theme(PT.MathFormat).scale == 2
        @test lines(PT.Math("x + y")) == 2

        single = @test_logs (:info, "Typesetting 1 equation...") lines(
            PT.Math("x + y"; scale = 1)
        )

        @test single == 1

        # The image is as tall as its glyphs; hence, the number of lines also depends
        # on the expression.
        triple = @test_logs (:info, "Typesetting 1 equation...") lines(
            PT.Math("E = mc^2"; scale = 3)
        )

        @test triple == 3

        # The scale can be set for every expression in a theme, and the text is not
        # affected by it.
        theme = PT.Theme(; math_format = PT.MathFormat(; scale = 1))

        @test count(
            '\n', render_string(PT.Math("x + y"); theme, color = true, graphics = :kitty)
        ) == 1
        @test render_string(PT.Math("x + y"; scale = 3)) == "x + y\n"

        @test_throws ArgumentError PT.MathFormat(; scale = 0)
        @test_throws ArgumentError PT.MathFormat(; scale = -1)

        # The cache can be cleared.
        PT.clear_math_cache!()

        @test isempty(readdir(cache))
        @test_logs (:info, "Typesetting 1 equation...") render_string(
            PT.Math(source); color = true, graphics = :kitty
        )
    end

    @testset "Markdown" begin
        markdown = raw"""
        The energy is $E = mc^2$, and it costs $5. Also ``\alpha_1`` and `code $x$` and \$3.

        $$
        a^2 + b^2 = c^2
        $$

        ```math
        \frac{a}{b}
        ```

        ```julia
        x = "$y"
        ```

        - item with $x_i$:

          $$
          \sum_{i=1}^n x_i
          $$

        - next $$ x^2 $$ item
        """

        test_reference("markdown__math", PT.MarkdownText(markdown))
        test_reference(
            "markdown__math_keywords",
            PT.MarkdownText(
                markdown; math = (; render = :source, alignment = :c, width = PT.Fill())
            );
            display_size = (24, 50),
        )

        @test PT._markdown__convert_dollars("no math here") == "no math here"
        @test PT._markdown__convert_dollars(raw"a $x$ b") == "a ``x`` b"
        @test PT._markdown__convert_dollars(raw"$5 and $ 6 and x$") ==
            raw"\$5 and \$ 6 and x\$"
        @test PT._markdown__convert_dollars(raw"\$x\$") == raw"\$x\$"
        @test PT._markdown__convert_dollars(raw"`$x$` and ``$y$``") ==
            raw"`$x$` and ``$y$``"
        @test PT._markdown__convert_dollars(raw"$a$b$c$") == "``a``b``c``"
        @test PT._markdown__convert_dollars("\$\$ x \$\$") == "```math\nx\n```"
        @test PT._markdown__convert_dollars("a\n\$\$\nx\n\$\$\nb") ==
            "a\n\n```math\nx\n```\n\nb"
        @test PT._markdown__convert_dollars("\$\$\nnever closed") ==
            "\\\$\\\$\nnever closed"
        @test PT._markdown__convert_dollars(raw"$a \$ b$ and ` $y$") ==
            raw"``a \$ b`` and ` ``y``"

        # The length of an expression is not limited.
        long = "a + b "^50_000 * "c"
        @test PT._markdown__convert_dollars("\$$long\$") == "``$long``"

        @test render_string(PT.MarkdownText("An ``x^2`` here."); unicode = false) ==
            "An x^2 here.\n"

        # A parsed document is not changed.
        parsed = PT.Markdown.parse("``x^2``")

        @test render_string(PT.MarkdownText(parsed)) == "x²\n"

        # With the engine, the blocks are images and the expressions in sentences are text.
        kitty = render_string(
            PT.MarkdownText(raw"Inline $x^2$." * "\n\n" * raw"$$ x^2 $$");
            color = true,
            graphics = :kitty,
        )

        @test startswith(kitty, "Inline \e[36mx²\e[39m.\n\n\e_Ga=T,U=1,")
    end
end
