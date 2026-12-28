# PrettyTerminals.jl — Design Document

| | |
|---|---|
| **Status** | Draft 0.2 — architecture decisions recorded, open decisions resolved (see §3 and §16) |
| **Date** | 2026-11-24 |
| **Scope** | Features, public API, internal architecture, and package conventions |

**How to read this document.** Every statement is tagged by its origin:

- **[D*n*]** — a decision taken by the package author (see [§3](#3-decision-record)). These are fixed inputs.
- **[P]** — a proposal derived from the decisions and from prior art. It is the suggested way to realize a decision, but it has not been confirmed.
- **[O*n*]** — a decision that was open in draft 0.1, with A/B/C options (see [§16](#16-open-decisions)). All of them were resolved on 2026-11-24; the chosen option of each one is recorded in §16.1 and as **[D25]**–**[D41]** in §3. Where the body of this document still says that something "is **[O*n*]**", read it with that resolution.

---

## 1. Purpose and scope

PrettyTerminals.jl shows information on the terminal in a modern, structured way: panels, rules, trees, lists, key-value blocks, tables, Markdown, code, bars, live regions, progress bars, and logs. It belongs to the PrettyTables.jl ecosystem and follows its conventions.

It covers much of what Term.jl offers, with a different architecture. The founding idea is:

> Every element is an object made of **content** and **layout** information, and every element is built from that information in the same way.

The decisions in §3 extend this to four orthogonal parts per element:

| Part | Answers | Example |
|---|---|---|
| `content` | *What* is shown | a string, child elements, a data table |
| `layout` | *Where* and *how big* (geometry only) | width, height, padding, margin, alignment, overflow |
| `format` | *Which shapes and characters* | border shape, tree guides, list markers |
| `style` | *Which colors and text attributes* | one `Face` per part |

### 1.1 Goals

1. One uniform model: any element can be sized, padded, aligned, nested, and themed by the same rules.
2. Late rendering: an element is a description; its size is resolved only when it is printed, against the real available width.
3. An API consistent with PrettyTables.jl (keywords, `nothing`-as-unset, `__` presets, `pretty_table`-like entry point).
4. First-class support for long-running simulations: live status, progress, and logs that coexist on screen.
5. Good perceived latency (time to first output), favoring it over absolute throughput.

### 1.2 Non-goals (for now)

- Full-screen TUI applications with focus, keyboard, and mouse handling (see **[O17]**).
- Other output back ends (HTML, LaTeX). The package targets terminals.
- Replacing PrettyTables.jl table rendering; tables are delegated to it **[D14]**.

---

## 2. Prior art

### 2.1 Libraries analyzed

| Library | Language | Core abstraction | Sizing / layout | Styling | Live |
|---|---|---|---|---|---|
| **Term.jl** | Julia | `AbstractRenderable` holding already-rendered `Segment`s plus a `Measure` | `width`/`height`/`fit` keywords; stacking with `*` and `/`; `Grid`; `Compositor` driven by a layout `Expr` | Markup tags in strings (`{red}…{/red}`), style strings (`"bold green"`) converted to ANSI | Live widgets, progress bars, logging, errors |
| **Rich** | Python | Console protocol: `__rich_console__` yields segments, `__rich_measure__` returns a `Measurement(min, max)` | Width negotiated by containers from min/max measurements | `Style` objects, markup, themes; central `Console` | `Live`, progress, status |
| **Spectre.Console** | .NET | `IRenderable` with `Measure(options, maxWidth)` and `Render(options, maxWidth)` returning `Segment`s | Two-phase measure then render | `Style`; `RenderOptions` carries terminal capabilities | Render hooks, timed refresh, overwrite in place under a render lock |
| **Lip Gloss v2** | Go | `Style` value type rendering a string to a string block | CSS-like box model on the style (padding, margin, border, width, align); `JoinHorizontal`, `JoinVertical`, `Place`; cell-based layer compositor | Chained setters, `Inherit`, `Unset*`; color downsampling at print time; light/dark selection | Via Bubble Tea |
| **Ratatui** | Rust | `Widget::render(area: Rect, buf: &mut Buffer)`; `StatefulWidget` keeps state outside the widget | Parent-owned constraints (`Length`, `Percentage`, `Ratio`, `Min`, `Max`, `Fill`) solved with Cassowary; `Flex` modes | `Style` on cells | Full-frame redraw with buffer diffing |
| **pterm** | Go | Preconfigured "printers" (`DefaultBox`, `DefaultTree`, …) with `With*` copies | Mostly fixed; printers are composed by printing | `Style`, `Theme` | `AreaPrinter`, spinner, progress bar, `MultiPrinter`; structured `Logger` |
| **Ink** | JavaScript | React components | Flexbox (Yoga) | Props | React re-render |
| **StyledStrings.jl** | Julia stdlib | `AnnotatedString` + `Face` | — | Semantic named faces, `styled"…"` markup, user `faces.toml` | — |
| **PrettyTables.jl v3** | Julia | `pretty_table(data; kwargs...)` | Text back end sizes columns | `Face`-based highlighters; backend-agnostic `TableFormat` / `TableStyle` / `LineStyle` whose fields default to `nothing` | — |

### 2.2 Lessons adopted

1. **Separate measuring from rendering** (Rich, Spectre.Console). A container asks children how narrow and how wide they *can* be, distributes width, then renders each child at an exact width. This is what makes auto-sizing work and it is the pipeline chosen in **[D4]**.
2. **Render late.** Term.jl renderables carry rendered segments and a measure from construction, so a size has to exist before the element knows where it will be placed; helpers such as `@nested_panels` exist to repair nested widths. PrettyTerminals elements are pure descriptions and are resolved at print time.
3. **Keep styled text structured until the last moment.** Term.jl converts markup to ANSI inside segments and must ignore escape codes when measuring. With `AnnotatedString` **[D5]**, text width is plain `textwidth` and ANSI is emitted only when writing to the IO.
4. **Carry terminal capabilities in a context object** (Spectre.Console `RenderOptions`), so elements can degrade (ASCII borders, fewer colors) without global state.
5. **Keep state out of widgets** (Ratatui `StatefulWidget`). Elements stay immutable; things that evolve live in separate state objects **[D22]**.
6. **Deterministic sizing.** Ratatui's constraint lists need a Cassowary solver and can yield approximate, non-deterministic results when constraints conflict. A small typed size set with a one-pass solver **[D7]** avoids that.
7. **`nothing` means "not set"** (PrettyTables v3.5 `TableFormat`/`TableStyle`; Lip Gloss `Unset*`/`Inherit`). Users override only what they care about; the rest falls through to the theme **[D12]**.
8. **Logs and live output must share the screen** (pterm, Rich, Spectre.Console). All writes to a live terminal go through one lock, and permanent output is printed above the live region **[D19]**.
9. **Structured log records** (pterm `Logger`): time, colored level, message, key-value arguments on guide lines, optional caller, automatic wrapping to a maximum width **[D18]**.

### 2.3 Deliberate differences from Term.jl

| Topic | Term.jl | PrettyTerminals.jl |
|---|---|---|
| Element model | Renderable = segments + measure | Element = content + layout + format + style |
| When size is fixed | At construction | At print time |
| Styling | Markup and style strings → ANSI | `Face` + `AnnotatedString` **[D5]** |
| Composition | Operators `*`, `/`, plus `Grid`, `Compositor` | Container elements only **[D8]** |
| Options | Flat keywords per renderable | Canonical objects + flat shortcuts **[D9]** |
| Theming | Style strings | `Theme` of `*Format` and `*Style` objects **[D12]** |
| Tables | Own implementation | PrettyTables.jl **[D14]** |

---

## 3. Decision record

| ID | Topic | Decision | Alternatives not chosen |
|---|---|---|---|
| D1 | Scope of `layout` | **Geometry only**: size, alignment, padding, margin. Borders and titles are drawn by wrapper elements (`Panel`). | Full box model with border on every element; minimal size + align only |
| D2 | Where style lives | **Separate `style` field** holding one `Face` per part. | Inside `layout`; inside `content` only |
| D3 | Type design | **`AbstractElement` + one concrete struct per element**, behavior by dispatch. | Single `Element{K}` struct; interface-only duck typing |
| D4 | Pipeline | **Measure → styled lines** (Rich / Spectre.Console model). | Arrange → 2D cell buffer; string blocks |
| D5 | Style foundation | **StyledStrings.jl** (`Face`, `AnnotatedString`, `styled"…"` as the markup). | Own `Style` type; Crayons.jl |
| D6 | Element-specific options | **Separate `format` field** (`PanelFormat`, `TreeFormat`, …). | Plain struct fields; merged into `style` |
| D7 | Sizing | **Small typed size set**: `Fixed(n)`, `Fit()`, `Fill(weight)`, `Fraction(r)`, plus min/max. | Numbers and symbols; parent-owned constraints; flexbox |
| D8 | Composition | **Container elements only**: `HStack`, `VStack`, `Grid`. | Operators only; containers + operator sugar |
| D9 | Constructors | **Canonical objects + flat keyword shortcuts**; giving both for the same field is an error. | Objects only; modifier functions |
| D10 | Presets | **Symbols for enumerations, `__` constants for preset objects.** | Symbols everywhere; constants everywhere; singleton types |
| D11 | Output API | **`show` + a `pretty_table`-like function.** | `show` only; console object |
| D12 | Theming | **`Theme` struct** bundling default formats and styles, applied with `with_theme`. | Semantic faces only; faces + theme split; no theming |
| D13 | Live output | **Static + live in the core package.** | Companion package; static only |
| D14 | Tables | **Hard dependency on PrettyTables.jl**, `Table` element. | Package extension; generic `show` embedding only |
| D15 | Julia compat | **Latest stable release only.** | 1.11+; 1.10 LTS+ |
| D16 | v1 elements | Baseline + **Tree, List, KeyValue, Badge, Markdown, Code, static bars/gauges**, plus a **log element for simulation output** (pterm-like). | — |
| D17 | Log source | **`PrettyLogger <: AbstractLogger` + public `LogRecord` element.** | Logger only; own API |
| D18 | Log format | **pterm-style tree** by default; others as `log_format__*` presets. | Inline `key=value`; aligned columns |
| D19 | Logs vs live | **Both**: stream above a pinned live region (default) and a `LogView` pane element. | Scrollback only; pane only |
| D20 | Live session | **Handle API + do-block wrapper.** | do-block only; handles only |
| D21 | Function name | **`pretty_terminal`**. | `pretty_print`, `render`, `tprint` |
| D22 | Mutability | **Immutable elements, mutable live state.** | Mutable elements; lazy content |
| D23 | Overflow | **`overflow` field in `Layout`** (`:wrap`, `:crop`, `:ellipsis`) with per-element defaults. | Always wrap; always crop |
| D24 | Progress | **Own API + ProgressLogging.jl records.** | Own API only; ProgressLogging only |
| D25 | Composition of live states (was O1) | **View function**: the region re-evaluates a function that returns a fresh immutable element tree each frame (`set_view!`, which is `update!` since D192). Nothing appears in a region unless its view places it. | Slots; reference elements |
| D26 | Live refresh driver (was O2) | **Both**: caller-driven and throttled by default, optional background task (`auto_refresh`). | Calls only; timer only |
| D27 | Raw `print` during a live session (was O3) | **Opt-in capture** by keyword (`capture_output = true`); not handled by default. | Always captured; never handled |
| D28 | Simulation time in log records (was O4) | **Both**: `time_source` callback on the logger, overridden per record by the reserved key `_time`. | Reserved key only; callback only |
| D29 | Export policy (was O5) | **Export only `pretty_terminal`**; everything else is `public` and used as `import PrettyTerminals as PT`. | Export everything; export verbs and core types |
| D30 | Field typing of elements (was O6) | **Abstract/`Any` fields with `@nospecialize`**, lowest latency. | Type parameters; parameters where measured |
| D31 | Content that is neither string nor element (was O7) | **`element(x)` conversion hook** that types can extend; error otherwise. | Error; automatic `text/plain` capture |
| D32 | Home of the text primitives (was O8) | **Internal** to PrettyTerminals (`src/text/`). | StringManipulation.jl; new package |
| D33 | Input model of `Tree` (was O9) | **Own `TreeNode(label, children)`**. | AbstractTrees.jl; nested containers |
| D34 | Unicode → ASCII fallback (was O10) | **Automatic, through the ASCII counterpart preset** declared by each format. | Per symbol; only on user request |
| D35 | Shorthand for `padding` / `margin` (was O11) | **Named tuple only**: `(; top, right, bottom, left)`, missing sides are 0. | CSS order; `n` and `(v, h)` |
| D36 | Dependency on ProgressLogging.jl (was O12) | **Package extension** (weak dependency). | Hard dependency; structural recognition |
| D37 | Two-argument `show` and `print` (was O13) | **`show` gives a compact summary; `print` renders.** | Both render; both compact |
| D38 | Default colors (was O14) | **Literal `Face` values now**; adopt palettes when the StyledStrings rework is released. | Literal only; semantic faces |
| D39 | Space between a `Panel` border and its child (was O15) | **`PanelFormat` field `inner_padding`**, defaulted by the theme; `layout.padding` stays outside the border. | Child margin/padding; panel `layout.padding` |
| D40 | Extension protocol (was O16) | **Two layers**: `measure_content`/`render_content` + generic `measure`/`render`. | One layer and helper; other names |
| D41 | Interactive input (was O17) | **Out of scope permanently.** | Companion package; core |
| D42 | Progress state with no live region | **Shown by itself**: the package starts a region of its own, in which such states are stacked and removed when finished. Inside a user region, **[D25]** applies unchanged. | Never shown by itself; opt-in keyword |
| D43 | Keywords of `Table` | **All forwarded to PrettyTables.jl**, except `layout`, `format`, `style`; geometry only through `layout`. | Flat layout keywords except `alignment`; separate `options` bag |
| D44 | Keywords of `LogRecord` | **Pairs are a positional argument only**; keywords are the usual flat layout/format keywords plus `time` and `source`. | Keywords as pairs; underscore-prefixed reserved names |
| D45 | Default stream of `PrettyLogger` | **`stdout`**, the same stream as the live regions. | `stderr`; `stderr` that follows an active region |
| D46 | Setter of the global default theme | **`set_default_theme!`**, with getter `default_theme`. | `default_theme!`; `set_theme!` |
| D47 | Numeric times in log records | **`LogFormat` field `time_unit`, default `"s"`**, appended to numeric times. | Field with empty default; no field |
| D48 | Color depth | *Superseded by D196: the depth is not recorded anymore.* **Recorded in the context; escape sequences are emitted by StyledStrings.jl**, so RGB faces are not reduced by the package. | Own emitter with downsampling; boolean color only |
| D49 | Default size of `Spacer` | **Empty unless sized** by its layout. | Fill width and one line; one cell |
| D50 | Table continuation marks without Unicode | **Replaced after rendering** (`⋯` → `~`, `⋮` → `:`). | Left as printed by PrettyTables.jl |
| D51 | Repository location | **`github.com/ronisbr/PrettyTerminals.jl`**. | — |
| D52 | Default palette | **Subtle**: gray shapes, bold titles and keys, a few accents from the 16 basic colors, colored log levels. | Monochrome; colorful |
| D53 | Default `Panel` shape | **Rounded border, title left, subtitle right, one column of inner padding on each side.** | Square border; centered titles |
| D54 | Default `Rule` shape | **Thin line, title on the left.** | Thin and centered; thick and centered |
| D55 | Default `Tree` indent | **2 columns.** | 4 columns; 3 columns |
| D56 | Default `KeyValue` shape | **Separator `:` after the key, keys left-aligned.** | Right-aligned keys; no separator |
| D57 | Default `List` marker | **Bullet `•`** at every level (`*` without Unicode). | Dash; one bullet per level |
| D58 | Default `Badge` look | **Inverse video, no caps**; `badge_format__brackets` for output without colors. | Brackets; inverse with automatic fallback |
| D59 | Default gauge and progress characters | **Thick line** (`━`, `╺━`). | Blocks; bracketed |
| D60 | Default progress columns | **spinner, description, bar, percentage, elapsed, ETA.** | Minimal; with count |
| D61 | Live timing defaults | **`min_interval = 0.1` s, `refresh_rate = 10` Hz.** | 0.05 s and 20 Hz; 0.25 s and 4 Hz |
| D62 | Log pane defaults | **`LogView` height of 8 lines, `LogBuffer` capacity of 1000 records.** | 10 lines and 100 records; no default height |
| D63 | Default log record line | **Time as `HH:MM:SS.sss`, level, message; source hidden.** | Without milliseconds; with source |
| D64 | Defaults of `Code` | **No line numbers, tab width 4, long lines cut with a mark.** | Numbered; wrapped |
| D65 | Level-1 Markdown heading | **Plain bold text**; a rule only when `heading_line` is set. | Thick rule; text with underline |
| D66 | Layout-default hooks | **`default_width`, `default_height`, `default_overflow`.** | Single `default_layout`; `layout_` prefix |
| D67 | Getter of logger-driven bars | **`progress_bars(logger)`.** | Field access; `active_progress` |
| D68 | Defaults of `Bar` | **Longest bar of 30 cells when no width is given; full blocks with a fractional end; values shown.** | 20 cells; fill the width |
| D69 | Defaults of `Gauge` | **Fills the width; percentage shown.** | 20 cells; no percentage |
| D70 | Default `Sparkline` characters | **Eight block heights `▁▂▃▄▅▆▇█`** (`_.-=*#` without Unicode). | Four blocks; dots |
| D71 | Default spinner | **Ten braille frames at 0.1 s each, done mark `✔`** (`\|/-\\` and `*` without Unicode). | Line; arc |
| D72 | Gap of a layout | **Named tuple `(; rows, columns)`**, missing keys are 0; an integer sets both. | `(lines, columns)` tuple; `(columns, lines)` tuple |
| D73 | Default cross alignment of the stacks | **Top in `HStack`, left in `VStack`; no divider.** | Middle and center; stretch |
| D74 | ASCII guides of trees and logs | **`+` branch, `` ` `` last child, `\|` vertical.** | `\|` and `\\`; dashes only |
| D75 | Unicode when no locale variable is set | **Assumed**, except on the Linux virtual console. | Assume ASCII; Unicode only on terminals |
| D76 | Markdown block quote and code block | **Quote with a `>` marker; code block as `Code` inside a `Panel` titled with the language.** | Thick bar and panel; thin bar and indented code |
| D77 | Markdown links | **Text followed by the address in parentheses.** | Text only; terminal hyperlink |
| D78 | Labels of the standard log levels | **`Debug`, `Info`, `Warning`, `Error`**, in a column of 7 cells. | Upper-case short labels; one letter |
| D79 | Live frame taller than the terminal | **Top kept; last visible line is a marker with the number of hidden lines.** | Plain marker; keep the bottom |
| D80 | Name of the progress snapshot element | **`ProgressLine`.** | `ProgressView`; `Progress` |
| D81 | Starting a progress state | **`start!`**, besides the `next!` and `finish!` of §10.1. | Start on creation; additional do-block |
| D82 | Construction of a `Theme` | **Keywords only**, each named after the type of its value in snake case; third-party types need no registration. | Keywords and positional objects; positional only |
| D83 | Hook for the built-in default of a format or style type | **`default_element_theme(T)`**; `default_theme()` remains the getter of the global default theme. | `default_object_theme`; `theme_default` |
| D84 | Hook for the ASCII counterpart of a format type | **`ascii_element_theme(T)`**, paired with **[D83]**. | `ascii_preset`; `ascii_fallback` |
| D85 | Format and style with the theme applied | **`themed_format(el, ctx)` and `themed_style(el, ctx)`.** | `resolve_format` and `resolve_style`; single `resolve_theme` |
| D86 | Names of the element types | **`TextBlock`, `Panel`, `Rule`, `Spacer`, `HStack`, `VStack`, `Grid`, `Tree`, `List`, `KeyValue`, `Badge`, `Table`, `MarkdownText`, `Code`, `Bar`, `Gauge`, `Sparkline`, `LogRecord`, `LogView`, `ProgressLine`.** | `Text` and `Markdown`; other names |
| D87 | Names of the other public types and verbs | *Superseded in part by D192:* `set_view!` was removed. **`LiveRegion`, `LogBuffer`, `PrettyLogger`, `ProgressBar`, `Spinner`, `TreeNode`, `Theme`, `Layout`, `Insets`, `RenderContext`, `RenderedBlock`, `Measurement`; `live`, `start_live`, `stop!`, `update!`, `set_view!`, `redraw!`, `progress`, `next!`, `finish!`, `start!`, `element`, `measure`, `render`, `measure_content`, `render_content`, `with_theme`.** | `refresh!` instead of `redraw!`; other names |
| D88 | Names of the format fields | **As implemented** (for example `divider`, `cross_alignment`, `guides`, `indent`, `marker`, `left_cap`, `right_cap`, `filled`, `track`, `track_start`, `levels`, `heading_line`, `quote_bar`, `spinner_frames`, `done_mark`, `arrangement`, `time_unit`). | `quote_marker`; other names |
| D89 | Names of the preset constants | *Superseded in part by D191:* the presets that set one symbol were removed. **As implemented**, including `panel_format__borderless` and `badge_format__plain`. | `panel_format__none`; other names |
| D90 | Nested numbered lists | **Hierarchical numbers** that carry the number of the parent item (`2.1.`). | Restart at 1; nested lists always bulleted |
| D91 | Text of plain values | **Compact `print`**: strings without quotes, symbols without colon, shortened floats. | Compact `show`; full-precision `print` |
| D92 | Syntax highlighting in `Code` | *Extended by D199.* **Only when `language` is `"julia"`.** | Julia unless told otherwise; separate switch |
| D93 | Times and percentages in a progress line | **`MM:SS` (`H:MM:SS` from one hour), remaining time prefixed by `ETA`, percentage rounded down.** | Unit style; joined elapsed and remaining |
| D94 | Pairs in the inline and columns log arrangements | **`(key: value, …)` after the message; source as `@ Module file:line`; source column of 24 cells.** | `key=value`; logfmt |
| D95 | Order of records in `LogView` | **Oldest to newest from the top**; blank lines below when there are few. | From the bottom; newest first |
| D96 | Streams captured by `capture_output` | **`stdout` and `stderr`.** | `stdout` only; selectable |
| D97 | Bars driven by ProgressLogging records | **Like any other bar**: default columns and the final line stays. | Vanish without ETA; stay without ETA |
| D98 | When a stream is interactive | **Terminal, `TERM` not `dumb`, `CI` not set.** | Without the `CI` test; any terminal |
| D99 | Padding at the end of lines | **Stripped unless styled.** | Kept; stripped only outside terminals |
| D100 | Compact `show` of an element | **Type name with a nested summary of the content.** | Type and options; type only |
| D101 | Color environment variables | **`NO_COLOR` disables colors unless the stream asks for them explicitly.** | None; also `FORCE_COLOR` |
| D102 | ASCII shapes of bars, gauges, sparklines, spinner, and bullets | **`#` over `-`, `_.-=*#`, `\|/-\\`, done mark `*`, bullet `*`.** | `=` with `>` head; dashes for bullets |
| D103 | Panel title wider than the content | **The panel widens when it fits its content; otherwise the title is cut with a mark.** | Content decides; drop the title |
| D104 | Element wider than the available width | **Capped** to the available width; the overflow rule applies. | Honored; honored at top level |
| D105 | Leniency of the sizes | **`Fill()` is `Fill(1)`; `Fraction` accepts real numbers and converts them to rationals.** | Strict; `Fill()` only |
| D106 | Other Markdown constructs | **Level 2 bold and underlined, level 3 and deeper bold, admonitions as panels, tables through `Table`.** | Marked headings; light admonitions |
| D107 | Natural sizes | **`Gauge` with `Fit()` has a 20-cell bar; a `Table` may shrink to 12 columns in a row; a progress bar keeps at least 4 cells.** | Tables never squeezed; smaller gauge |
| D108 | Geometry of the logging and progress elements | **`LogRecord` fits its text and wraps; `LogView` and `ProgressLine` fill the width; multi-line values are indented under their key.** | Cut instead of wrap; values beside keys |
| D109 | Project infrastructure | **CI on Linux, macOS, and Windows with the latest stable Julia plus a documentation job; compat `julia = "1.13"`, `PrettyTables = "3.5"`, `PrecompileTools = "1"`, `ProgressLogging = "0.1"`, standard libraries `"1"`.** | Linux only; add pre-release |
| D110 | Names of the style fields | **As implemented** (for example `border`, `title`, `guide`, `label`, `marker`, `item`, `key`, `separator`, `value`, `filled`, `track`, `h1`, `h2`, `h3`, `quote_bar`, `quote_text`, `debug`, `info`, `warn`, `error`). | `heading1`…`heading3`; other names |
| D111 | Structure of the documentation | **One page per element** in the Elements section, each with its four parts, built-in defaults, and examples; besides Home, Quick Start, Concepts, Live Output, Progress, Logging, Extending, and Library. | Grouped element pages; mirror of the PrettyTables.jl site |
| D112 | Reference tests | **One text file per case in `test/references/`**, rewritten when the tests run with `PRETTY_TERMINALS_UPDATE_REFERENCES=true`. | Inline strings; ReferenceTests.jl |
| D113 | License | **MIT**, in `LICENSE.txt`, from the template of PrettyTables.jl. | — |
| D114 | Source layout of the elements | **Strictly one file per element**; code shared by the two stacks in `stack_common.jl`. | Related elements grouped; stacks kept together |
| D115 | Names of the workload and test files | **`src/precompile.jl`, and test files grouped by subject**, following the author's Julia style guide and PrettyTables.jl. | `precompilation.jl` and one test file per source file; mixed |
| D116 | Agent instructions | **Conventions checked against the `AGENTS.md` of PrettyTables.jl, and an `AGENTS.md` written for this repository.** | Check only; neither |
| D117 | Width of the boxes in Markdown | **`MarkdownTextFormat` has `code_width` and `admonition_width`, each a size (`Fit()` by default; `Fill()` takes the width of the document, also inside lists and quotes).** | `code_min_width` in columns; both a size and a minimum; one field shared by code blocks and admonitions; code blocks only |
| D118 | Language of the code blocks in Markdown | **`MarkdownTextFormat` has `code_language`: `:top` (default, title of the panel), `:bottom` (subtitle of the panel), or `:none` (hidden).** | Language always in the top border |
| D119 | Default title of the code blocks in Markdown | **`MarkdownTextFormat` has `code_title`, a fixed text (empty by default) shown as the title of every code block when the top border is free, that is, with `code_language` equal to `:bottom` or `:none`; it is ignored with `:top`.** | Text with a counter marker `{n}`; text or function; shown only with `:bottom`; title always shown and the language moved to the bottom |
| D120 | Default look of the Markdown headings | *Superseded by D197.* **A line under the heading, as wide as its text: double for level 1 and single for level 2; deeper levels are bold text. Without Unicode the lines use `=` and `-`. Faces: level 1 bold blue, level 2 bold, level 3 and deeper bold gray.** This replaces the plain bold level-1 heading chosen earlier; `heading_line` still turns level 1 into a rule. | Full-width rules; visible `#` markers; block glyph markers; one color per level; the previous faces |
| D121 | Fields of the heading underlines | **One field `heading_underlines` in `MarkdownTextFormat`, a tuple with one line per level (default `(:double, :single)`); levels beyond its length have no line.** | `h1_underline` and `h2_underline`; replacing `heading_line` by `h1_line` and `h2_line` |
| D122 | Settings of the Markdown blocks | **Redesign of `MarkdownTextFormat`: one field per kind of block, holding a named tuple with the keywords of the standalone element (`code`, `code_panel`, `admonition`, `bullet_list`, `numbered_list`, `table`, `block_quote`, `rule`).** This replaces `code_width` and `admonition_width` of D117. `block_quote` takes layout keywords, because quotes have no standalone element; its name is not `quote` because that is a reserved word. | A type with a layout and a theme per block; a type with layout, format, and style per element; a builder function per block |
| D123 | Title of the Markdown code blocks | **`code_title` of D119 is removed; a `title` in `code_panel` sets it and has precedence over the language, also with `code_language = :top`.** | Keep `code_title` |
| D124 | Fields of the Markdown lists | **`bullet_list` and `numbered_list`, one per kind.** | One field `list`, with the marker always taken from the source |
| D125 | Combination of the block keywords | **Named tuples are merged keyword by keyword: element over theme over package defaults.** This is an exception to the rule that the value of the element replaces the one of the theme. | Replace the whole named tuple |
| D126 | Code without a border | **Code blocks are always a `Panel`; `border = :none` removes the border, and the new field `background` of `PanelStyle` is a face applied beneath the whole panel, border and inner padding included.** | A switch that shows the bare `Code` |
| D127 | Headings | **A standalone element `Heading` with `HeadingFormat` (`bar`, `underline`, `rule`) and `HeadingStyle` (`text`, `bar`, `line`). `MarkdownTextFormat` has one field `headings`, a tuple with the keywords of the `Heading` of each level, merged level by level; levels beyond its length use its last entry.** This replaces `heading_line`, `heading_underlines` (D121), and the faces `h1`, `h2`, `h3` of `MarkdownTextStyle`. | A plain settings type `MarkdownHeading`; a third tuple field `heading_bars` |
| D128 | Bar of the headings | **A text to the left of every line of the heading; the suggested look gets lighter with the level (`█`, `▌`, `▎`). Without Unicode, a full block becomes `#` and any other bar that is not ASCII becomes `|`.** | The same bar for every level; one bar per level |
| D129 | Default look of the Markdown headings with bars available | *Superseded by D197.* **Unchanged from D120: underlines by default; bars are opt-in.** | Bars by default |
| D130 | Width of a bar shown by itself | **Compact in both states: the final line of a bar keeps the natural width that it has while running, instead of filling the terminal.** Inside a view sized by the user, the bar still fills the width it is given. | Full width in both states; full width up to 80 columns |
| D131 | Heading as a filled band | **`HeadingStyle.background`, a face applied beneath the whole heading up to the width of the element, and `HeadingFormat.inner_padding`, space that belongs to the heading and is covered by the background. They are the same two names that `Panel` has (D126). With `width = Fill()` the heading is a band that crosses the available space.** | Only `background`, with a blank bar for the left space; a field `heading_panels` in `MarkdownTextFormat` that wraps each heading in a borderless panel |
| D132 | Element for images | **A standalone element `Image` whose content is the bytes of a file or a matrix of pixels, with an alternative text `alt`. It is drawn by one of several renderers chosen for each output: `:kitty` (image sent once, then one placeholder character per cell), `:iterm2` (one sequence over reserved blank cells), `:blocks` (half blocks `▀` with a foreground and a background color, two pixels per cell), and `:none` (the alternative text). Strings, files, logs, and live regions never receive a pixel protocol: they use half blocks if colors are enabled and the alternative text otherwise.** | — |
| D133 | Decoding of images | **No new dependency. kitty and iTerm2 receive the bytes of the file as they are; only the size is read from the header. The half blocks and the matrices of colors need decoded pixels, which are provided by a package extension when the user loads an image package (`FileIO` with `ImageIO`).** Without it, a terminal with no image protocol shows the alternative text. | Hard dependency on FileIO and ImageIO; a built-in PNG reader only |
| D134 | Renderers of the first version | **kitty, iTerm2, and half blocks. With the automatic choice: kitty, Ghostty, and rex (built with the library of Ghostty) use `:kitty`; iTerm2, WezTerm, and VS Code use `:iterm2`; any other output with colors uses `:blocks`; otherwise `:none`.** Sixel is left for later, as an opt-in, because it cannot be detected from the environment. | All four at once; half blocks only |
| D135 | Images in Markdown | **A paragraph that holds only an image becomes an `Image` block, configured by a format field `image` with the keywords of the element (D122). An image inside a sentence stays as its alternative text, and URLs are never downloaded. Relative paths are resolved against the keyword `image_root` of `MarkdownText`, or against the current directory without it.** | A constructor from a file that remembers its directory; both |
| D136 | Image that cannot be shown | **One line with the alternative text, `[image: <alt>]`, or `[image: <file name>]` without `alt`. This also applies to a file that is missing or cannot be decoded; no error is thrown.** | A box with the size of the image; an error for a missing file |
| D137 | Name of the way of drawing images | **`graphics` everywhere: the keyword of `pretty_terminal` and of `RenderContext`, the field of the context, and the field of `ImageFormat`. Its values are `:kitty`, `:iterm2`, `:blocks`, and `:none`, plus `:auto` (the default) in the format. An image that asks for `:kitty` or `:iterm2` gets them only if the context also draws with a protocol of the terminal; otherwise, it uses `:blocks`.** | `graphics` for the output and `protocol` for the image; `image_protocol` for both |
| D138 | Default size of an image | **The natural size, reduced to the available width and never enlarged. A cell is assumed to have 8 × 16 pixels. With a width, the image is scaled to it; the height follows from the proportions, and a height in the layout is an upper limit.** | Always the available width; natural size up to 60 columns |
| D139 | Pixels without an image package | **`Image` accepts a matrix of integers, each a pixel given as `0xRRGGBB`, with the first row at the top. Its natural size is one column for each column of pixels and one line for each two rows, which is one pixel for each half block. Matrices of colors, with transparency, are accepted by the extension for ColorTypes.** | Pixels only as matrices of colors, with the extension |
| D140 | Mathematical expressions | **Two ways of showing a LaTeX expression. As Unicode text that needs no vertical arrangement: symbols become their characters, subscripts and superscripts use the Unicode ones when they exist, and fractions are written with `/`. As a typeset image, shown with `Image`, only with the kitty and iTerm2 graphics; half blocks are never used, because their resolution is too low. Without Unicode support, the source is shown.** | The source only; Unicode text in several lines, with stacked fractions |
| D141 | Engine of the typeset images | **MathTeXEngine.jl with FreeTypeAbstraction.jl, as a package extension loaded with both. It covers the usual mathematics, but not environments such as `align` or `pmatrix`; an expression that it does not support, or an image wider than the available width, is shown as Unicode text.** | An installed LaTeX (`latex` and `dvipng`); both |
| D142 | Dollar syntax in Markdown | **In a document given as a string, `$...$` is an expression inside a sentence and `$$...$$`, at the beginning of a line, is an expression in a block. They are converted to the syntax of the parser before parsing. A dollar sign followed by a space or by a digit, without a pair in the same line, or written as `\$`, is a plain character. Code is not changed.** | Only the blocks; only the syntax of the parser |
| D143 | Element for the expressions | **A standalone element `Math` with `MathFormat` (`render`) and `MathStyle` (`text`). In Markdown, an expression in a block is a `Math` configured by the format field `math` (D122); an expression inside a sentence is always Unicode text, with the face `code`.** | Support only inside Markdown |
| D144 | How an expression is shown | **The format field `render`: `:auto` (the default) and `:image` use the image if possible and the Unicode text otherwise, `:unicode` always uses the text, and `:source` shows the LaTeX source.** Loading the engine is what enables the images. | Default `:unicode`, with the images on request; default `:source` |
| D145 | Image as a region | **`Image` is a region in which a picture is drawn. The layout sets the size of the region, and its fields `alignment` and `vertical_alignment` place the picture in it. The format field `fit` sets the size of the picture: `:contain` (the default) makes it as large as the region allows, keeping its proportions; `:natural` keeps its own size, reduced only if it does not fit; `:stretch` fills the region without keeping the proportions.** This refines D138: the region with the width `Fit()` has the natural size of the picture. | `fit` with the default `:natural`; `fit` plus a number `scale` |
| D146 | Border of an image | **A format field `border` in `ImageFormat`, with the shapes of `Panel` and the default `:none`, and a face `ImageStyle.border`. The border is around the region.** | Wrapping the image in a `Panel`, with a field `image_panel` in Markdown |
| D147 | Caption of an image | **A keyword `caption` of `Image`, with the face `ImageStyle.caption`. With a border, it is embedded in the bottom border, like the subtitle of a panel; without one, it is a line under the picture, centered on it. In Markdown, it is the title in quotes after the path, `![Alt](path "Caption")`, as in iA Writer.** The content blocks of iA Writer (a line with only a path) are not supported. | The keyword `legend`; always a line under the picture; content blocks |
| D148 | Bar of the block quotes | **A vertical line, `│`, to the left of every line of a quote. Without Unicode, it is `>`.** | `>` in every output |
| D149 | Engine of the typeset images (replaces D141) | **MathJax, run by a wrapper of the package itself: the Node binary of NodeJS_22_jll, the official packages of MathJax as lazy artifacts, and the rasterizer of resvg_jll. It is a package extension loaded with NodeJS_22_jll and resvg_jll, and MathJax is downloaded on the first use. It supports the mathematics of LaTeX and of `amsmath`, including matrices.** MathTeXEngine.jl was removed because it has no environments. | KaTeX (it only writes HTML, which needs a browser to become an image); MathJaxRenderer.jl (unmaintained); Tectonic; a LaTeX installed on the system; a hard dependency |
| D150 | Cache of the typeset images | **A scratch space of the package (Scratch.jl). Each image is a file named by a checksum of the expression, of its color, of the size of the image, and of the engine with its version. An expression is typeset only if its file is not there; one that is not valid is stored as an empty file. `clear_math_cache!` removes the images.** | A directory that lasts only for the session |
| D151 | Message while typesetting | **One `@info` record, `Typesetting N equations...`, before the engine is called. The expressions of what is being shown are collected and typeset together; nothing is logged when every image is in the cache.** | A temporary line on the terminal; both |
| D152 | Matrices and environments as Unicode text (refines D140) | **The environments are arranged in rows and columns, and the text beside them is in their middle line. Their delimiters, and those written with `\left` and `\right`, are drawn as tall as the content with the bracket pieces of Unicode (`⎛⎜⎝`, `⎡⎢⎣`, `⎧⎨⎩`, `│`, `║`). The columns are centered in the matrices, follow the specification in `array`, start at the left in `cases`, and are aligned at each `&` in the other environments. An expression with several lines is cut, not wrapped. Inside a sentence, an expression has one line: the rows are separated by `;` and the cells by `,`, between the plain delimiters.** Fractions, roots, and sums are still written in one line. | Box-drawing lines for every delimiter; the style of the Julia matrices inside a sentence; taking the matrix out of the sentence |
| D153 | Figures in the terminal | **A display of the Julia display stack, in the package itself, that draws with `Image` every value that can be shown as a PNG image. The plotting packages, such as Makie.jl and Plots.jl, send their figures to a display that accepts images before they open a window; hence, no extension is needed. It is turned on and off by `display_figures!(enable = true; kwargs...)`, whose keywords are those of `Image` and are applied to every figure; without them, a figure has its natural size, reduced to the width of the terminal. In a terminal without the graphics of kitty or of iTerm2, the display accepts nothing, and the figures are shown as usual.** | An extension only for Makie.jl; the names `terminal_display!` and `makie_default_display!`; always the width of the terminal; half blocks in the terminals without graphics |
| D154 | Debugging mode of the figures | **Keyword `mode` of `display_figures!`: `:plain` (default) for the picture alone, `:debug` for the picture in a box with debugging information under it.** A keyword with a symbol leaves room for other modes. *Rejected:* a Boolean keyword `details`; a separate function `debug_figures!`. |
| D155 | Box of the debugging mode | **One box: the picture, a line that joins the sides of the border (`├──┤`), and the information.** The border, its faces, and the title (the name of the type of the figure) are those of the `Panel`s of the theme; the box is as wide as the picture, or as the information if this is wider and fits. It is a private element (`_FigureBox` in `src/display.jl`). *Rejected:* a border only around the picture with the text under it; two boxes. |
| D156 | Information of the debugging mode | **For every value: type, size of the image in pixels and bytes, time to render. For the figures of Makie.jl: backend and versions, size and layout of the figure, image with `px_per_unit` (computed from the image), time to render, the full tree of the blocks (position in the layout, type, title, limits) with their plots, and the number of atomic plots.** *Rejected:* summary only; summary with one line per block. |
| D157 | Makie information | **Extension `PrettyTerminalsMakieExt` (`ext/PrettyTerminalsMakieExt.jl`), loaded with Makie.jl, any backend. It adds a method to the private function `_figure_details`; if it throws, e.g. after a change in the internals of Makie.jl, the general information is shown with a note.** Values of other packages show the general information. Makie.jl (without a backend) belongs to the test target. *Rejected:* a public hook `figure_details`; no extension. |
| D158 | Output in a separate region of a multiplexer | *Superseded in part by D204:* `anchor` and `side` are one keyword. **Type `Pane` (`src/pane.jl`), a state object that is unique by its name: `Pane("figures"; side, ratio, update, pager)` returns the pane with that name, creating it only the first time, which is how an open pane is reused. `pretty_terminal(pane, el)` shows an element in it; `close`, `isopen`, and `displaysize` are defined.** The word "pane" is used because `Panel` is the bordered element. The pane is opened at the first output, opened again if it was closed, and a pane left open by another session of Julia is found by its label. *Rejected:* a keyword `pane` of `pretty_terminal` with the options set by another function; both. |
| D159 | Multiplexer of the panes | **rex, behind a private backend type (`_PaneBackend`) so that other multiplexers can be added.** A pane is a block created by `rex split` that runs `cat` on a named pipe opened for reading and writing; the package writes the rendered output to the pipe. The size comes from `rex block call size`. Windows is not supported. |
| D160 | Updating a pane | **Keyword `update`: `:replace` (default) clears the pane, its scrollback, and its images before the output; `:append` keeps the content.** *Rejected:* appending by default; replacing always. |
| D161 | Content taller than a pane | **Keyword `pager` (default `false`): the block runs `less -R` on a file, so that the content starts at its top and is scrolled with the keys of the pager; new content makes the pager start again.** A pane with a pager draws the images with half blocks, since the pager does not pass the graphics of the terminal. *Rejected:* showing the top and cutting the rest; printing everything. |
| D162 | Defaults of a pane | *Superseded in part by D200, D204, and D206:* `:auto` takes the right of a side-by-side split. **`side = :auto`, `ratio = 40`; the focus always stays in the current terminal.** `:auto` is the best fit: the longer dimension of the current terminal, in pixels, is divided, and the new pane takes the left of a side-by-side split and the top of a stacked one, as the author asked. It is computed by the package from the size of the block, because the action of rex (`pane.split.auto`) is performed by the application, cannot run a command, takes the focus, and needs its remote control to be enabled. The first default was `:right`; the author asked for the best fit. *Rejected:* 50 %; below. |
| D163 | Outside a multiplexer | **What is sent to a pane is printed in the current terminal, without a warning; `display_docs!` and the `pane` of `display_figures!` have no effect.** *Rejected:* a warning; an error. |
| D164 | Figures and documentation in panes | **Keyword `pane` (a name or a `Pane`) of `display_figures!`, and the new function `display_docs!(enable = true; pane = "docs")`, which adds a display for `Markdown.MD` values; hence, the help mode of the REPL (`?sin`) is shown in the pane.** A figure fills the pane unless a width, a height, or a layout is given. The pane of the documentation is created with a pager if no pane has the name yet. *Changed by D173:* the default of `pane` is `nothing`. *Rejected:* explicit calls only; a macro `@docs`. |
| D165 | TerminalPager.jl in the panes | **Extension `PrettyTerminalsTerminalPagerExt`: if TerminalPager.jl is loaded when a pane with `pager = true` is opened, the pager is TerminalPager.jl and not `less`, automatically.** It runs in another process of Julia started in the pane, with the load path and the depots of the session, in a loop that opens the pager again when it quits. TerminalPager.jl belongs to the test target. *Rejected:* an explicit selection with `pager = :less` or `pager = :terminal_pager`. |
| D166 | Look of the documentation in a pane | **Keyword `theme::Theme` of `display_docs!`, which is the only way of changing the look; default `theme__modern`.** *Superseded in part by D169:* the default is `theme__nano()`. *Rejected:* the keywords of `MarkdownText` besides the theme; the keywords `format` and `style`. |
| D167 | Modern theme | *Superseded by D169: the preset was removed; its look of the documents is kept by the nano themes.* **Public preset `theme__modern` (`src/presets/themes.jl`), a general theme that sets the format and the style of `MarkdownText` as in `examples/manual_custom.jl`: headings as bands, code blocks as bands without border, tables with only a line under the labels, one accent color.** The colors are the 24-bit dark palette of that example. Every block with a background (title, sections, code) has one column of space to its left and to its right, as the author asked. Unlike the example, the code lines are not numbered, since most code in documentation is a signature, and the marker of the lists is the default one so that it has an ASCII counterpart. *Rejected:* the 16 colors of the terminal; two presets; the name `theme__docs`; a private theme. |
| D168 | Deriving a theme | **Constructor `Theme(base; kwargs...)`: the objects passed replace the fields that they set, keep the others, and merge named tuples keyword by keyword.** *Rejected:* `merge(theme_a, theme_b)`; nothing. |
| D169 | Nano themes | **Public function `theme__nano(variant::Symbol = :default; mode::Symbol = :dark)` and `nano_variants()` (`src/presets/themes.jl`).** The 15 variants of nano-theme.nvim (`amber`, `blue`, `default`, `gilded`, `gray`, `green`, `ink`, `jinx`, `ocean`, `old_terminal`, `orange`, `rose`, `rougier`, `violet`, `wood`), each with a light and a dark palette of ten semantic colors, are stored in the source, generated from the `palettes.json` of the author. *Rejected:* 30 constants; a public palette type. |
| D170 | Scope of the nano themes | *Superseded in part by D198: the headings are not bands anymore.* **A nano theme styles every element, and `theme__modern` is removed.** Recessive parts (borders, guides, dividers, times) are faded, marks (bars, markers, gauges, links) are salient, titles and keys are strong, inline code and mathematics are popout, warnings are popout, and errors are critical. The documents keep the bands of the former modern theme: title band in salient, section bands in subtle, code bands in highlight. The background of the terminal is never painted. `theme__default` is unchanged and is still used when no theme is given; `display_docs!` uses `theme__nano()`. *Rejected:* keeping `theme__modern`; nano as the default of `pretty_terminal`. |
| D171 | Mode and variant by default | **`mode = :dark` and the variant `:default`.** *Rejected:* asking the terminal for its background; a mandatory mode; the variant `:wood`; a mandatory variant. |
| D172 | Code blocks of Julia that are not valid | **In a `MarkdownText`, a block with the language `julia` is highlighted only if it is parsed without errors; otherwise it is shown as a block without a language.** The parser of the docstrings marks every block without a language as Julia code, so tables with `#` were shown with comments. *Rejected:* never highlighting the documentation; detecting box-drawing characters. |
| D173 | Documentation without a pane | **`display_docs!()` shows the documents in the current terminal with a `MarkdownText`; the keyword `pane` (default `nothing`) sends them to a pane, as in `display_figures!`.** With a pane and without a multiplexer, the documents are also shown in the current terminal, with the renderer of the package. Asked by the author. |
| D174 | Quitting the pager of a pane | **When the user quits the pager (`less` or TerminalPager.jl), the pane is closed; it is opened again the next time that something is shown in it.** The package creates the file `<content file>.reload` before asking the pager to quit to load new content; the loop of the pane shows the content again only if that file exists, and ends otherwise. Asked by the author. *Extended by D201* to the panes without a pager. |
| D175 | Terminal documentation | *Withdrawn by D182: the feature was removed.* **A package can have pages written to be shown in the terminal, in the directory `termdocs` at its root, shown with a `MarkdownText`. The help mode of Julia is not changed: the pages are opened with the public macro `@termdoc name` and the public function `termdoc(x)` (`src/termdoc.jl`), which look in the package that owns the name.** The macro receives the name, so it works for constants and macros; the function receives a function, a type, or a module. *Rejected:* hooking the help prompt of the REPL; the display of `display_docs!`; the names `help`, `manual`; the directories `help/` and `docs/terminal/`. |
| D176 | Index of the terminal documentation | *Withdrawn by D182: the feature was removed.* **`termdocs/index.toml`, a flat table from each name to the file of its page, relative to the directory; names in submodules have dots, several names can share a file, and the name of the package selects its own page.** An index avoids file names that differ only in case and names that are not valid file names. Tables in the file are flattened; a file outside the directory is refused. *Rejected:* files named after the names; one table per module; entries with fields. |
| D177 | Extended part of a page | *Withdrawn by D182: the feature was removed.* **Keyword `extended::Bool = false`: the page is shown up to a heading of the first level named `Extended help`, followed by a line that tells how to see the rest.** In the macro, a `+` after the name is the short form: `@termdoc PT.Panel +`, which the hint at the end of the brief part shows. A `?` after or before the name, asked by the author, is a syntax error in Julia. *Rejected:* the suffix `...`, which is not parsed after the name of a macro; a string macro; the prefix `+`; a second macro; always the whole page; selecting a section. |
| D178 | Live examples in a page | *Withdrawn by D182: the feature was removed.* **A code block with the language `@example` is run when the page is shown and is followed by its result; `@render` shows the result alone.** The blocks of a page share one new module, with `PrettyTerminals`, `PT`, and the package of the page. An element or a string is shown as it is, a value showable as PNG as an `Image`, `nothing` as nothing, anything else as text; printed output comes before the result; an error is shown in a panel in place of the block. Only top-level blocks are run. *Rejected:* `@example` alone; lines hidden with `# hide`; no execution. |
| D179 | Name without a page | *Withdrawn by D182: the feature was removed.* **A message is printed: ``No termdocs page for `sin`. Use `?sin` for its docstring.``** A module without a page lists the names that have pages in it. *Rejected:* showing the docstring; an error. |
| D180 | Where a page is shown | *Withdrawn by D182: the feature was removed.* **In the current terminal with `theme__nano()`; the keywords `pane` and `theme` of `termdoc` change it for the call, with the same meaning as in `display_docs!`.** *Rejected:* following `display_docs!`; a function that sets defaults. |
| D181 | First version of the terminal documentation | *Withdrawn by D182: the feature was removed.* **Included: showing a page by its path, `termdoc(path)`, for authors, and the list of the pages of a module. The package has sample pages for itself, `Panel` (with `PanelFormat` and `PanelStyle`), `Image`, and `Math`, with one figure in `termdocs/figures`.** One image is used for every background. *Rejected for now:* a helper to test the pages of a package; pairs of figures for dark and light backgrounds; pages for every public name. |
| D182 | Removal of the terminal documentation | **The terminal documentation (D175–D181: `@termdoc`, `termdoc`, the directory `termdocs`) was removed before any release.** The author judged it niche: the docstrings are already shown with a `MarkdownText` by `display_docs!`, and a second text for each name would have to be kept in sync. The dependency on TOML was removed with it. |
| D183 | Figures in docstrings | **In a `MarkdownText`, the relative paths of the images of a docstring are resolved against the directory of the source file in which the docstring was written, taken from the metadata of the document, unless `image_root` is given.** Hence, `display_docs!` shows the figures of the documentation. Equations already work in docstrings, written between double backticks or in `math` blocks. |
| D184 | Size of the typeset expressions | **Field `scale::Union{Nothing, Real}` of `MathFormat`, default `2`: the size of the font of the image of an expression with respect to the text of the terminal, so that an expression with one line takes two lines.** Before, the size was fixed at one line, which the author found too small. The size of the font is part of the key of the cache of the images. *Rejected:* an integer `lines`; the name `font_size`. |
| D185 | Loading time of the dependencies | **REPL and PrettyTables.jl stay hard dependencies; D14 is confirmed.** They take about 58 ms and 63 ms of the 220 ms that the package takes to load in a script. REPL is already loaded in an interactive session; it provides the table of the LaTeX symbols and the type of the messages of the help mode. *Rejected:* a copy of the table in the package, with an extension for the messages; loading REPL at the first equation; loading PrettyTables.jl at the first table; PrettyTables.jl as an extension. |
| D186 | Measurements of the records in a live region | **The measurements of the records of a `LogView` are kept between the frames of a live region, and discarded when the theme or the records change. The output does not change.** Before, every record was measured in every frame, so that a frame with 1000 records took 7.4 ms; it now takes 0.19 ms, and the same frame without the log 0.08 ms. Only the records whose values are text are kept, because other elements can refer to data that changes. *Rejected:* measuring only the visible records, because the width of a panel that fits its content could change as the logs scroll; no change. |
| D187 | Definition of the format and style types | **Plain `@kwdef` types and small shared functions.** The types have a private supertype, `_ElementOptions`, for the methods that are the same for all of them. *Rejected:* an internal macro that generates the types and their methods, which is shorter but harder to read and to debug; no change. |
| D188 | Names in the simplification of the code | **Private names may change, together with the tests that use them. A public name may be simplified only after the author approves that change, which is recorded as its own decision.** *Rejected:* changing only private names; changing no name. |
| D189 | Region left open on a stream | **New method `stop!(io = stdout)`, which ends the live session that is open on a stream, whoever started it. The error about a second region tells the user to call it.** A `progress` loop that ends early (`break`, `return`, an error) leaves the region of the package (D42) open, because Julia does not tell the iterator that the loop ended. The unfinished bars are removed from the screen. *Rejected:* a region of the package that gives way to `live`; a block form `progress(f, itr)`; only explaining it in the documentation. |
| D190 | Location of this document | **`docs/DESIGN.md`: with the documentation, but outside `docs/src/`, so that it is not part of the website.** Before, it was `PrettyTerminals_DESIGN.md` at the root. *Rejected:* `docs/src/dev/design.md`, published for contributors; `DESIGN.md` at the root. |
| D191 | Presets that set only one symbol | **Removed: the 21 constants `panel_format__*`, `rule_format__*`, `hstack_format__ascii`, `vstack_format__ascii`, `tree_format__*`, and `list_format__*`. The keyword of the element (`border = :double`) or the format object (`PanelFormat(; border = :double)`) gives the same result.** The 15 presets of the other formats stay: those of the log records (D18) and those that set characters or several fields. *Rejected:* keeping all of them; removing also the other presets. |
| D192 | Verb that sets the content of a live region | **Only `update!`, whose argument is an element or a function that is called for each frame, as in `start_live`. The function can be a `do` block: `update!(region) do ... end`. `set_view!` was removed.** *Rejected:* keeping both verbs; keeping `set_view!` only with a `do` block. |
| D193 | Functions `content`, `layout`, `format`, and `style` | **Removed: they returned the field with the same name, and the package did not use them. The four fields are the public reading interface of an element.** *Rejected:* keeping them; calling them in the package, so that an element could compute these values. |
| D194 | Width of a long text value of a log record | **A text value that does not fit in one line beside its key is placed under it, with the whole width available there.** Before, it kept the width that it had beside the key, e.g. 7 lines instead of 3 in a terminal with 46 columns. *Rejected:* the former output; using the whole width only for texts without line breaks. |
| D195 | GitHub Actions (details D109) | **The same design as in PrettyTables.jl: `ci.yml` with the tests and the coverage (Codecov), `docs.yml` with the documentation, `CompatHelper.yml`, `TagBot.yml`, and Dependabot for the versions of the actions. The tests run only with the latest stable Julia, on Linux and Windows (x64) and macOS (arm64).** The documentation job does not install the external programs that PrettyTables.jl needs, and it declares its write permissions. *Rejected:* testing against Julia 1.10; the nightly workflow. |
| D196 | Color option (replaces D48) | **`color` is only on or off: `true`, `false`, or `nothing` (detected from the stream and `NO_COLOR`). StyledStrings.jl writes the escape sequences and selects the number of colors from the environment; the user must set `COLORTERM=truecolor` to have the exact RGB colors.** Before, a depth could be passed, but it had no effect. The tests set `COLORTERM` and `TERM` themselves. *Rejected:* own emitter that follows the depth; setting the variables only in the CI workflow. |
| D197 | Default look of the Markdown headings (replaces D120 and D129) | **A bar to the left of the heading that gets thinner with the level: `█` for level 1, `▌` for level 2, and `▎` for the deeper levels (D128). Faces: the title is bold blue with its bar; the other levels are bold with a blue bar.** Each heading takes one line, and the levels are distinct without colors. Without Unicode, level 2 and the deeper levels have the same bar. The nano themes kept their bands until D198. *Rejected:* the former underlines; the title in a rule; the title as a label with a background; a thick line only under the title; no shapes. |
| D198 | Headings of the nano themes (replaces part of D170) | **The default bars (D197) in the colors of the palette: the title and every bar are salient, and the text of the other levels is strong.** The bars are not repeated in the theme; hence, it follows the defaults. Docstrings have many headings of level 1, and each one was a band with three lines. The code blocks keep their bands. *Rejected:* keeping the bands and using `theme__default` in `display_docs!`; bars only in `display_docs!`. |
| D199 | Faces of the syntax highlighting (extends D92) | **The named faces that Julia uses in the REPL (`julia_keyword`, `julia_string`, ...), without other colors by default; hence, the code has the look of the REPL and follows the `faces.toml` of the user. The field `syntax` of `CodeStyle` is a named tuple that replaces them by name, merged keyword by keyword, and a face also replaces those that inherit from it. The nano themes set it with the colors of their palettes.** The languages `julia-repl` and `jldoctest` are also highlighted: the prompts have the face `repl_prompt_julia`, a command goes on until it is complete, and the outputs are not changed. *Rejected:* one field of `CodeStyle` for each kind of code; more colors in the default theme, which would replace those of the REPL. |
| D200 | Side of a pane with `side = :auto` (replaces part of D162) | **The new pane takes the right of a side-by-side split, as `rex split` does by default, so that the current terminal stays at the left. The best fit does not change: a terminal that is taller than it is wide, in pixels, is still divided with the pane above.** Asked by the author. *Rejected:* the left, as before; also changing the stacked split to below. |
| D201 | Quitting a pane without a pager (extends D174) | **Pressing `q` or `Ctrl+C` in any pane closes it; it is opened again the next time that something is shown in it. The other keys are ignored and are not echoed over the content.** The block runs a shell that reads the keys one at a time while `cat` reads the named pipe in the background. Asked by the author. *Rejected:* only the panes of `display_figures!`; also closing with Escape, which is the first character of the arrow keys. |
| D202 | Pane beside another block (extends D158) | *Superseded in part by D204:* `anchor` and `side` are one keyword. **Keyword `anchor` of `Pane`: a position relative to the current terminal (`:above`, `:below`, `:left`, or `:right`), a string with the label of a block, or `:current`, the default, for the current terminal. `side` and `ratio` are relative to the anchor. Without such a block, the pane is opened beside the current terminal.** Example: a pane to the right of the editor that is above the REPL. If there are many blocks at the position, it is the one that shares the longest edge, and the panes of the package are used only if there is no other block; hence, a second pane is not opened beside the first one. Asked by the author. *Rejected:* only a label; only a position; the name `:self`; no name for the default, with which a pane could not go back to the current terminal. |
| D203 | Many anchors of a pane (extends D202) | *Superseded in part by D204:* `anchor` and `side` are one keyword. **The keyword `anchor` of `Pane` also takes a vector with labels and positions in order of preference, such as `["docs", :above]`; the first one that exists when the pane is opened is used, and the current terminal if there is none.** One value is still accepted, because a vector alone would not be faster: the time is that of the calls to rex, which are made only when the pane is opened. Asked by the author. *Rejected:* only a vector. |
| D204 | Anchor and side of a pane in one keyword (replaces the keyword `side` of D158 and part of D202 and D203) | **The keyword `side` of `Pane` was removed, and `anchor` takes a pair `anchor => side` or a vector of pairs in order of preference, such as `["docs" => :below, :above => :right]`. The default is `:current => :auto`, which is also used if no anchor exists. An anchor without a side is an error.** With one side for every anchor, a pane could not be opened below another pane and, without it, to the right of the editor. Asked by the author. *Rejected:* the names `side` and `position` for the keyword; keeping `side` for the anchors without one. |
| D205 | Pane in a new tab (extends D204) | *Superseded in part by D206:* the new tab is shown. **The side `:tab`: `:current => :tab` opens the pane in a new tab, which is a window of rex. The anchor is not divided; it only decides if the pair is used, so that a tab can be the last choice of a vector. The focus stays in the current terminal (D162): the tab is opened in the background, and the user selects it.** A block in a tab that is not shown has no size (rex reports 80 × 24); hence, the package sets it from the size of the current tab, also for a pane that divides a block of such a tab. Asked by the author. *Rejected:* showing the tab when it is opened, because the application of rex does not follow that request, and its action that changes the tab needs its remote control to be enabled; `:tab` as an anchor, whose side would have no meaning. |
| D206 | Focus of a new tab (replaces part of D162 and D205) | **The package always asks rex to show a new tab when it is opened, but not at the next outputs. The other sides keep the focus in the current terminal.** The application of rex does not follow the focus of its server; hence, its action `client.tab.goto` is also run, in the application that shows the current terminal. It is refused unless Remote Control is turned on in the settings of the application, which the documentation tells; without it, the tab is opened in the background, without a warning. Asked by the author. *Rejected:* never changing the focus. |

---

## 4. Core model

### 4.1 Anatomy of an element

Every concrete element is an immutable struct **[D3, D22]** with the same four fields **[D1, D2, D6]**:

```julia
abstract type AbstractElement end

struct Panel <: AbstractElement
    content::AbstractElement      # What is inside the panel.
    layout::Layout                # Geometry.
    format::PanelFormat           # Shapes and characters.
    style::PanelStyle             # Faces.
    # Element-specific data that is neither geometry, shape, nor color.
    title::Union{Nothing, AbstractString}
    subtitle::Union{Nothing, AbstractString}
end
```

These four fields are the public reading interface of an element **[D193]**.

Rules **[P]**:

- The four field names are reserved and mean the same thing in every element.
- An element with nothing to configure in a part uses `nothing` for that field.
- Extra fields are allowed only for data that belongs to none of the four parts (a panel title, a code language). They are documented per element.
- Whether fields are concretely typed, abstractly typed, or type parameters is **[O6]**.

### 4.2 `Layout` — geometry only [D1]

One concrete type shared by all elements:

```julia
@kwdef struct Layout
    width::Union{Nothing, AbstractSize}  = nothing   # `nothing` => element default.
    height::Union{Nothing, AbstractSize} = nothing
    min_width::Int  = 0
    max_width::Int  = typemax(Int)
    min_height::Int = 0
    max_height::Int = typemax(Int)
    padding::Insets = Insets(0)
    margin::Insets  = Insets(0)
    alignment::Symbol          = :l    # :l, :c, :r — content inside the box.
    vertical_alignment::Symbol = :t    # :t, :m, :b
    gap::Union{Int, Tuple{Int, Int}} = 0            # Containers only.
    overflow::Union{Nothing, Symbol} = nothing      # :wrap, :crop, :ellipsis [D23].
end
```

Field names, `Insets`, and the shorthand accepted for `padding`/`margin` are proposals; the shorthand order is **[O11]**.

**Box model [P].**

```
<------------------- available width (from parent) ------------------->
 margin
 +--------------------- box: resolved width ----------------------+
 | padding                                                        |
 |   +------------------- content area ------------------------+  |
 |   | rendered by the element (text, border + child, ...)     |  |
 |   +---------------------------------------------------------+  |
 +----------------------------------------------------------------+
```

- `width` and `height` refer to the box, padding included and margin excluded, so `Fixed(40)` occupies exactly 40 columns.
- The alignment fields place the content inside the box when the box is larger than the content.
- Because borders are not part of `Layout` **[D1]**, a `Panel` draws its border inside its own content area. How the space between the border and the child is specified is **[O15]**.

### 4.3 Sizes [D7]

```julia
abstract type AbstractSize end

struct Fixed <: AbstractSize        # Exactly `value` cells.
    value::Int
end

struct Fit <: AbstractSize end      # Shrink to the content.

struct Fill <: AbstractSize         # Share the leftover space by weight.
    weight::Int
end

struct Fraction <: AbstractSize     # Fraction of the parent's inner size.
    value::Rational{Int}
end
```

```julia
Layout(; width = Fixed(40))
Layout(; width = Fit())
Layout(; width = Fill(2))
Layout(; width = Fraction(1 // 3), min_width = 20)
```

**Width resolution in a horizontal container [P]** — a deterministic single pass:

1. Inner width `W` = received width − own margin − own padding − gaps.
2. `Fixed(n)` children get `n`; `Fraction(r)` children get `floor(r * W)`. Both are clamped to their min/max.
3. `Fit()` children are measured and provisionally get their maximum.
4. Remainder `R = W − Σ(assigned)`.
   - `R ≥ 0`: `R` is split among `Fill` children by weight, using largest-remainder rounding from left to right.
   - `R < 0`: `Fill` children fall to their minimum; `Fit` children shrink from maximum toward minimum in proportion to `(max − min)`; if space is still missing, the container applies its `overflow` rule.
5. Each child is rendered at its exact width; the resulting blocks are made equally tall and spliced line by line.

**Height [P].** Terminal output normally flows into the scrollback, so `height` is `Fit()` unless stated. `Fixed(h)` pads or crops. `Fill` and `Fraction` heights apply only where the parent has a definite height (a row of an `HStack`, a fixed-height container, a live region); otherwise they behave as `Fit()`.

### 4.4 `format` objects [D6, D10]

Each element owns a `*Format` type with shapes and characters only. All fields default to `nothing` ("not set") and are resolved against the theme **[P]**:

```julia
@kwdef struct PanelFormat
    border::Union{Nothing, Symbol}             = nothing   # :rounded, :single, :double, :thick, :ascii, :none
    title_alignment::Union{Nothing, Symbol}    = nothing   # :l, :c, :r
    subtitle_alignment::Union{Nothing, Symbol} = nothing
end
```

Naming **[D10]**:

- Enumerations are symbols, validated at construction with an error that lists the valid values: `border = :rounded`, alignments `:l` / `:c` / `:r` and `:t` / `:m` / `:b`.
- Whole preset objects are constants named `<element>_format__<name>`: `gauge_format__ascii`, `badge_format__brackets`, `log_format__tree`. A shape selected by one symbol has no preset **[D191]**.

### 4.5 `style` objects [D2, D5]

Each element owns a `*Style` type with one `Face` per visual part, all defaulting to `nothing`:

```julia
@kwdef struct PanelStyle
    border::Union{Nothing, Face}   = nothing
    title::Union{Nothing, Face}    = nothing
    subtitle::Union{Nothing, Face} = nothing
end
```

- Text content is `AbstractString`; `AnnotatedString` (for example from `styled"…"`) carries its own faces. There is no package-specific markup.
- An element face is applied *beneath* the content's own annotations, so explicit styling in the content wins **[P]**.
- Whether default faces are literal `Face` values or references to StyledStrings' semantic faces is **[O14]**.

### 4.6 `Theme` [D12]

A `Theme` bundles the default `*Format` and `*Style` of every element:

```julia
theme = Theme(;
    panel_format = PanelFormat(; border = :ascii),
    panel_style  = PanelStyle(; border = Face(; foreground = :magenta)),
)

with_theme(theme) do
    pretty_terminal(el)
end
```

Proposals:

- **Resolution order**, field by field: explicit value on the element → scoped theme (`with_theme`) → global default theme → package default theme. A `nothing` field falls through to the next level.
- `with_theme` is implemented with `ScopedValue`, so it is task-local and composes with `with_logger`.
- A function sets the global default theme (name to be chosen with the rest of the API).
- Built-in themes follow the preset naming: `theme__default`, `theme__ascii`, …
- `Theme` covers format and style only. Layout defaults belong to each element (for example, text fits its content, a rule fills the width).
- Third-party elements need a way to register their defaults in a theme (for example an extension table keyed by element type).

---

## 5. Rendering pipeline [D4]

### 5.1 Data types [P]

```julia
struct Measurement
    minimum::Int    # Narrowest width that still renders correctly.
    maximum::Int    # Width needed with no wrapping.
end

struct RenderedBlock
    lines::Vector{AnnotatedString{String}}
    width::Int
end

struct RenderContext
    display_size::Tuple{Int, Int}
    color::Bool
    unicode::Bool
    interactive::Bool
    theme::Theme
end
```

**Invariant:** a `RenderedBlock` is a rectangle. Every line has a display width exactly equal to `width`, padded with spaces when needed. Containers can therefore splice blocks without re-measuring, and the invariant is easy to test for every element.

### 5.2 Protocol

Two layers **[P]** — the split itself is **[O16]**:

```julia
# Implemented by each element: content area only.
measure_content(el::Panel, ctx::RenderContext)::Measurement
render_content(el::Panel, ctx::RenderContext, width::Int, height::Union{Nothing, Int})::RenderedBlock

# Implemented once by the package: applies `Layout` to any element.
measure(el::AbstractElement, ctx::RenderContext)::Measurement
render(el::AbstractElement, ctx::RenderContext, available_width::Int)::RenderedBlock
```

The generic `render`:

1. Resolves the theme defaults for `format` and `style`.
2. Resolves the box width from `layout.width`, the measurement, min/max, and the available width.
3. Subtracts margin and padding and calls `render_content` with the content width.
4. Applies `overflow`, then alignment, then padding, then margin.
5. Returns a rectangular block.

This is where the founding idea is enforced: an element author writes only the content area; sizing, padding, margin, alignment, and overflow behave identically everywhere because one function implements them.

Containers and wrappers call `measure` / `render` on their children from inside their own `*_content` methods.

### 5.3 Output

The final step writes each line of the block to the IO. StyledStrings turns annotations into escape sequences when the IO has `:color => true` and omits them otherwise, so piping to a file yields clean text without extra code.

### 5.4 Overflow [D23]

`Layout.overflow` takes `:wrap` (word wrap), `:crop` (hard cut), or `:ellipsis` (cut with a continuation mark). When it is `nothing`, each element chooses: prose wraps; code and tables are cropped with a continuation mark. The default of every element is listed in its documentation.

---

## 6. Public API

### 6.1 Constructors [D9]

The canonical form passes objects:

```julia
Panel(
    "Hello";
    layout = Layout(; width = Fixed(40)),
    format = PanelFormat(; border = :rounded, title_alignment = :c),
    style  = PanelStyle(; border = Face(; foreground = :blue)),
    title  = "Greeting",
)
```

Shortcuts are lowered to the canonical form:

```julia
Panel("Hello"; width = Fixed(40), border = :rounded, title = "Greeting")
```

Rules **[P]**:

- Every `Layout` field and every field of the element's own `*Format` can be given as a flat keyword.
- `*Style` fields are not flattened, because names such as `border` would be ambiguous between shape and face.
- Giving `layout = …` together with a flat layout keyword (or `format = …` with a flat format keyword) throws an `ArgumentError` **[D9]**.
- No `*Format` field may share a name with a `Layout` field; a test enforces this.
- Strings given as content are converted to the text element. Other non-element content is **[O7]**.

### 6.2 Printing [D11, D21]

```julia
pretty_terminal(el; kwargs...)                    # To `stdout`.
pretty_terminal(io::IO, el; kwargs...)
pretty_terminal(String, el; kwargs...)::String
```

Proposed keywords: `display_size`, `color`, `unicode`, `theme`. Each defaults to what is detected from the IO (see §11).

Standard display also works:

```julia
display(el)        # show(io, MIME"text/plain"(), el), sized from the IOContext.
```

- The three-argument `show` renders the element using `IOContext` keys (`:displaysize`, `:color`).
- What two-argument `show` and `print` do is **[O13]**.

### 6.3 Composition [D8]

Containers are elements: their content is the children, and their layout holds geometry and `gap`.

```julia
VStack(
    Rule("Orbit"),
    HStack(panel_a, panel_b; gap = 2),
    Grid([a b; c d]; gap = (0, 1));
    layout = Layout(; width = Fill(1)),
)
```

No arithmetic operators are overloaded.

### 6.4 Extending

A third-party element subtypes `AbstractElement`, provides the four fields, and implements the two `*_content` methods. It then inherits sizing, padding, alignment, overflow, nesting, live updates, and `pretty_terminal`.

---

## 7. Element catalog (v1) [D16]

Names are working names; exports and clashes are **[O5]**. In particular `Text` is already exported by Base, so the text element appears below as `TextBlock`.

### 7.1 Basic

| Element | Content | `format` (shapes) | `style` (faces) | Notes |
|---|---|---|---|---|
| `TextBlock` | `AbstractString` | — | `text` | Wraps by default. Strings are converted to it automatically. |
| `Panel` | one element | `border`, `title_alignment`, `subtitle_alignment` | `border`, `title`, `subtitle` | Extra fields: `title`, `subtitle`. The only element that draws borders **[D1]**. |
| `Rule` | optional title | `line` (`:single`, `:double`, `:thick`, `:ascii`), `title_alignment` | `line`, `title` | Fills the width by default. |
| `Spacer` | none | — | — | Blank area sized by its layout. |

### 7.2 Containers [D8]

| Element | Content | Notes |
|---|---|---|
| `HStack` | children | Width distributed as in §4.3; children made equally tall. |
| `VStack` | children | Children stacked; each child receives the inner width. |
| `Grid` | matrix of children | Column widths and row heights shared per column/row. How per-column sizes are given is a proposal to settle with the implementation. |

Cross-axis placement of children and optional dividers belong to the container's `format` **[P]**.

### 7.3 Data

| Element | Content | `format` | `style` | Notes |
|---|---|---|---|---|
| `Tree` | hierarchical data (**[O9]**) | guide set, indent | `guide`, `label` | |
| `List` | items (strings, elements, nested lists) | `marker` (`:bullet`, `:number`, `:alpha`, `:roman`, or a string), `indent` | `marker`, `item` | |
| `KeyValue` | pairs / `NamedTuple` / dictionary | `separator`, `key_alignment` | `key`, `separator`, `value` | Keys aligned in a column. |
| `Badge` | short string | caps / inner padding | `badge` | One-line inline tag. |
| `Table` | any PrettyTables-compatible data | forwarded to PrettyTables | forwarded to PrettyTables | See §7.5. |

### 7.4 Documents and charts

| Element | Content | `format` | `style` | Notes |
|---|---|---|---|---|
| `MarkdownText` | `Markdown.MD` or a string | heading and quote shapes | per construct | Rendered with the package's own elements (rules, lists, code, panels, tables). |
| `Code` | source string | `line_numbers`, `tab_width` | `line_number`, `background`, `syntax` | Extra field: `language`. Julia highlighting through JuliaSyntaxHighlighting (D199); cropped by default. |
| `Bar` | labeled values | bar characters | `bar`, `label`, `value` | Static horizontal bar chart. |
| `Gauge` | a ratio in [0, 1] | fill and track characters | `filled`, `track`, `label` | Static; also the visual used by progress bars. |
| `Sparkline` | numeric series | block set | `line` | One-line trend. |

### 7.5 `Table` [D14]

`Table(data; kwargs...)` stores the data and the `pretty_table` keywords and renders through the PrettyTables text back end at the width negotiated by the layout.

Proposals:

- The element parts map naturally onto PrettyTables' backend-agnostic objects: `format` ↔ `TableFormat`, `style` ↔ `TableStyle`; all other keywords are passed through unchanged.
- Measuring a table means rendering it once; the result should be cached for the subsequent render.
- This may require a small internal entry point in PrettyTables that returns lines and width instead of printing.

### 7.6 Logging and live

| Name | Kind | Purpose |
|---|---|---|
| `LogRecord` | element | One log record (§9). |
| `LogView` | element | Fixed-height pane with the latest records (§9.4). |
| `PrettyLogger` | `AbstractLogger` | Front end for `@info` / `@warn` / … (§9.1). |
| `ProgressBar`, `Spinner` | mutable live state | Progress reporting (§10). |
| `LiveRegion` | mutable live state | Area redrawn in place (§8). |

---

## 8. Live output [D13, D20, D22]

### 8.1 API

```julia
# Safe form: the terminal is always restored.
live(el) do region
    update!(region, new_el)
end

# Callback-friendly form.
region = start_live(el)
callback = (t, state) -> update!(region, status(t, state))
run_simulation(callback)
stop!(region)
```

- `start_live(el; kwargs...)` returns a `LiveRegion`; `update!(region, el)` replaces the displayed element with a new immutable one **[D22]**; `stop!(region)` ends the session.
- `live(f, el; kwargs...)` wraps the handle API in `try`/`finally`.
- Proposed keywords: `io`, `transient` (erase the region when done), and refresh options (**[O2]**).

### 8.2 Behavior [P]

Drawn from Rich, Spectre.Console, and pterm:

1. **One live region per IO.** Several live things share it by composition (a `VStack` of status, bars, and panes). How mutable states are composed into the region is **[O1]**.
2. **Render lock.** Every write to an IO that has a live region goes through one lock, so frames and permanent output never interleave.
3. **Overwrite, do not clear.** A frame is drawn by moving the cursor to the top of the region and rewriting each line with erase-to-end-of-line; extra lines from a taller previous frame are erased. The cursor is hidden for the duration. Only the lines that differ from the frame on screen are rewritten; a forced redraw, permanent output above the region, and a change of the terminal width rewrite all of them.
4. **Printing above.** While a region is active, `pretty_terminal` and `PrettyLogger` output to the same IO is written above the region and the region is redrawn below **[D19]**.
5. **Raw `print`/`println`** from user or library code bypasses the lock; its treatment is **[O3]**.
6. **Height limit.** A region cannot be taller than the terminal; taller frames are cropped with a marker.
7. **Resize.** The display size is read again for every frame.
8. **Restoration.** `stop!`, the do-block, and an `atexit` hook restore the cursor. The region is released even if its view throws, in the first frame, in a later one, or in the last. A region that was left open is closed with `stop!(io)` **[D189]**. An `InterruptException` during a simulation must leave the terminal usable.
9. **Non-interactive IO** (file, pipe, CI, dumb terminal): no cursor movement is emitted. Updates are skipped and the final frame is printed once on `stop!`; logs are printed as ordinary lines.

### 8.3 Julia-specific concern

A compute-bound simulation loop may not yield to the scheduler, so a refresh driven by a background task can stall, while a refresh driven by the caller costs time inside the loop. The trade-off is **[O2]**. In either case `update!` must be cheap when called very often (throttling by minimum interval).

---

## 9. Logging [D17, D18, D19]

### 9.1 `PrettyLogger`

```julia
with_logger(PrettyLogger(; min_level = Logging.Debug)) do
    @info "Propagation started" orbit = :sso step = 0.5
    @warn "Eclipse entry" t = 1432.0
end
```

`PrettyLogger <: Logging.AbstractLogger` converts each record into a `LogRecord` element and prints it. Simulation code and third-party packages keep using the standard macros.

Proposals:

- Fields: `io`, `min_level`, `format::LogFormat`, `style::LogStyle`, plus the sink mode of §9.4.
- Standard conventions are honored: `maxlog`, and `exception = (err, backtrace)` rendered as an error block.
- Custom `LogLevel`s are labeled through a table in `LogFormat`.

### 9.2 `LogRecord` element

Public and usable on its own **[D17]**:

```julia
pretty_terminal(LogRecord(:info, "Custom record"; t = 12.0))
```

| Part | Value |
|---|---|
| `content` | the message |
| extra fields | `level`, key-value pairs, `time`, source (module, file, line) |
| `layout` | geometry; maximum width for wrapping |
| `format` | `LogFormat`: arrangement (`:tree`, `:inline`, `:columns`), time format, which columns to show, level labels, guide characters |
| `style` | `LogStyle`: one face per level, plus `time`, `message`, `key`, `value`, `guide`, `source` |

### 9.3 Formats [D18]

Default — `log_format__tree`:

```
12:00:01 INFO  Propagation started
               ├ orbit: sso
               └ step: 0.5
12:00:07 WARN  Eclipse entry
               └ t: 1432.0
12:00:09 ERROR Wheel saturation
               ├ wheel: 3
               └ speed: 6000 rpm
```

Other presets: `log_format__inline` (one line, dimmed `key=value` pairs, hanging indent when wrapped) and `log_format__columns` (fixed columns for time, level, source, message).

Value rendering **[P]**: a value that is an element is rendered as a nested block under its key; any other value uses its compact `show`; multi-line values are indented under the key.

Showing **simulation time** instead of, or beside, wall-clock time is essential for this use case; how it is supplied is **[O4]**.

### 9.4 Logs and live output [D19]

Two modes:

**Streaming (default).** Records are printed permanently above the pinned live region; the terminal scrollback keeps the full history.

```
12:00:01 INFO  Step 1 done
12:00:02 INFO  Step 2 done
━━━━━━━━━━━╺━━━━━━ 58%  00:12        <- live region, redrawn in place
```

**Dashboard.** A `LogView` element shows the latest records in a fixed-height pane inside the live layout.

```
╭─ Log ───────────────╮ ╭─ Status ─╮
│ 12:00:01 INFO  ...  │ │ t  120 s │
│ 12:00:02 INFO  ...  │ │ dt 0.5 s │
╰─────────────────────╯ ╰──────────╯
```

Following **[D22]**, the records live in a mutable buffer (a bounded queue of the last *N* records) and `LogView` is the immutable element that displays the tail. Whether `LogView` holds a reference to the buffer or a snapshot taken for each frame follows from **[O1]**. `PrettyLogger` can target either the IO (streaming) or a buffer (dashboard). In dashboard mode, records that scroll out of the pane are lost unless they are also written elsewhere; teeing to a file logger is the recommended pattern.

---

## 10. Progress [D24]

### 10.1 Own API

```julia
for k in progress(1:n; description = "Propagating")
    step!(sim)
end

bar = ProgressBar(; total = n, description = "Propagating")
next!(bar)
finish!(bar)
```

- `ProgressBar` is a mutable state object **[D22]**; each frame it is turned into an immutable element (a `Gauge` with description, percentage, elapsed time, and estimated remaining time).
- `ProgressFormat` selects and orders the columns and the bar characters; `ProgressStyle` holds the faces **[P]**.
- `Spinner` covers work of unknown length.
- Several bars stack in the same live region.

### 10.2 ProgressLogging.jl records

`PrettyLogger` recognizes progress records emitted through the logging system, so library code shows bars without depending on PrettyTerminals:

```julia
@withprogress name = "Monte Carlo" for i in 1:m
    @logprogress i / m
end
```

- Nested progress (parent identifiers) maps to stacked bars.
- PrettyTerminals must not export its own `@progress` macro, to avoid clashing with ProgressLogging.
- How the dependency is taken is **[O12]**.

---

## 11. Terminal capabilities and degradation [P]

| Capability | Source | Effect when missing |
|---|---|---|
| Width / height | `IOContext(:displaysize)`, `displaysize(io)`, or `display_size` keyword | Default width when the IO is not a terminal |
| Color | `IOContext(:color)`, `NO_COLOR`, or `color` keyword | Plain text; no escape sequences |
| Color depth | `COLORTERM` and `TERM`, read by StyledStrings.jl | Nearest of 256 colors |
| Unicode | Locale / environment, or `unicode` keyword | ASCII substitutes for borders, guides, bars (policy: **[O10]**) |
| Interactivity | TTY check, CI detection | Live output degrades as in §8.2 |

Guidelines:

- Capabilities are read once per `pretty_terminal` call (once per frame in live mode) into the `RenderContext`; elements never query the environment themselves.
- Width is always computed with display-width functions, never `length`, so wide and combining characters are handled.
- Output of `pretty_terminal(String, el; color = false)` contains no escape sequences and is stable across machines, which is the basis of the reference tests.

---

## 12. Coding standards

Conventions mirrored from PrettyTables.jl. Items marked **[P]** should be checked against that repository's `AGENTS.md` and `.JuliaFormatter.toml`, which remain the source of truth.

**Style**

- BlueStyle, enforced by a `.JuliaFormatter.toml` at the repository root.
- Comments, docstrings, and identifiers in English.
- Keyword arguments always after an explicit `;`, with spaces around `=`: `Face(; foreground = :blue)`.

**Naming**

- Types in `CamelCase`; functions and variables in `snake_case`.
- Per-element companions are always `<Element>Format` and `<Element>Style`.
- Presets use a double underscore between family and name: `gauge_format__ascii`, `theme__default` **[D10]**.
- Enumerations are symbols; short forms for alignment (`:l`, `:c`, `:r`, `:t`, `:m`, `:b`).
- Internal functions are prefixed with `_` **[P]**.
- Mutating functions end with `!` (`update!`, `stop!`, `next!`).

**API shape**

- Structs with defaults are defined with `@kwdef`; configuration is by keyword.
- `nothing` means "not set, use the default" in every `*Format` and `*Style`.
- Invalid symbols and conflicting keywords fail at construction with an `ArgumentError` that lists the valid values.
- One entry point, `pretty_terminal`, with `io` and `String` first-argument variants, parallel to `pretty_table` **[D21]**.
- No type piracy and no operator overloading on foreign types.

**Performance**

- Priority is perceived latency: a `PrecompileTools` workload covers the common elements with their usual keywords, the kinds of blocks of a Markdown document, a live session, and the logger. The methods that write to the default output are compiled with `precompile` directives, because the workload must not touch the terminal.
- Functions that receive a stream, children, data, or flat keywords are compiled once, and not for each type that they receive **[P]**: `@nospecialize` on the argument, and `Base.@nospecializeinfer` on the function where the inference alone is expensive. Flat keywords are lowered with the positional constructors, because Julia compiles a keyword constructor again for each combination of keywords.
- Lines are joined and cut by `_concat` and `_slice` (`src/text/styled.jl`), which copy the text and the annotations directly **[P]**. The functions of Julia, such as `annotatedstring`, print the parts to a buffer and are 2 to 10 times slower; the tests check that the results are the same.
- Nesting must not multiply the work **[P]**. A child that fills the height of an `HStack` or of a row of a `Grid` is rendered twice, and a log record is measured by rendering it; hence, these blocks are kept in the `RenderContext`, which lives for one output. Caching every element was slower.
- The `atexit` hook of the live regions returns at once when no region is open **[P]**, so that it does not delay the exit.
- Avoid over-specialization on content types where it only increases compilation; see **[O6]**.
- Hot paths in live mode (frame diff, `update!` throttle) avoid allocations where practical.

**Documentation**

- Every exported name has a docstring with the signature, a description, the keywords, and an example.
- Each element's page shows its four parts, its defaults, and a rendered example.
- Create the package documentation with Documenter.jl, matching the pipeline we have in PrettyTables.jl. Make sure to make a modern and useful documentation 

---

## 13. Dependencies and compatibility

### 13.1 Julia version [D15]

Only the latest stable Julia release is supported. At the time of writing that is the 1.13 series; 1.14 is in alpha.

Consequences:

- `[compat] julia` is raised when a new stable release appears; the policy must be stated in the README.
- `ScopedValue` and `AnnotatedString` are available without compatibility shims.
- The StyledStrings API is flagged experimental and a rework (interned faces, palettes) has been proposed with Julia 1.14 as its target. All StyledStrings-specific code should sit behind a thin internal layer in one file, and its status should be re-checked before the first release (see **[O14]**).

### 13.2 Dependencies [P]

| Package | Kind | Used for |
|---|---|---|
| StyledStrings | stdlib | `Face`, `AnnotatedString` **[D5]** |
| Logging | stdlib | `PrettyLogger` **[D17]** |
| Dates | stdlib | Log timestamps, elapsed time |
| Markdown | stdlib | `MarkdownText` |
| JuliaSyntaxHighlighting | stdlib | `Code` |
| REPL | stdlib | Table of the LaTeX symbols, messages of the help mode **[D140, D185]** |
| Base64 | stdlib | Images sent to the terminal, MathJax extension |
| SHA | stdlib | Names of the files in the cache of the typeset images **[D150]** |
| LazyArtifacts | stdlib | Download of MathJax on the first use **[D149]** |
| PrettyTables.jl | registered | `Table` **[D14, D185]** |
| Scratch.jl | registered | Cache of the typeset images **[D150]** |
| PrecompileTools.jl | registered | Precompilation workload |
| ProgressLogging.jl | weak dependency (**[D36]**) | Progress records **[D24]** |
| ColorTypes.jl | weak dependency | Matrices of colors as images **[D139]** |
| FileIO.jl | weak dependency | Decoding of image files, with ColorTypes.jl **[D133]** |
| NodeJS_22_jll, resvg_jll | weak dependencies | Expressions typeset by MathJax **[D149]** |
| Makie.jl | weak dependency | Information of the debugging mode **[D157]** |
| TerminalPager.jl | weak dependency | Pager of the panes **[D165]** |

StringManipulation.jl is not a dependency: with **[D32]** the text primitives are internal.

---

## 14. Package layout [P]

```
src/
  PrettyTerminals.jl       # Module, includes, exports.
  types.jl                 # AbstractElement, sizes, Insets, Layout, Measurement.
  context.jl               # RenderContext, capability detection.
  theme.jl                 # Theme, with_theme, resolution.
  render.jl                # Generic measure/render (applies Layout).
  text/                    # Wrap, crop, align, pad on AnnotatedString.
  layout/                  # Size resolution, block splicing.
  elements/                # One file per element (struct, Format, Style, methods).
  presets/                 # Border sets, format presets, themes.
  live/                    # LiveRegion, ProgressBar, Spinner.
  logging/                 # PrettyLogger, LogRecord, LogView, progress records.
  pretty_terminal.jl       # Entry point and Base.show methods.
  show.jl                  # Compact show of the configuration types.
  precompile.jl            # [D115]
ext/                       # Package extensions [D36].
test/
  runtests.jl
  ...                      # One file per subject [D115].
  references/              # Expected outputs [D112].
docs/
  DESIGN.md                # This document [D190].
AGENTS.md                  # [D116]
LICENSE.txt                # [D113]
```

---

## 15. Testing [P]

1. **Reference tests.** Each element is rendered with `pretty_terminal(String, el; color = false, display_size = …)` at several widths and compared with stored output; a second set checks styled output.
2. **Invariants for every element.** Lines of a block all have the block's width; `measure(el).minimum ≤ width ≤ available`; rendering twice gives identical output.
3. **Solver tests.** Width distribution for mixed `Fixed`/`Fit`/`Fill`/`Fraction` children, including over-constrained cases.
4. **Degradation.** No escape sequences when color is off; ASCII-only output when Unicode is off.
5. **Live.** An `IOBuffer` with a fake display size records the control sequences of a session; non-interactive mode emits none.
6. **Logging.** Records with nested, multi-line, and element values; `maxlog`; exceptions; progress records.
7. **API rules.** Conflicting canonical and shortcut keywords throw; no `*Format` field collides with a `Layout` field.

---

## 16. Open decisions

These were the open decisions of draft 0.1. **All of them are resolved**; the table below is kept for its options, and §16.1 records the choice made for each one.

| ID | Question | A | B | C | Needed by |
|---|---|---|---|---|---|
| **O1** | How do mutable live states (progress bars, log buffers) compose into one live region? | **Slots**: the region is an ordered list of slots, each owned by a state object or updated manually (pterm `MultiPrinter` style) | **View function**: the region re-evaluates a function returning a fresh immutable element tree each frame (Elm / Bubble Tea style) | **Reference elements**: immutable elements such as `LogView(buffer)` hold a reference to state and read it when rendered | M4 |
| **O2** | What drives live refresh? | `update!` / `next!` calls only, throttled by a minimum interval | A background task on a timer (needed for spinner animation and running clocks) | Both: caller-driven by default, optional background task | M4 |
| **O3** | What happens to raw `print`/`println` on the same IO during a live session? | Captured and re-emitted above the region | Not handled; documented limitation | Opt-in capture by keyword | M4 |
| **O4** | How does simulation time reach a log record? | A reserved key on the record (for example `@info "msg" _time = t`) | A `time_source` callback on the logger | Both | M5 |
| **O5** | Export policy, given likely clashes (`Text` with Base; `Fixed` with FixedPointNumbers; `Fill` with FillArrays; `Layout`, `Theme`, `Table`, `Tree`, `update!`, `next!` with popular packages) | Export everything; rename only what clashes with Base | Export verbs and core types; leave generic element names unexported | Export only `pretty_terminal`; document `import PrettyTerminals as PT` | M1 |
| **O6** | Field typing of elements | Type parameters (`Panel{C}`), fully inferable | Abstract/`Any` fields with `@nospecialize`, lowest latency | Parameters only where measured to matter | M1 |
| **O7** | Content that is neither a string nor an element | Error | Automatically wrapped by capturing its `text/plain` `show` | An `element(x)` conversion hook that types can extend, error otherwise | M1 |
| **O8** | Home of `AnnotatedString`-aware text primitives (wrap, crop, align) | Added to StringManipulation.jl | Internal module of PrettyTerminals | A new small package | M0 |
| **O9** | Input model of `Tree` | Own `TreeNode(label, children)` | AbstractTrees.jl interface | Nested Julia containers (pairs, dictionaries, vectors) by convention | M2 |
| **O10** | Unicode → ASCII fallback | Automatic from detection, per symbol | Only when the user selects an ASCII theme or preset | Automatic, selecting the ASCII counterpart *preset* declared by each format | M1 |
| **O11** | Shorthand for `padding` / `margin` | CSS order: `n`, `(vertical, horizontal)`, `(top, right, bottom, left)` | `n` and `(vertical, horizontal)` only; four sides by keywords | Named tuple only: `(; top, right, bottom, left)` | M1 |
| **O12** | Dependency on ProgressLogging.jl | Hard dependency | Package extension (weak dependency) | No dependency; recognize its records structurally | M5 |
| **O13** | Two-argument `show(io, el)` and `print(io, el)` | Both render the element | `show` gives a compact one-line summary; `print` renders | Both give a compact summary; only `display` and `pretty_terminal` render | M1 |
| **O14** | Default colors | Literal `Face` values in the default theme | References to StyledStrings' basic semantic faces, so a user's `faces.toml` applies | Literal now; adopt palettes when the StyledStrings rework is released | M1 |
| **O15** | Space between a `Panel` border and its child (consequence of **D1**) | The child's own `margin`/`padding` | A `PanelFormat` field for inner padding, defaulted by the theme | `Panel` interprets its own `layout.padding` as inside the border | M1 |
| **O16** | Extension protocol | Two layers as in §5.2 (`measure_content`/`render_content` + generic `measure`/`render`) | One layer: each element implements `measure`/`render` and calls a helper to apply `Layout` | Two layers, different names | M1 |
| **O17** | Interactive input (prompts, key handling) | Out of scope permanently | Later, in a companion package | Later, in the core | After v1 |

---

### 16.1 Resolutions

Decided by the package author on 2026-11-24.

| ID | Chosen | Decision |
|---|---|---|
| O1 | B | **[D25]** |
| O2 | C | **[D26]** |
| O3 | C | **[D27]** |
| O4 | C | **[D28]** |
| O5 | C | **[D29]** |
| O6 | B | **[D30]** |
| O7 | C | **[D31]** |
| O8 | B | **[D32]** |
| O9 | A | **[D33]** |
| O10 | C | **[D34]** |
| O11 | C | **[D35]** |
| O12 | B | **[D36]** |
| O13 | B | **[D37]** |
| O14 | C | **[D38]** |
| O15 | B | **[D39]** |
| O16 | A | **[D40]** |
| O17 | A | **[D41]** |

### 16.2 Consequences for the examples in this document

Some examples above were written before the resolutions and no longer match the API:

- With **[D29]**, names other than `pretty_terminal` are qualified: `PT.Panel`, `PT.Fixed`, and so on, after `import PrettyTerminals as PT`.
- With **[D25]** and **[D42]**, the example of §18 places the bar in the view, `update!(() -> VStack(status_panel(sim), bar), region)` (**[D192]**), instead of relying on `progress(1:n)` inside the live region. Outside a live region, `progress(1:n)` shows its bar by itself.
- With **[D44]**, the example of §9.2 is `LogRecord(:info, "Custom record", ["t" => 12.0])`.
- With **[D35]**, the default `Insets(0)` of §4.2 is `Insets()`.
- With **[D72]**, the `gap` field of §4.2 holds a named tuple, and the example of §6.3 is `Grid([a b; c d]; gap = (; columns = 1))`.
- With **[D49]**, a bare `Spacer()` is empty.
- With **[D78]** and **[D63]**, the records of §9.3 read `12:00:01.000 Info    Propagation started`.

---

## 17. Milestones [P]

| Milestone | Content |
|---|---|
| **M0** | Repository skeleton, types (§4), text primitives, capability detection |
| **M1** | Pipeline (§5), `TextBlock`, `Panel`, `Rule`, `Spacer`, `HStack`, `VStack`, `Theme`, `pretty_terminal`, `show` |
| **M2** | `Grid`, `Tree`, `List`, `KeyValue`, `Badge`, `Table` |
| **M3** | `MarkdownText`, `Code`, `Bar`, `Gauge`, `Sparkline` |
| **M4** | Live core: `LiveRegion`, `ProgressBar`, `Spinner` |
| **M5** | Logging: `PrettyLogger`, `LogRecord`, `LogView`, progress records |
| **M6** | Documentation, precompilation workload, registration |

---

## 18. End-to-end example

How the pieces fit for the driving use case, a simulation with status, progress, and logs:

```julia
using PrettyTerminals
using Logging

function status_panel(sim)
    return Panel(
        KeyValue([
            "t"        => sim.t,
            "step"     => sim.dt,
            "altitude" => sim.altitude,
        ]);
        title = "Status",
        width = Fixed(32),
    )
end

with_logger(PrettyLogger()) do
    live(status_panel(sim)) do region
        for k in progress(1:n; description = "Propagating")
            step!(sim)

            # Printed above the live region, in the scrollback.
            k % 1000 == 0 && @info "Checkpoint" k t = sim.t

            # Replace the displayed element with a new immutable one.
            update!(region, status_panel(sim))
        end
    end
end
```

---

## 19. References

- Term.jl documentation — <https://fedeclaudi.github.io/Term.jl/dev>
- Rich, console protocol — <https://rich.readthedocs.io/en/latest/protocol.html>
- Spectre.Console, rendering model — <https://spectreconsole.net/console/explanation/understanding-rendering-model/>
- Lip Gloss — <https://github.com/charmbracelet/lipgloss>
- Ratatui, layout — <https://ratatui.rs/concepts/layout/>
- Ratatui, `Widget` — <https://docs.rs/ratatui/latest/ratatui/widgets/trait.Widget.html>
- pterm — <https://github.com/pterm/pterm>
- StyledStrings.jl — <https://docs.julialang.org/en/v1/stdlib/StyledStrings/>
- Prospective changes to AnnotatedString and StyledStrings — <https://discourse.julialang.org/t/prospective-changes-to-annotatedstring-and-styledstrings/134847>
- PrettyTables.jl — <https://github.com/ronisbr/PrettyTables.jl>
- PrettyTables.jl v3.5 announcement — <https://discourse.julialang.org/t/ann-prettytables-jl-v3-5-one-table-specification-six-back-ends/139129>
