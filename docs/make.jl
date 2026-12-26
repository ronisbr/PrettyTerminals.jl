using Documenter
using PrettyTerminals

# The examples are rendered as they would be in a terminal with Unicode support and the 16
# basic colors, regardless of the machine that builds the documentation.
ENV["LANG"] = "en_US.UTF-8"
delete!(ENV, "LC_ALL")
delete!(ENV, "LC_CTYPE")
delete!(ENV, "NO_COLOR")
delete!(ENV, "COLORTERM")

# Local builds (`julia --project=docs docs/make.jl local`) have no links to the source,
# because those require the history and the remote of the repository.
is_local = "local" in ARGS

#! format: off

makedocs(
    modules = [PrettyTerminals],
    remotes = is_local ? nothing : Dict(),
    format = Documenter.HTML(
        prettyurls = !is_local,
        edit_link = "main",
        canonical = "https://ronisbr.github.io/PrettyTerminals.jl/stable/",
        ansicolor = true,
        repolink = "https://github.com/ronisbr/PrettyTerminals.jl",
        size_threshold_warn = 512 * 1024,
        size_threshold = 1024 * 1024,
    ),
    sitename = "Pretty Terminals",
    authors = "Ronan Arraes Jardim Chagas",
    # The library page lists the public API. Hence, we only check that the public names are
    # documented.
    checkdocs = :public,
    warnonly = [:missing_docs, :cross_references],
    pages = [
        "Home"                      => "index.md",
        "Quick Start"               => "man/quick_start.md",
        "Concepts"                  => Any[
            "The Element Model"     => "man/concepts.md",
            "Layout and Sizes"      => "man/layout.md",
            "Themes"                => "man/themes.md",
            "Printing"              => "man/printing.md",
        ],
        "Elements"                  => Any[
            "Overview"              => "man/elements/index.md",
            "Basic"                 => Any[
                "TextBlock"         => "man/elements/text_block.md",
                "Panel"             => "man/elements/panel.md",
                "Rule"              => "man/elements/rule.md",
                "Heading"           => "man/elements/heading.md",
                "Image"             => "man/elements/image.md",
                "Math"              => "man/elements/math.md",
                "Spacer"            => "man/elements/spacer.md",
            ],
            "Containers"            => Any[
                "HStack"            => "man/elements/hstack.md",
                "VStack"            => "man/elements/vstack.md",
                "Grid"              => "man/elements/grid.md",
            ],
            "Data"                  => Any[
                "Tree"              => "man/elements/tree.md",
                "List"              => "man/elements/list.md",
                "KeyValue"          => "man/elements/key_value.md",
                "Badge"             => "man/elements/badge.md",
                "Table"             => "man/elements/table.md",
            ],
            "Documents"             => Any[
                "MarkdownText"      => "man/elements/markdown_text.md",
                "Code"              => "man/elements/code.md",
            ],
            "Charts"                => Any[
                "Bar"               => "man/elements/bar.md",
                "Gauge"             => "man/elements/gauge.md",
                "Sparkline"         => "man/elements/sparkline.md",
            ],
            "Logging and Progress"  => Any[
                "LogRecord"         => "man/elements/log_record.md",
                "LogView"           => "man/elements/log_view.md",
                "ProgressLine"      => "man/elements/progress_line.md",
            ],
        ],
        "Live Output"               => "man/live.md",
        "Progress"                  => "man/progress.md",
        "Logging"                   => "man/logging.md",
        "Figures"                   => "man/figures.md",
        "Panes"                     => "man/panes.md",
        "Extending"                 => "man/extending.md",
        "Library"                   => "lib/library.md",
    ],
)

is_local || deploydocs(
    repo = "github.com/ronisbr/PrettyTerminals.jl.git",
    target = "build",
)

#! format: on
