# Seeing kumquat explanations in high dimensions

With two features, a kumquat explanation can be drawn directly: the
perturbations fill a square around the point of interest, and the local
surrogate’s decision boundary is a line through that square
([`plot_interest()`](https://janithwanni.github.io/kumquat/reference/plot_interest.md)).
With more features the same picture still exists, but it lives in $`p`$
dimensions. This vignette shows how to look at it with tours, using
[`make_kumquat_tour()`](https://janithwanni.github.io/kumquat/reference/make_kumquat_tour.md),
[`animate_kumquat()`](https://janithwanni.github.io/kumquat/reference/animate_kumquat.md)
and
[`explore_kumquat()`](https://janithwanni.github.io/kumquat/reference/explore_kumquat.md).

## The geometry of an explanation

For a point of interest $`\boldsymbol{x}_0`$ with $`p`$ features, an
explanation made by
[`kumquat()`](https://janithwanni.github.io/kumquat/reference/kumquat.md)
has three geometric parts:

- **The neighbourhood** is the cube
  $`[\boldsymbol{x}_0 - r, \boldsymbol{x}_0 + r]`$.
  [`generate_perturbations()`](https://janithwanni.github.io/kumquat/reference/generate_perturbations.md)
  fills it with a regular grid of $`(2r/\delta + 1)^p`$ perturbations,
  each labelled by the black-box model.
- **The explanation** is the decision boundary of the lasso logistic
  surrogate, the hyperplane
  $`\{\boldsymbol{x} : \beta_0 + \boldsymbol{\beta}^\top \boldsymbol{x} = 0\}`$.
- **The importances** are the coefficients $`\boldsymbol{\beta}`$, which
  form the normal vector of that hyperplane. A large $`|\beta_j|`$ means
  the boundary is steep along feature $`j`$; $`\beta_j = 0`$ means the
  boundary is parallel to that feature’s axis.

How faithful the explanation is shows up as perturbations on the wrong
side of the hyperplane: places where the surrogate and the black box
disagree.

A tour shows this geometry as a sequence of two-dimensional projections
that move smoothly between views. kumquat draws the cube as a wireframe,
the part of the hyperplane inside it as a black wireframe, the point of
interest as a cross, and the perturbations coloured by the black-box
prediction. A perturbation is faded when the surrogate disagrees with
the black box.

``` r

library(kumquat)

# kumquat logs one line per point of interest; keep the output quiet
logger::log_threshold(logger::WARN)
set.seed(2026)

# Write a tour to a small GIF in the chunk's figure directory, so that both
# R CMD build and pkgdown find it after knitting
show_gif <- function(tour, ..., frames = 24) {
  f <- knitr::fig_path(".gif")
  dir.create(dirname(f), recursive = TRUE, showWarnings = FALSE)
  utils::capture.output(suppressWarnings(
    animate_kumquat(tour, gif_file = f, frames = frames,
                    width = 300, height = 300, ...)
  ))
  knitr::include_graphics(f)
}
```

## An oblique boundary with noise features

`d_oblique` has class `A` above the line $`y = 0.1 + 1.4x`$ and class
`B` below it. Adding three noise features gives a five-dimensional
problem in which only `x` and `y` matter, with `x` mattering more than
`y`.

``` r

d <- d_oblique
d$n1 <- runif(nrow(d), -1, 1)
d$n2 <- runif(nrow(d), -1, 1)
d$n3 <- runif(nrow(d), -1, 1)
vars <- c("x", "y", "n1", "n2", "n3")

rf <- randomForest::randomForest(class ~ ., data = d)
```

The point of interest lies just above the boundary. The grid step is
coarser than the default: with five features, a step of 0.025 already
gives $`9^5 = 59\,049`$ perturbations.

``` r

poi <- data.frame(x = 0, y = 0.12, n1 = 0, n2 = 0, n3 = 0)
ks <- kumquat(
  bundle::bundle(rf),
  d,
  poi,
  radius = 0.1,
  step = 0.025,
  predictor_vars = vars,
  nfolds = 5,
  class_names = levels(d$class)
)
ks[[1]]$local_model$importances
#>         x         y        n1        n2        n3 
#>  173.9188 -115.5262    0.0000    0.0000    0.0000
```

The lasso sets the coefficients of the noise features to zero, and the
ratio of the `x` and `y` coefficients is close to the true slope of 1.4.

## Building a tour

[`make_kumquat_tour()`](https://janithwanni.github.io/kumquat/reference/make_kumquat_tour.md)
collects everything a tour needs for one point of interest.

``` r

tour <- make_kumquat_tour(ks, id = 1, max_points = 1500)
tour
#> <kumquat_tour> 5 features, 1500 perturbations
```

All coordinates are rescaled so that the neighbourhood becomes the unit
cube, with the point of interest at its centre. The neighbourhood is a
cube, so every feature is scaled by the same factor, which keeps angles
and the relative sizes of the coefficients unchanged. The surrogate’s
boundary in these coordinates, and the cube it was taken from, are
stored with the tour:

``` r

tour$hyperplane$normal
#>          x          y         n1         n2         n3 
#>  0.8329768 -0.5533079  0.0000000  0.0000000  0.0000000
tour$bounds
#> $lower
#>     x     y    n1    n2    n3 
#> -0.10  0.02 -0.10 -0.10 -0.10 
#> 
#> $upper
#>    x    y   n1   n2   n3 
#> 0.10 0.22 0.10 0.10 0.10
```

With 59 049 perturbations a tour would be slow and crowded, so
`max_points` keeps a subsample. Perturbations where the surrogate
disagrees with the black box are kept first, because they carry the
information about fidelity, but they fill at most half of the sample so
that the rest of the neighbourhood stays visible. Here the surrogate
disagrees with the black box on about 4% of the perturbations, which is
still more than 2 000 points:

``` r

mean(ks[[1]]$local_model$glm_predictions != ks[[1]]$perturbations$pred)
#> [1] 0.03703704
```

`tour$basis` is the starting projection. Its first direction is the
normal of the hyperplane; its second is the next most important feature
axis. In this view the boundary is seen edge-on, as a line, just as in a
two-dimensional plot:

``` r

round(tour$basis, 3)
#>        [,1]  [,2]
#> [1,]  0.833 0.553
#> [2,] -0.553 0.833
#> [3,]  0.000 0.000
#> [4,]  0.000 0.000
#> [5,]  0.000 0.000
```

## Projection tour

[`animate_kumquat()`](https://janithwanni.github.io/kumquat/reference/animate_kumquat.md)
plays the tour with `tourr`. By default it starts at `tour$basis` and
runs a local tour that rocks back and forth within $`\pi/4`$ of that
view. Set `gif_file` to write a GIF instead of animating on screen.

``` r

animate_kumquat(tour)                                  # on screen
animate_kumquat(tour, gif_file = "oblique.gif")        # to a file
```

![](high-dimensional-tours_files/figure-html/xy-gif-1.gif)

The first frame shows the boundary edge-on, with the two classes on
either side. As the view turns away from the normal, the black wireframe
opens up into the four-dimensional polytope that the hyperplane cuts out
of the cube, and the classes start to overlap in projection. The axis
glyph in the corner shows how each feature is oriented. The noise
features have zero coefficients, so the edge-on view lies in the plane
of `x` and `y`, and the noise features point straight out of the screen.

## Slice tour

The perturbations form a regular grid, and the projection of a grid
piles many points on top of each other, so the colours at any one place
in a projection mix points from far apart in the hidden directions. A
slice tour avoids this. With `display = "slice"`, only the perturbations
close to the two-dimensional section through the point of interest are
drawn large; the rest are drawn as small dots.

``` r

animate_kumquat(tour, display = "slice")
```

![](high-dimensional-tours_files/figure-html/slice-gif-1.gif)

The large points show the black-box classes *at* the point of interest
rather than averaged over the noise dimensions. `v_rel` sets the
thickness of the slice. Larger values include more points but blur the
section; smaller values give a sharper but sparser picture.

``` r

animate_kumquat(tour, display = "slice", v_rel = 0.05)
```

## Choosing the tour path

Any `tourr` tour path can be used. Paths other than the local tour start
at the edge-on view, so a grand tour first shows the boundary edge-on
and then wanders through random projections of all five features:

``` r

animate_kumquat(tour, tour_path = tourr::grand_tour())
```

A narrower local tour stays closer to the edge-on view, which helps when
the boundary only needs to be checked from nearby angles:

``` r

animate_kumquat(tour, tour_path = tourr::local_tour(tour$basis, angle = pi / 8))
```

`frames` controls the length of the animation, and `half_range` fixes
the plotting area so that the scale does not change from frame to frame.

## Interactive exploration

[`explore_kumquat()`](https://janithwanni.github.io/kumquat/reference/explore_kumquat.md)
shows the same tour as a `detourr` widget, which can be paused, rewound
and hovered over. It needs the `detourr` package.

``` r

explore_kumquat(tour, display = "slice")
```

`display = "scatter"` gives a projection tour instead, and `tour_path`,
`max_bases` and `size` control the path, its length and the point size.

## Customising the tour

[`make_kumquat_tour()`](https://janithwanni.github.io/kumquat/reference/make_kumquat_tour.md)
has several arguments to change what is drawn.

- **`cols`** restricts the tour to some features. The others are fixed
  at the point of interest, so the hyperplane drawn is the slice of the
  surrogate’s boundary through $`\boldsymbol{x}_0`$. Touring only the
  features with non-zero importance is a useful first step when $`p`$ is
  large.
- **`palette`** sets the class colours, either unnamed or named by
  class.
- **`disagree_alpha`** sets how strongly disagreeing perturbations are
  faded. Setting it to 1 turns the fading off.
- **`show_train = TRUE`** adds the training points that fall inside the
  neighbourhood as hollow grey circles.
- **`show_plane = FALSE`** hides the hyperplane, leaving only the black
  box’s view of the neighbourhood.
- **`radius`** fixes the size of the cube. By default it is the range of
  the perturbations, which also works for neighbourhoods made by a
  custom `perturb_fun`.
- **`cube_colour`** and **`plane_colour`** change the wireframe colours.

``` r

tour_xy <- make_kumquat_tour(
  ks,
  cols = c("x", "y", "n1"),
  palette = c(A = "#1B9E77", B = "#D95F02"),
  disagree_alpha = 0.1,
  show_train = TRUE,
  max_points = 1500
)
tour_xy
#> <kumquat_tour> 3 features, 1500 perturbations
```

## When the surrogate is wrong

A single hyperplane cannot follow a bent boundary. In `d_multi` the
boundary bends at $`(-0.5, -0.3)`$, where a horizontal segment meets a
slanted one. Explaining a point at that corner, with one noise feature
added, shows many perturbations on the wrong side of the surrogate’s
boundary.

``` r

dm <- d_multi
dm$n1 <- runif(nrow(dm), -1, 1)
rf_multi <- randomForest::randomForest(class ~ ., data = dm)

ks_multi <- kumquat(
  bundle::bundle(rf_multi),
  dm,
  data.frame(x = -0.5, y = -0.3, n1 = 0),
  radius = 0.2,
  step = 0.02,
  predictor_vars = c("x", "y", "n1"),
  nfolds = 5,
  class_names = levels(dm$class)
)
tour_multi <- make_kumquat_tour(ks_multi, disagree_alpha = 0.15)

# share of perturbations where the surrogate disagrees with the black box
lm_multi <- ks_multi[[1]]$local_model
mean(lm_multi$glm_predictions != ks_multi[[1]]$perturbations$pred)
#> [1] 0.06889105
```

![](high-dimensional-tours_files/figure-html/multi-gif-1.gif)

The faded points form a band beside the surrogate’s boundary, where the
black-box boundary bends away from it. The hyperplane averages the two
directions of the bent boundary, so near the corner it puts some
perturbations on the wrong side. Reducing `radius` makes the
neighbourhood more local and shrinks this band.

## When there is no boundary

If every perturbation gets the same prediction, the surrogate is not
fitted and there is no boundary to draw.
[`make_kumquat_tour()`](https://janithwanni.github.io/kumquat/reference/make_kumquat_tour.md)
warns and tours only the cube and the perturbations, starting from the
plane of the first two features.

``` r

ks_far <- kumquat(
  bundle::bundle(rf),
  d,
  data.frame(x = 0.8, y = -0.8, n1 = 0, n2 = 0, n3 = 0),
  radius = 0.1,
  step = 0.05,
  predictor_vars = vars,
  class_names = levels(d$class)
)
tour_far <- make_kumquat_tour(ks_far)
#> Warning in make_kumquat_tour(ks_far): The surrogate has no decision boundary
#> (all predictions agree)
tour_far
#> <kumquat_tour> 5 features, 2500 perturbations, no decision boundary
```

## Summary

| Function | Purpose | Key arguments |
|----|----|----|
| [`make_kumquat_tour()`](https://janithwanni.github.io/kumquat/reference/make_kumquat_tour.md) | Collect the cube, hyperplane, point of interest and perturbations for one explanation | `id`, `cols`, `radius`, `max_points`, `palette`, `disagree_alpha`, `show_plane`, `show_train` |
| [`animate_kumquat()`](https://janithwanni.github.io/kumquat/reference/animate_kumquat.md) | Play a projection or slice tour on screen or write a GIF | `display`, `tour_path`, `gif_file`, `frames`, `v_rel`, `half_range`, `width`, `height` |
| [`explore_kumquat()`](https://janithwanni.github.io/kumquat/reference/explore_kumquat.md) | Interactive `detourr` widget | `display`, `tour_path`, `max_bases`, `size` |

The start basis in `tour$basis` can also be passed to any `tourr`
function, for example `tourr::local_tour(tour$basis)`. Its rows follow
`tour$cols`.
