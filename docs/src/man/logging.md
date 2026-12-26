# Logging

```@meta
CurrentModule = PrettyTerminals
```

```@setup logging
using PrettyTerminals
import PrettyTerminals as PT
using Dates
using Logging
```

## PrettyLogger

[`PrettyLogger`](@ref) is a logger for the standard macros. Simulation code and
third-party packages keep using `@info`, `@warn`, and `@error`; each record is shown as a
[`LogRecord`](@ref) element.

```@example logging
with_logger(PT.PrettyLogger(stdout; min_level = Logging.Debug)) do
    @info "Propagation started" orbit = :sso step = 0.5
    @warn "Eclipse entry" duration = "35 min"
    @error "Wheel saturation" wheel = 3 speed = "6000 rpm"
    @debug "Jacobian updated"
end
```

The logger prints to `stdout` by default, the same stream as the live regions, so that
records appear above an active region and stay in the scrollback.

The standard conventions are honored: `maxlog` limits how many times a record is shown,
and `exception` is shown as an error block:

```@example logging
with_logger(PT.PrettyLogger(stdout)) do
    try
        sqrt(-1)
    catch e
        @error "Step failed" step = 12 exception = e
    end
end
```

## Simulation time

For a simulation, the time that matters is usually not the wall clock. The keyword
`time_source` takes a function that returns the time of each record, and the reserved key
`_time` overrides it for a single record, for example for an event located between two
steps:

```@example logging
sim_time = Ref(0.0)

with_logger(PT.PrettyLogger(stdout; time_source = () -> sim_time[])) do
    sim_time[] = 1500.0
    @info "Step done"
    @info "Eclipse entry found" _time = 1432.7
end
```

Numbers are followed by the `time_unit` of the format, which is `"s"` by default; dates
are formatted with `time_format`.

## The record element

[`LogRecord`](@ref) is an ordinary element and can be used without the logger. Its
key-value pairs are a positional argument; its keywords are the layout and format fields,
as in every other element:

```@example logging
pretty_terminal(
    PT.LogRecord(:warn, "Eclipse entry", ["duration" => "35 min"]; time = 1432.0, guides = :rounded),
)
```

## Formats

[`LogFormat`](@ref) selects the arrangement and what is shown. The default is
`log_format__tree`, with one key-value pair per line:

```@example logging
record(format) = PT.LogRecord(
    :info,
    "Propagation started",
    ["orbit" => :sso, "step" => 0.5];
    time = DateTime(2026, 1, 1, 12, 0, 1),
    source = "Main sim.jl:12",
    format,
)

pretty_terminal(record(PT.log_format__tree))
```

`log_format__inline` puts the pairs after the message, with a hanging indent when the
record is wrapped:

```@example logging
pretty_terminal(record(PT.log_format__inline))
```

`log_format__columns` uses fixed columns for time, level, source, and message:

```@example logging
pretty_terminal(record(PT.log_format__columns))
```

Other fields hide parts, change the time format, and relabel levels:

```@example logging
format = PT.LogFormat(;
    show_source  = true,
    time_format  = "yyyy-mm-dd HH:MM:SS",
    level_labels = [Logging.Info => "NOTE"],
    guides       = :rounded,
)

pretty_terminal(record(format))
```

## Values

A value that is an element is rendered as a nested block under its key. Any other value
uses its compact text representation, and values with several lines are indented under
the key:

```@example logging
pretty_terminal(
    PT.LogRecord(
        :info,
        "State",
        [
            "mode"   => :nominal,
            "matrix" => "1 0 0\n0 1 0\n0 0 1",
            "orbit"  => PT.KeyValue(["a" => "7000 km", "e" => 0.001]),
        ];
        time = 120.0,
    ),
)
```

## Logs in a dashboard

By default records are streamed: printed permanently above the live region. For a
dashboard, records can instead go to a [`LogBuffer`](@ref), a bounded queue that a
[`LogView`](@ref) shows as a pane with the latest records:

```@example logging
buffer = PT.LogBuffer(100)

with_logger(PT.PrettyLogger(stdout; buffer, time_source = () -> 12.5)) do
    for k in 1:8
        @info "Step $k done"
    end
end

pretty_terminal(
    PT.HStack(
        PT.Panel(PT.LogView(buffer; height = PT.Fixed(4)); title = "Log", width = PT.Fill()),
        PT.Panel(PT.KeyValue(["t" => "120 s", "dt" => "0.5 s"]); title = "Status", height = PT.Fill());
        gap = 1,
        width = PT.Fixed(60),
    ),
)
```

`LogView` is an immutable snapshot of the buffer, so the view of a live region creates a
new one for each frame (see [Live Output](@ref)). Records that scroll out of the pane are
lost unless they are also written elsewhere; teeing to a file logger is the recommended
pattern.

## A complete example

```julia
using PrettyTerminals
using Logging
import PrettyTerminals as PT

# Replace this structure and `step!` with your simulation.
mutable struct Simulation
    t::Float64         # ................................................... Time [s]
    altitude::Float64  # .............................................. Altitude [km]
end

function step!(sim::Simulation)
    sleep(0.005)
    sim.t        += 0.5
    sim.altitude -= 0.01
    return nothing
end

function status_panel(sim::Simulation)
    return PT.Panel(
        PT.KeyValue(["t" => sim.t, "altitude" => round(sim.altitude; digits = 2)]);
        title = "Status",
        width = PT.Fixed(32),
    )
end

n   = 1000
sim = Simulation(0.0, 700.0)
bar = PT.ProgressBar(; total = n, description = "Propagating")

with_logger(PT.PrettyLogger(; time_source = () -> sim.t)) do
    PT.live() do region
        PT.update!(() -> PT.VStack(status_panel(sim), bar), region)

        for k in 1:n
            step!(sim)

            # Printed above the live region, in the scrollback.
            k % 250 == 0 && @info "Checkpoint" k

            # Advance the bar, which also requests a draw of the region.
            PT.next!(bar)
        end
    end
end
```
