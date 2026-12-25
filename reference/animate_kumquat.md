# Animate a kumquat explanation with a tour

Plays a tour of a
[`make_kumquat_tour()`](https://janithwanni.github.io/kumquat/reference/make_kumquat_tour.md)
object with `tourr`, either as a projection (`display = "xy"`) or as a
slice tour (`display = "slice"`).

## Usage

``` r
animate_kumquat(
  tour,
  tour_path = NULL,
  display = c("xy", "slice"),
  gif_file = NULL,
  frames = 100,
  half_range = NULL,
  v_rel = NULL,
  width = 480,
  height = 480,
  ...
)
```

## Arguments

- tour:

  A `kumquat_tour` from
  [`make_kumquat_tour()`](https://janithwanni.github.io/kumquat/reference/make_kumquat_tour.md).

- tour_path:

  A `tourr` tour path. Defaults to a local tour around the view that
  looks along the normal of the decision boundary.

- display:

  `"xy"` for a projection tour or `"slice"` for a slice tour.

- gif_file:

  Optional path of a GIF to write instead of animating on screen.
  Requires the `gifski` package.

- frames:

  Number of frames.

- half_range:

  Half range of the plotting area, passed to the display.

- v_rel:

  Relative volume of the slice, passed to
  [`tourr::display_slice()`](https://ggobi.github.io/tourr/reference/display_slice.html).

- width, height:

  Size in pixels of the GIF frames.

- ...:

  Passed to
  [`tourr::display_xy()`](https://ggobi.github.io/tourr/reference/display_xy.html)
  or
  [`tourr::display_slice()`](https://ggobi.github.io/tourr/reference/display_slice.html).

## Value

The path of the GIF when `gif_file` is given, otherwise the tour history
from
[`tourr::animate()`](https://ggobi.github.io/tourr/reference/animate.html),
invisibly.

## Details

A projection tour shows the whole neighbourhood, but the regular grid of
perturbations piles up in projection. The slice tour is centred at the
point of interest: perturbations close to the section through it are
drawn large and the rest small, so it shows the black-box boundary and
the surrogate near the point being explained.

## Examples

``` r
# \donttest{
data(d_vertical)
set.seed(1)
d <- d_vertical
d$z <- runif(nrow(d), -1, 1)
rfmodel <- randomForest::randomForest(class ~ x + y + z, data = d)
ks <- kumquat(
  bundle::bundle(rfmodel),
  d,
  data.frame(x = 0.28, y = 0, z = 0),
  step = 0.02,
  predictor_vars = c("x", "y", "z"),
  nfolds = 5,
  class_names = levels(d$class)
)
#> INFO [2026-12-25 07:41:10] Picking kumquats for row: 1
tour <- make_kumquat_tour(ks)
animate_kumquat(tour, gif_file = tempfile(fileext = ".gif"), frames = 20)
#> Using half_range 0.87
animate_kumquat(
  tour,
  display = "slice",
  gif_file = tempfile(fileext = ".gif"),
  frames = 20
)
#> Using half_range 0.87
#> Using v_rel=0.087, corresponding to a cutoff h=0.087
#> Warning: NaNs produced
#> Warning: NaNs produced
#> Warning: NaNs produced
#> Warning: NaNs produced
#> Warning: NaNs produced
# }
```
