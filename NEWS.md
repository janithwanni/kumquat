# kumquat 2.0.0

## Breaking changes

* Points of interest are now given as data rows instead of row numbers.
  `kumquat()` takes `pois` as a data frame with one row per point of
  interest, and `generate_perturbations()` takes `poi` as a single-row data
  frame, so explanations can be made at points that are not in the training
  data. Replace `kumquat(model, data, 1)` with
  `kumquat(model, data, data[1, ])`.
* `generate_perturbations()` now defaults `predictors` to the columns of
  `poi` rather than of `data`.
* The `point_of_interest` element of each `kumquat()` result is now the data
  row of the point of interest rather than its row number.

## Diagnostics

* New `pinch_fidelity()` returns, for each point of interest, the proportion
  of perturbations on which the local surrogate agrees with the black-box
  model, optionally weighted by the perturbation weights.

## Tours of explanations

* New `make_kumquat_tour()` collects the neighbourhood (as a cube), the
  perturbations, the point of interest and the part of the surrogate's
  decision boundary inside the neighbourhood, scaled so that the
  neighbourhood is the unit cube. Perturbations where the surrogate disagrees
  with the black box are faded, and the tour starts looking along the normal
  of the boundary so that it first appears edge-on.
* New `animate_kumquat()` plays the tour with `tourr`, as a projection or a
  slice tour centred at the point of interest, on screen or to a GIF.
* New `explore_kumquat()` shows the tour as an interactive `detourr` widget.
* New vignette, `vignette("high-dimensional-tours")`, on looking at
  explanations with more than two features.

## Local models

* `kumquat()` gains `perturb_fun`, `weight_fun` and `surrogate_fun` arguments,
  so each step of the pipeline can be replaced by a user-written function.
  They default to `generate_perturbations()`, `kernel_weights()` (when
  `weighted = TRUE`) and `fit_local_model()`. Each step is called with named
  arguments, and a replacement only needs to accept the ones it uses. The
  output of each step is checked, so a replacement that returns the wrong
  shape gives an informative error.
* `kumquat()` now unbundles the model and predicts on the training data once,
  rather than once per point of interest.
* `plot_interest()` gains a `colours` argument. It defaults to the palette
  used for the benchmark datasets; `colours = NULL` restores the `ggplot2`
  default.
* `plot_interest()` now looks up the point of interest with its full name,
  `point_of_interest`, instead of relying on partial matching of `$poi`.
* Added `kernel_weights()` to weight perturbations by their distance from the point of interest using LIME's exponential kernel.
* `fit_local_model()` now labels surrogate predictions with the levels of the
  `pred` column when it is a factor or character vector. Previously the labels
  followed the order of `class_names`, so passing e.g. `unique(data$class)`
  could swap them. `class_names` is now only used for numeric (0/1) predictions.
* `fit_local_model()` gains a `weights` argument, and `kumquat()` gains `weighted`, `kernel_width` and `dist_fun` arguments to fit the local model with proximity weights.

## Documentation

* New vignette, `vignette("comparison_guide")`, comparing kumquat with lime.
* The Title and Description now follow the accompanying paper, and a repeated
  word ("Local Local") is removed.

# kumquat 1.1.0

* Added new test datasets and unit tests.
* Updated internal lime calculation methods.

# kumquat 1.0.0

* Initial CRAN submission.
