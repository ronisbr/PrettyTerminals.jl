# Special relativity in five minutes

Special relativity, published by Albert Einstein in 1905, describes how space and time are measured by observers that move at a constant velocity with respect to each other. It rests on two postulates:

1. the laws of physics are the same for all those observers;
2. the speed of light in vacuum, $c$, is the same for all of them.

Everything below follows from these two statements.

## The Lorentz factor

Almost every result contains the same quantity, the *Lorentz factor* of an object that moves with the speed $v$:

$$
\gamma = \frac{1}{\sqrt{1 - \beta^2}}, \quad \beta = \frac{v}{c}
$$

At everyday speeds, $\gamma$ is so close to 1 that nothing unusual is seen. It grows without limit as the speed approaches that of light:

![Lorentz factor as a function of the speed](figures/lorentz_factor.png "The Lorentz factor as a function of the speed")

The dashed line is the speed of light, and the two points are the values for half and for nine tenths of it, which are also in the table below.

| Object                     | $\beta$    | $\gamma$ |
|:---------------------------|:-----------|:---------|
| Airliner                   | 0.0000008  | 1.0000   |
| Parker Solar Probe         | 0.00064    | 1.0000   |
| Half of the speed of light | 0.5        | 1.1547   |
| Nine tenths of it          | 0.9        | 2.2942   |
| Proton in the LHC, 7 TeV   | 0.99999999 | 7461     |

## Time and length

A clock that moves with respect to an observer runs slow. If the clock measures the interval $\Delta t_0$ between two of its own ticks, the observer measures

$$
\Delta t = \gamma \Delta t_0
$$

This is *time dilation*. In the same way, an object with the length $L_0$ at rest is shorter along the direction of its motion:

$$
L = \frac{L_0}{\gamma}
$$

This is *length contraction*.

!!! note
    Muons created in the upper atmosphere live for only 2.2 microseconds on average. They reach the ground because, at $\beta = 0.998$, their lifetime measured from the ground is about 16 times longer.

## The Lorentz transformation

An event has the coordinates $(t, x)$ for one observer. For a second observer that moves with the speed $v$ along $x$, the same event has the coordinates

$$
t' = \gamma \left( t - \frac{v x}{c^2} \right)
$$

$$
x' = \gamma (x - v t)
$$

The two observers do not agree on which events happen at the same time. This is seen in a spacetime diagram, in which the horizontal axis is $x$ and the vertical one is $ct$:

![Spacetime diagram](figures/spacetime.png "Axes of two observers in a spacetime diagram")

The frame of the plot is the pair of axes of the observer at rest, and the two solid lines are the axes of an observer with $\beta = 0.5$: its time axis and its space axis lean toward the path of a light ray, which is the dashed line, by the same angle. The two points are events that happen at the same time for the moving observer, but not for the one at rest.

## What everyone agrees on

The observers measure different times and distances between two events, but they all obtain the same *spacetime interval*:

$$
s^2 = c^2 \Delta t^2 - \Delta x^2
$$

## Energy and momentum

The energy $E$ and the momentum $p$ of an object with the mass $m$ are

$$
E = \gamma m c^2, \quad p = \gamma m v
$$

and they are related by

$$
E^2 = (p c)^2 + (m c^2)^2
$$

For an object at rest, $p = 0$, and this becomes the most famous equation of physics: $E = m c^2$.

> The velocity of light in our theory plays the part, physically, of an infinitely great velocity. — *Albert Einstein, 1905*
