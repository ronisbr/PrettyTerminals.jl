# Elements

```@meta
CurrentModule = PrettyTerminals
```

```@setup elements
using PrettyTerminals
import PrettyTerminals as PT
```

Every element has the same four parts: `content`, `layout`, `format`, and `style` (see
[The Element Model](@ref)). Each page of this section shows the parts of one element, its
built-in defaults, and rendered examples.

| Group | Element | Shows |
|:------|:--------|:------|
| Basic | [TextBlock](text_block.md) | Text, wrapped by default. |
| Basic | [Panel](panel.md) | Border with title and subtitle around one element. |
| Basic | [Rule](rule.md) | Horizontal line with an optional title. |
| Basic | [Heading](heading.md) | Title of a section, with a bar, an underline, or a rule. |
| Basic | [Image](image.md) | Picture drawn with the graphics of the terminal or with half blocks. |
| Basic | [Math](math.md) | Mathematical expression in LaTeX, as Unicode text or as a typeset image. |
| Basic | [Spacer](spacer.md) | Blank area sized by its layout. |
| Containers | [HStack](hstack.md) | Children side by side. |
| Containers | [VStack](vstack.md) | Children on top of each other. |
| Containers | [Grid](grid.md) | Children in rows and columns that share sizes. |
| Data | [Tree](tree.md) | Hierarchical data with guide lines. |
| Data | [List](list.md) | Items preceded by markers. |
| Data | [KeyValue](key_value.md) | Pairs with the keys aligned in a column. |
| Data | [Badge](badge.md) | One-line inline tag. |
| Data | [Table](table.md) | Tabular data, rendered by PrettyTables.jl. |
| Documents | [MarkdownText](markdown_text.md) | Markdown document. |
| Documents | [Code](code.md) | Source code with optional highlighting and line numbers. |
| Charts | [Bar](bar.md) | Horizontal bar chart. |
| Charts | [Gauge](gauge.md) | Ratio between 0 and 1. |
| Charts | [Sparkline](sparkline.md) | One-line trend of a series. |
| Logging and Progress | [LogRecord](log_record.md) | One log record. |
| Logging and Progress | [LogView](log_view.md) | Pane with the latest log records. |
| Logging and Progress | [ProgressLine](progress_line.md) | Progress of some work in one line. |

## Nesting

Since containers are elements, they nest freely, and sizes are resolved from the outside
in:

```@example elements
a = PT.Panel("A\nB\nC")
b = PT.Panel("b")

pretty_terminal(
    PT.Panel(
        PT.VStack(
            PT.Rule("Orbit"),
            PT.HStack(a, PT.VStack("x", b); gap = 2),
            PT.Grid(["a" "b"; "c" "d"]; gap = (; columns = 2));
            width = PT.Fill(),
        );
        title = "Nested",
        width = PT.Fixed(40),
    ),
)
```
