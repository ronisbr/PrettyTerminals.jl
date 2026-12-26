# Repository Instructions

## Package Structure

- Treat `docs/DESIGN.md` as the specification. Its decision record (§3, `D1` onward) is binding; do not re-open a recorded decision, and do not settle a new design choice (a default, a public name, a file) without asking the author with concrete A/B/C options first, then record the answer there.
- Treat `src/PrettyTerminals.jl` as the module entrypoint. Preserve its include order: `text/` first, then `types.jl`, `theme.jl`, `context.jl`, `render.jl`, `layout/`, `presets/borders.jl`, `elements/`, `live/`, `logging/`, `presets/themes.jl`, `pretty_terminal.jl`, `pane.jl`, `display.jl`, `show.jl`, and `precompile.jl` last. Inside `elements/`, `common.jl` and `stack_common.jl` are loaded before the other files, which are alphabetical.
- Keep one file per element under `src/elements/`, holding the element struct, its `<Element>Format`, its `<Element>Style`, the built-in defaults, and the `measure_content` / `render_content` methods.
- Keep all code that touches the annotated-string API or builds faces in `src/text/styled.jl` (and `src/text/ansi.jl` for parsing escape sequences). Elsewhere, create faces with `_face(; ...)`.
- Only `pretty_terminal` is exported. Every other public name is declared with `public` at the top of the file that defines it.
- Keep extension code under `ext/`. `PrettyTerminalsProgressLoggingExt` activates with ProgressLogging, `PrettyTerminalsColorTypesExt` with ColorTypes (matrices of colors as images), `PrettyTerminalsFileIOExt` with ColorTypes and FileIO (decoding of image files), `PrettyTerminalsMakieExt` with Makie (information about the figures in the debugging mode of `display_figures!`), `PrettyTerminalsTerminalPagerExt` with TerminalPager (pager of the panes), and `PrettyTerminalsMathJaxExt` with NodeJS_22_jll and resvg_jll (mathematical expressions typeset as images by MathJax, which is a lazy artifact in `Artifacts.toml` run by `ext/mathjax_typeset.js`). ProgressLogging, ColorTypes, FileIO, ImageIO, Makie, NodeJS_22_jll, TerminalPager, and resvg_jll belong to the root test target.
- Use the root `Project.toml` for package and test dependencies. Support only the latest stable Julia according to `[compat]` (currently Julia 1.13 or newer); tests use the root `[extras]` and `[targets]`, and there is no `test/Project.toml`.
- Build documentation from `docs/`, which has its own `Project.toml` and `make.jl`. The Elements section has one page per element under `docs/src/man/elements/`.

## Commands

- Allow generous timeouts for first runs because package precompilation can take minutes.
- Instantiate the root environment with `julia --project=. -e 'using Pkg; Pkg.instantiate()'`.
- Run the complete suite with `julia --project=. -e 'using Pkg; Pkg.test()'`. Always run the whole suite: `test/runtests.jl` defines helpers (`render_string`, `test_reference`, `context`, sample types) that every test file needs, and there is no test-name selector.
- Rewrite the reference outputs in `test/references/` with `PRETTY_TERMINALS_UPDATE_REFERENCES=true julia --project=. -e 'using Pkg; Pkg.test()'`. Do this only when an output change is intended, and review the changed files before keeping them.
- Bootstrap docs from the repository root with `julia --project=docs -e 'using Pkg; Pkg.develop(PackageSpec(path=pwd())); Pkg.instantiate()'`, then build locally with `julia --project=docs docs/make.jl local`. The `local` argument is required until the repository has a remote, because the normal build links to the source.
- Format with `julia -e 'using JuliaFormatter; format(".")'`. Install JuliaFormatter in the active/default tool environment first; it is not a package dependency, so do not run this command with `--project=.`.
- Expect CI to run the build action before tests. The workflows follow the design of PrettyTables.jl: `ci.yml` runs the tests with the latest stable Julia only (no older version and no nightly) on Ubuntu, macOS, and Windows and uploads the coverage, `docs.yml` builds and deploys the documentation, and `CompatHelper.yml` and `TagBot.yml` maintain the compat bounds and the tags.

## Code Style

- Apply the BlueStyle configuration in `.JuliaFormatter.toml` and preserve its explicit alignment and rewrite settings. Keep lines within 92 columns; long string literals and docstring signature lines are tolerated.
- After formatting, check for lines over 92 columns. The formatter does not wrap a long right-hand side inside a block of aligned assignments; separate that statement from the block with a blank line and format again.
- Start every source and test file, except the module file and `test/runtests.jl`, with the `## Description` header block, and group private functions at the end under a `Private Functions` box. All separators are filled to column 92.
- Give every function, macro, and structure a docstring, including private ones: signature line ending in `-> Type`, imperative description, keywords under `# Keywords` with `(**Default**: ...)` on its own line.
- Write test groups as `@testset "..." verbose = true begin` when adding groups to `test/runtests.jl`.
- Review `src/precompile.jl` when changing common rendering paths, the live region, or the logger. Its workload writes only to `IOBuffer`s; keep it that way so that precompilation never touches the terminal.

## Behavioral Constraints

- Keep elements immutable descriptions with the four reserved fields `content`, `layout`, `format`, and `style`. Things that change over time live in separate state objects (`LiveRegion`, `ProgressBar`, `Spinner`, `LogBuffer`).
- Apply `Layout` only in the generic `measure` and `render` in `src/render.jl`. Element code implements the content area alone.
- Preserve the rectangle invariant: every line of a `RenderedBlock` has exactly the display width of the block. Compute widths with `textwidth`, never with `length`.
- Read terminal capabilities only when a `RenderContext` is created. Element code must not query the environment.
- Emit escape sequences only when colors are enabled; output with `color = false` must be plain text and identical on every machine. The package only turns colors on or off; StyledStrings.jl selects the number of colors from `COLORTERM` and `TERM` (D196), which `test/runtests.jl` sets before anything is printed.
- Define format and style types with `@kwdef` as subtypes of `_ElementOptions`, which gives them the compact `show`. Keep every format and style field defaulting to `nothing`, give each type a `default_element_theme` method, and give formats with non-ASCII defaults an `ascii_element_theme` method. No format field may have the name of a `Layout` field.
- Write to a stream that has a live region only under the lock of that region. Never print from a view function.
- Keep everything that runs the multiplexer (rex) behind the `_PaneBackend` functions in `src/pane.jl`. The tests set `_PANE_BACKEND[]` to `nothing` or to a fake backend; they must never open a real pane.
- Add or update a reference test in `test/elements.jl` whenever the output of an element changes, and compare exact rendered output.

## Not Configured

- Do not invent a linter or formatting gate. The GitHub Actions workflows have no formatting job, even though JuliaFormatter settings are present locally.
- Do not expect pre-commit hooks; no pre-commit configuration is committed.
- Do not run `Pkg.build()` as a repository task; there is no `deps/build.jl`.
- Do not commit `Manifest.toml`; it is ignored by `.gitignore`.
