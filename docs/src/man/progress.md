# Progress

```@meta
CurrentModule = PrettyTerminals
```

```@setup progress
using PrettyTerminals
import PrettyTerminals as PT
```

## Wrapping a loop

[`progress`](@ref) wraps an iterable so that iterating over it advances a bar:

```julia
for k in PT.progress(1:n; description = "Propagating")
    step!(sim)
end
```

```
⠹ Propagating ━━━━━━━━━━━━━━━━━━━━━╺━━━━━━━━━━━━━━━  58% 00:12 ETA 00:09
```

Julia does not tell the iterable that a loop ended early, e.g. with `break`, `return`, or
an error. The bar then stays on screen, and no other live region can be started on the
stream. Call `PT.stop!()` to remove it.

## Bars and spinners

[`ProgressBar`](@ref) is the mutable state behind a bar. It is advanced with
[`next!`](@ref) or [`update!`](@ref) and ended with [`finish!`](@ref):

```julia
bar = PT.ProgressBar(; total = n, description = "Propagating")

for k in 1:n
    step!(sim)
    PT.next!(bar)
end

PT.finish!(bar)
```

[`Spinner`](@ref) covers work of unknown length. It is started explicitly, because it has
nothing to advance:

```julia
spinner = PT.start!(PT.Spinner(; description = "Loading ephemeris"))
load_ephemeris()
PT.finish!(spinner)
```

## Where a bar is shown

Creating a bar or a spinner draws nothing. It is shown in one of two ways:

1. **Placed in a view.** If there is a live region on its stream, the view of that region
   decides everything that is shown, so the bar must be placed there (see
   [Live Output](@ref)):

   ```julia
   PT.live() do region
       PT.set_view!(() -> PT.VStack(status_panel(sim), bar), region)
       ...
   end
   ```

2. **By itself.** If there is no live region when the bar starts, the package shows it in
   a region of its own. Bars shown this way are stacked, and each one is removed when it
   finishes, after its final line is printed permanently (unless `transient = true`).

Advancing a bar requests a draw of whichever region shows it. The call is throttled, so
`next!` can be called in a tight loop.

## The element

For each frame, a bar becomes a [`ProgressLine`](@ref), an ordinary immutable element that
can also be used on its own:

| Part      | Value                                                        |
|:----------|:-------------------------------------------------------------|
| `content` | The values: description, count, total, elapsed time, done.   |
| `layout`  | Width `Fill(1)`.                                             |
| `format`  | [`ProgressFormat`](@ref): columns, bar and spinner shapes.   |
| `style`   | [`ProgressStyle`](@ref): one face per column.                |

```@example progress
line(; kwargs...) = PT.ProgressLine(; description = "Propagating", count = 58, total = 100, elapsed = 12, kwargs...)

pretty_terminal(
    PT.VStack(
        line(),
        line(; columns = [:description, :count, :bar, :eta]),
        line(; columns = [:bar, :percentage], filled = "█", track = "░", track_start = "░"),
        PT.ProgressLine(; description = "Loading", elapsed = 3.4),
        PT.ProgressLine(; description = "Done", count = 100, total = 100, elapsed = 75, done = true);
        width = PT.Fixed(64),
    ),
)
```

The columns are `:spinner`, `:description`, `:bar`, `:percentage`, `:count`, `:elapsed`,
and `:eta`. Columns that need the total are omitted when the total is unknown.

## ProgressLogging.jl

[`PrettyLogger`](@ref) recognizes the progress records of
[ProgressLogging.jl](https://github.com/JuliaLogging/ProgressLogging.jl), so library code
shows bars without depending on PrettyTerminals.jl. The support is a package extension: it
is active whenever ProgressLogging.jl is loaded.

```julia
using Logging, ProgressLogging

with_logger(PT.PrettyLogger()) do
    @withprogress name = "Monte Carlo" for i in 1:m
        run_case(i)
        @logprogress i / m
    end
end
```

Nested progress is shown as stacked bars, indented under their parents. Inside a live
region of your own, place these bars in the view with [`progress_bars`](@ref):

```julia
PT.set_view!(region) do
    PT.VStack(status_panel(sim), PT.progress_bars(logger)...)
end
```

!!! note

    PrettyTerminals.jl does not define a `@progress` macro, to avoid clashing with
    ProgressLogging.jl.
