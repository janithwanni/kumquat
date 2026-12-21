#' Extract and Combine Feature Importances from Kumquat Objects
#'
#' `pinch_importance()` extracts feature importance values from
#' kumquats and combines them into a single data frame.
#'
#' @param kumquats A result from a call to `make_kumquats`
#'
#' @return A `data.frame` where each row corresponds to the feature
#'   importances extracted from one kumquat object. Column names represent
#'   feature names.
#'
#'
#' @examplesIf rlang::is_installed(c("randomForest", "bundle"))
#' data(d_vertical)
#' rfmodel <- randomForest::randomForest(
#'  class ~ x + y,
#'  data = d_vertical
#' )
#' # Bundle model up
#' rfmodel_bundled <- bundle::bundle(rfmodel)
#' ks <- kumquat(
#'  rfmodel_bundled,
#'  d_vertical,
#'   d_vertical[1,],
#'   class_names = unique(d_vertical$class)
#' )
#' imps <- pinch_importance(ks)
#' @export
pinch_importance <- function(kumquats) {
  lapply(kumquats, \(x) {
    x$local_model$importances |>
      as.matrix() |>
      t() |>
      as.data.frame()
  }) |>
    dplyr::bind_rows()
}

#' Fidelity of the Local Surrogates of Kumquat Objects
#'
#' `pinch_fidelity()` measures how well each local surrogate reproduces the
#' black-box model: the proportion of perturbations on which the class
#' predicted by the surrogate (`local_model$glm_predictions`) agrees with the
#' class predicted by the black-box model (`perturbations$pred`).
#'
#' @param kumquats A result from a call to [kumquat()].
#' @param weighted If `TRUE`, each perturbation counts with its weight
#'   (`local_model$weights`), so agreement near the point of interest matters
#'   more. Explanations without weights are treated as equally weighted.
#'
#' @return A numeric vector with one value between 0 and 1 per point of
#'   interest; 1 means the surrogate agrees with the black-box model on every
#'   perturbation.
#'
#' @examplesIf rlang::is_installed(c("randomForest", "bundle"))
#' data(d_vertical)
#' rfmodel <- randomForest::randomForest(class ~ x + y, data = d_vertical)
#' ks <- kumquat(
#'   bundle::bundle(rfmodel),
#'   d_vertical,
#'   data.frame(x = 0.3, y = 0),
#'   class_names = levels(d_vertical$class)
#' )
#' pinch_fidelity(ks)
#' @export
pinch_fidelity <- function(kumquats, weighted = FALSE) {
  vapply(kumquats, \(x) {
    pred <- as.character(x$perturbations$pred)
    surrogate <- rep_len(as.character(x$local_model$glm_predictions), length(pred))
    w <- x$local_model$weights
    if (!weighted || is.null(w)) w <- rep(1, length(pred))
    sum(w * (surrogate == pred)) / sum(w)
  }, numeric(1))
}

pinch_glm_models <- function(kumquats) {}

pinch_glm_predictions <- function(kumquats) {}
