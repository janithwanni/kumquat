# Build a tour of a kumquat explanation

Collects everything needed to look at a local explanation in more than
two dimensions: the neighbourhood as a cube, the perturbations, the
point of interest and the part of the surrogate's decision boundary (a
hyperplane) that lies inside the neighbourhood.

## Usage

``` r
make_kumquat_tour(
  kq,
  id = 1,
  cols = NULL,
  radius = NULL,
  max_points = 2500,
  palette = NULL,
  disagree_alpha = 0.2,
  show_plane = TRUE,
  show_train = FALSE,
  cube_colour = "grey60",
  plane_colour = "black"
)
```

## Arguments

- kq:

  The result of
  [`kumquat()`](https://janithwanni.github.io/kumquat/reference/kumquat.md),
  or a single element of it.

- id:

  Which point of interest to show.

- cols:

  Feature columns to tour. Defaults to all predictors. Features left out
  are fixed at the point of interest.

- radius:

  Optional radius of the neighbourhood. Defaults to the range of the
  perturbations.

- max_points:

  Maximum number of perturbations included. Perturbations where the
  surrogate disagrees with the black box are kept first, up to half of
  `max_points`; the rest are sampled from those where it agrees.

- palette:

  Optional colours for the predicted classes, unnamed or named by class.

- disagree_alpha:

  Opacity of the perturbations where the surrogate disagrees with the
  black box.

- show_plane:

  Whether to draw the surrogate's decision boundary.

- show_train:

  Whether to add the training points inside the neighbourhood as hollow
  grey points.

- cube_colour, plane_colour:

  Colours of the neighbourhood cube and of the decision boundary.

## Value

An object of class `kumquat_tour` to pass to
[`animate_kumquat()`](https://janithwanni.github.io/kumquat/reference/animate_kumquat.md)
or
[`explore_kumquat()`](https://janithwanni.github.io/kumquat/reference/explore_kumquat.md).
Its `basis` element is the `p x 2` start projection (rows in the order
of `cols`), which can be used to start other tours, e.g.
`tourr::local_tour(tour$basis)`.

## Details

Perturbations are coloured by the black-box prediction. Those where the
surrogate disagrees with the black box are faded, so the fidelity of the
surrogate is visible in every frame. Everything is scaled so that the
neighbourhood is the unit cube. The start basis looks along the normal
of the hyperplane, so the local boundary first appears edge-on as a
line, as in the two-dimensional plots.

## Examples

``` r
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
#> INFO [2026-12-17 14:47:19] Picking kumquats for row: 1
tour <- make_kumquat_tour(ks, id = 1)
tour$basis
#>      [,1] [,2]
#> [1,]    1    0
#> [2,]    0    1
#> [3,]    0    0
```
