# Live Output

```@meta
CurrentModule = PrettyTerminals
```

A live region is an area at the bottom of the terminal output that is redrawn in place.
It is what keeps a status panel or a progress bar on screen while a simulation runs.

## Starting a session

[`live`](@ref) runs a function inside a session and always restores the terminal, even if
the function throws or is interrupted with Ctrl-C:

```julia
using PrettyTerminals
import PrettyTerminals as PT

PT.live(PT.Panel("Starting")) do region
    for k in 1:100
        step!(sim)
        PT.update!(region, status_panel(sim))
    end
end
```

[`update!`](@ref) replaces the element shown with a new immutable one. Elements are never
mutated.

When the session cannot be wrapped in a function, for example with callbacks, use the
handle form. The session must then be ended with [`stop!`](@ref):

```julia
region   = PT.start_live(status_panel(sim))
callback = (t, state) -> PT.update!(region, status_panel(state))

run_simulation(callback)
PT.stop!(region)
```

If a session was left open and its handle is lost, `PT.stop!()` closes the region that is
open on `stdout`; pass another stream to close the region on it.

## The view function

There is one live region per stream. Several live things share it by being composed in
its *view*: a function, set with [`set_view!`](@ref), that returns the complete element to
draw. The region calls it for every frame, so the view always reflects the current state
of the program:

```julia
bar    = PT.ProgressBar(; total = n, description = "Propagating")
buffer = PT.LogBuffer()

PT.live() do region
    PT.set_view!(region) do
        PT.VStack(
            PT.HStack(
                PT.Panel(PT.LogView(buffer; height = PT.Fixed(6)); title = "Log", width = PT.Fill()),
                status_panel(sim);
                width = PT.Fill(),
            ),
            bar,
        )
    end

    for k in 1:n
        step!(sim)
        PT.next!(bar)
    end
end
```

Mutable states such as [`ProgressBar`](@ref) and [`Spinner`](@ref) can be placed directly
in the tree: they are converted to an immutable snapshot for each frame. The view decides
everything that is shown; nothing appears in the region unless the view puts it there.

!!! note

    The view is called with the lock of the region held, possibly from a background task.
    It must be quick and must not print.

## When the region is redrawn

By default the region is redrawn only inside calls that change something:
[`update!`](@ref), [`set_view!`](@ref), [`next!`](@ref), and [`redraw!`](@ref). These
calls are cheap when repeated very often, because draws closer than `min_interval`
(0.1 s by default) are skipped. The last state is always drawn when the session ends.

Between two calls nothing moves. If a single step takes long, clocks and spinners stand
still. The keyword `auto_refresh` adds a background task that redraws periodically:

```julia
PT.live(view; auto_refresh = true, refresh_rate = 10) do region
    long_computation()
end
```

!!! warning

    The background task runs only when the calling code yields to the scheduler (I/O,
    `sleep`, locks, or other threads). A compute-bound loop that never yields starves it,
    which is why it is not the default.

## A dashboard that fills the terminal

Give the outer container `height = Fill()` and it receives the height of the terminal,
which it shares among its children:

```julia
PT.live() do region
    PT.set_view!(region) do
        PT.VStack(
            PT.Rule("Simulation"),
            PT.HStack(
                PT.Panel(PT.LogView(buffer; height = PT.Fill()); title = "Log", width = PT.Fill(), height = PT.Fill()),
                PT.Panel(status(sim); title = "Status", height = PT.Fill());
                width = PT.Fill(),
                height = PT.Fill(),
            ),
            bar;
            width = PT.Fill(),
            height = PT.Fill(),
        )
    end

    run_simulation(sim)
end
```

## Printing during a session

While a region is active, everything printed with [`pretty_terminal`](@ref) or logged with
[`PrettyLogger`](@ref) to the same stream is written *above* the region and stays in the
scrollback:

```
12:00:01.000 Info    Step 1 done
12:00:02.000 Info    Step 2 done
⠹ Propagating ━━━━━━━━━━━╺━━━━━━  58% 00:12 ETA 00:09     <- redrawn in place
```

Plain `print` and `println` bypass the region and may garble it until the next draw. When
code that prints must run inside a session, capture its output:

```julia
PT.live(view; capture_output = true) do region
    noisy_function()    # Its output appears above the region.
end
```

!!! warning

    `capture_output` redirects `stdout` and `stderr` for the duration of the session. This
    affects the whole process, not only the code inside the session.

## Behavior

- **No flicker**: a frame is drawn by moving the cursor to the top of the region and
  rewriting only the lines that changed. The whole update reaches the terminal in a single
  write, and the cursor is hidden for the duration. `redraw!(region; force = true)`
  rewrites every line, which repairs a region garbled by output that bypassed it.
- **Full-height layouts**: the region offers the height of the terminal to its content.
  An element whose height is `Fill` or `Fraction` uses it; a container passes it on to its
  children only if its own height is `Fill`.
- **Height limit**: a frame taller than the terminal is cut, with a marker in its last
  line.
- **Resize**: the display size is read again for every frame. When the width changes, the
  region is drawn again from its top, taking into account the lines that the terminal
  wrapped.
- **Restoration**: [`stop!`](@ref), [`live`](@ref), and an exit hook show the cursor
  again.
- **Transient regions**: with `transient = true` the region is erased when the session
  ends; otherwise the last frame stays on screen.

## Streams that are not terminals

On a file, a pipe, a continuous-integration log, or a dumb terminal, no cursor movement is
emitted. Updates are skipped, the final frame is printed once when the session ends, and
permanent output is written as ordinary lines. The same program therefore produces clean
logs when its output is redirected.

## Keywords

See [`start_live`](@ref) for the complete list of keywords.
