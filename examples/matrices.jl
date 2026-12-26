## Description #############################################################################
#
# Show how matrices and other environments written in LaTeX are rendered. Each case shows
# the source and, under it, the result.
#
# Run it from the root of the repository with:
#
#     julia --project=. examples/matrices.jl
#
# The expressions are shown as Unicode text, or as typeset images if the terminal draws
# images (kitty, Ghostty, rex, iTerm2, WezTerm, VS Code) and NodeJS_22_jll.jl and
# resvg_jll.jl are installed. Those packages are not dependencies of PrettyTerminals.jl.
# To try the images, use a temporary environment:
#
#     julia -e 'using Pkg; Pkg.activate(; temp = true); Pkg.develop(; path = ".");
#               Pkg.add(["NodeJS_22_jll", "resvg_jll"]);
#               include("examples/matrices.jl")'
#
# To compare, pass `unicode` as an argument to always show the text.
#
############################################################################################

using PrettyTerminals

import PrettyTerminals as PT

# The optional packages are loaded if they are installed.
# for package in (:NodeJS_22_jll, :resvg_jll)
#     try
#         @eval import $package
#     catch
#     end
# end

# How the expressions are shown: the first argument, or the default of the package.
render = isempty(ARGS) ? :auto : Symbol(first(ARGS))

# Title of each case and its LaTeX source.
cases = [
    "pmatrix" => raw"\begin{pmatrix} a & b \\ c & d \end{pmatrix}",
    "bmatrix after a text" => raw"""
    A = \begin{bmatrix}
        1 & 0 & 0 \\
        0 & \cos\theta & -\sin\theta \\
        0 & \sin\theta & \cos\theta
    \end{bmatrix}""",
    "Column vector" => raw"\mathbf{x} = \begin{pmatrix} x_1 \\ x_2 \\ x_3 \end{pmatrix}",
    "Product" => raw"""
    \begin{pmatrix} t' \\ x' \end{pmatrix} =
    \gamma \begin{pmatrix} 1 & -\beta \\ -\beta & 1 \end{pmatrix}
    \begin{pmatrix} t \\ x \end{pmatrix}""",
    "vmatrix (determinant)" => raw"\begin{vmatrix} a & b \\ c & d \end{vmatrix} = ad - bc",
    "matrix without delimiters" => raw"\begin{matrix} 1 & 2 \\ 3 & 4 \end{matrix}",
    "array with a column specification" => raw"""
    \left[ \begin{array}{cc} a & b \\ c & d \end{array} \right]""",
    "cases" => raw"""
    |x| = \begin{cases}
        x & \text{if } x \geq 0 \\
        -x & \text{otherwise}
    \end{cases}""",
    "Bmatrix and Vmatrix" => raw"""
    \begin{Bmatrix} 1 \\ 2 \\ 3 \\ 4 \end{Bmatrix} +
    \begin{Vmatrix} a & b \\ c & d \end{Vmatrix}""",
    "Delimiters with left and right, and a transpose" => raw"""
    \left( \begin{matrix} a \\ b \\ c \end{matrix} \right)^T""",
    "A matrix inside another one" => raw"""
    \begin{pmatrix}
        A & B \\
        C & \begin{pmatrix} 1 & 2 \\ 3 & 4 \end{pmatrix}
    \end{pmatrix}""",
    "aligned" => raw"""
    \begin{aligned}
        x + y &= 10 \\
        2x &= 4 + y
    \end{aligned}""",
    "Fractions inside" => raw"""
    \begin{pmatrix}
        \frac{1}{2} & \frac{\sqrt{3}}{2} \\
        -\frac{\sqrt{3}}{2} & \frac{1}{2}
    \end{pmatrix}""",
]

for (title, source) in cases
    pretty_terminal(
        PT.VStack(
            PT.Heading(title; bar = "▌"),
            PT.Code(source; language = "latex", margin = (; left = 2)),
            PT.Math(source; render, margin = (; left = 2, top = 1, bottom = 1)),
        ),
    )
end

# The same expressions inside a Markdown document: one in a sentence and one in a block.
pretty_terminal(
    PT.VStack(
        PT.Heading("In Markdown"; bar = "▌"),
        PT.MarkdownText(
            raw"""
            A rotation is $R = \begin{pmatrix} \cos\theta & -\sin\theta \\ \sin\theta & \cos\theta \end{pmatrix}$ inside a sentence.

            $$
            R = \begin{pmatrix} \cos\theta & -\sin\theta \\ \sin\theta & \cos\theta \end{pmatrix}
            $$
            """;
            math = (; render),
            margin = (; left = 2),
        ),
    ),
)
