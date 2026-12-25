# Fidelity of the Local Surrogates of Kumquat Objects

`pinch_fidelity()` measures how well each local surrogate reproduces the
black-box model: the proportion of perturbations on which the class
predicted by the surrogate (`local_model$glm_predictions`) agrees with
the class predicted by the black-box model (`perturbations$pred`).

## Usage

``` r
pinch_fidelity(kumquats, weighted = FALSE)
```

## Arguments

- kumquats:

  A result from a call to
  [`kumquat()`](https://janithwanni.github.io/kumquat/reference/kumquat.md).

- weighted:

  If `TRUE`, each perturbation counts with its weight
  (`local_model$weights`), so agreement near the point of interest
  matters more. Explanations without weights are treated as equally
  weighted.

## Value

A numeric vector with one value between 0 and 1 per point of interest; 1
means the surrogate agrees with the black-box model on every
perturbation.

## Examples

``` r
data(d_vertical)
rfmodel <- randomForest::randomForest(class ~ x + y, data = d_vertical)
ks <- kumquat(
  bundle::bundle(rfmodel),
  d_vertical,
  data.frame(x = 0.3, y = 0),
  class_names = levels(d_vertical$class)
)
#> INFO [2026-12-25 07:41:18] Picking kumquats for row: 1
pinch_fidelity(ks)
#> [1] 1
```
