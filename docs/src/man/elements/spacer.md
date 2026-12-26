# Spacer

```@meta
CurrentModule = PrettyTerminals
```

```@setup spacer
using PrettyTerminals
import PrettyTerminals as PT
using StyledStrings
import StyledStrings: Face
```

[`Spacer`](@ref) is a blank area sized only by its layout, so a spacer without a size is
empty. A height makes blank lines in a vertical stack, and a width makes a gap in a
horizontal stack, which is flexible if the width is `Fill`:

```@example spacer
pretty_terminal(
    PT.Panel(
        PT.VStack(
            PT.HStack("left", PT.Spacer(; width = PT.Fill()), "right"; width = PT.Fill()),
            PT.Spacer(; height = PT.Fixed(1)),
            "below a blank line";
            width = PT.Fill(),
        );
        width = PT.Fixed(40),
    ),
)
```


See [`Spacer`](@ref) for the complete list of keywords.
