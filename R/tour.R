# Geometry of a kumquat explanation ----------------------------------------
#
# A kumquat explanation has three geometric parts: the neighbourhood (an axis
# parallel box around the point of interest, the unit cube after rescaling),
# the perturbations filling it, and the local surrogate's decision boundary,
# the hyperplane b0 + b'x = 0 whose normal vector b holds the importances.

#' Pick a single explanation out of a `kumquat()` result
#' @keywords internal
#' @noRd
kq_element <- function(kq, id = 1) {
  if (is.list(kq) && !is.null(kq$perturbations) && !is.null(kq$local_model)) {
    return(kq)
  }
  if (!is.list(kq) || length(kq) == 0) {
    stop("kq must be the result of kumquat()")
  }
  if (length(id) != 1 || id < 1 || id > length(kq)) {
    stop("id must be a single number between 1 and ", length(kq))
  }
  kq[[id]]
}

#' Surrogate decision boundary of one explanation
#'
#' Features of the surrogate that are not in `cols` are fixed at the point of
#' interest, giving the boundary in the slice through the point of interest.
#'
#' @return `NULL` when there is no fitted surrogate or all coefficients are
#'   zero, otherwise a list with `beta0`, `beta` and the unit `normal`.
#' @keywords internal
#' @noRd
kq_hyperplane <- function(kq_i, cols = NULL) {
  lm <- kq_i$local_model
  cm <- lm$coef_mat
  if (is.null(lm$model) || is.null(cm)) {
    return(NULL)
  }
  coefs <- stats::setNames(as.numeric(cm[, 1]), rownames(cm))
  beta0 <- coefs[["(Intercept)"]]
  beta <- coefs[names(coefs) != "(Intercept)"]
  if (is.null(cols)) {
    cols <- names(beta)
  }
  if (!all(cols %in% names(beta))) {
    stop("All cols must be predictors of the local model")
  }
  others <- setdiff(names(beta), cols)
  if (length(others) > 0) {
    x0 <- unlist(kq_i$point_of_interest[1, others, drop = FALSE])
    beta0 <- beta0 + sum(beta[others] * x0)
  }
  beta <- beta[cols]
  if (all(beta == 0)) {
    return(NULL)
  }
  list(beta0 = beta0, beta = beta, normal = beta / sqrt(sum(beta^2)))
}

#' Lower and upper limits of the neighbourhood
#'
#' Uses `x0 +/- radius` when `radius` is given, otherwise the range of the
#' perturbations, which also covers neighbourhoods from a custom `perturb_fun`.
#' @keywords internal
#' @noRd
kq_bounds <- function(kq_i, cols, radius = NULL) {
  if (!is.null(radius)) {
    x0 <- unlist(kq_i$point_of_interest[1, cols, drop = FALSE])
    lower <- x0 - radius
    upper <- x0 + radius
  } else {
    X <- as.matrix(kq_i$perturbations[, cols, drop = FALSE])
    lower <- apply(X, 2, min)
    upper <- apply(X, 2, max)
  }
  list(lower = stats::setNames(as.numeric(lower), cols),
       upper = stats::setNames(as.numeric(upper), cols))
}

#' Rescale columns so that the neighbourhood becomes the unit cube
#' @keywords internal
#' @noRd
kq_scale <- function(data, lower, upper) {
  cols <- names(lower)
  width <- upper - lower
  width[width == 0] <- 1
  X <- as.matrix(as.data.frame(data)[, cols, drop = FALSE])
  X <- sweep(sweep(X, 2, lower, "-"), 2, width, "/")
  colnames(X) <- cols
  X
}

#' Express a hyperplane in the coordinates of the unit cube
#'
#' With `x = lower + width * u`, `b0 + b'x = (b0 + b'lower) + (b * width)'u`.
#' @keywords internal
#' @noRd
kq_scale_hyperplane <- function(hp, lower, upper) {
  width <- upper - lower
  width[width == 0] <- 1
  beta <- hp$beta * width
  list(
    beta0 = hp$beta0 + sum(hp$beta * lower),
    beta = beta,
    normal = beta / sqrt(sum(beta^2))
  )
}

#' Vertices and edges of the unit cube
#' @keywords internal
#' @noRd
cube_wireframe <- function(p) {
  cube <- geozoo::cube.iterate(p = p)
  list(
    points = unname(as.matrix(cube$points)),
    edges = unname(as.matrix(cube$edges))
  )
}

#' Where a hyperplane cuts the unit cube
#'
#' The vertices are the points where the hyperplane crosses the edges of the
#' cube. Two of them are joined when their cube edges lie on a common
#' two-dimensional face, since a hyperplane cuts each such face in a segment.
#'
#' @param beta0,beta Hyperplane `beta0 + beta'u = 0` in unit cube coordinates.
#' @param cube Output of `cube_wireframe()`.
#' @return `NULL` if the hyperplane misses the cube, otherwise a list with
#'   `points` (one row per vertex) and `edges` (rows of `points`).
#' @keywords internal
#' @noRd
hyperplane_wireframe <- function(beta0, beta, cube = cube_wireframe(length(beta))) {
  V <- cube$points
  E <- cube$edges
  h <- as.numeric(beta0 + V %*% beta)
  # Vertices on the hyperplane are nudged to one side so that the cut stays
  # well defined; the crossing points then land on those vertices.
  h[abs(h) < 1e-12] <- 1e-12

  crosses <- h[E[, 1]] * h[E[, 2]] < 0
  if (!any(crosses)) {
    return(NULL)
  }
  E <- E[crosses, , drop = FALSE]
  hu <- h[E[, 1]]
  hv <- h[E[, 2]]
  t <- hu / (hu - hv)
  U <- V[E[, 1], , drop = FALSE]
  W <- V[E[, 2], , drop = FALSE]
  points <- U + t * (W - U)

  # Each cube edge is described by the coordinate that varies along it and
  # the values of the others (its endpoint with that coordinate at 0).
  free <- apply(W != U, 1, which)
  base <- pmin(U, W)

  m <- nrow(points)
  pairs <- list()
  if (m > 1) {
    for (a in seq_len(m - 1)) {
      for (b in (a + 1):m) {
        k <- unique(c(free[a], free[b]))
        ba <- base[a, ]
        bb <- base[b, ]
        ba[k] <- 0
        bb[k] <- 0
        face <- union(k, which(ba != bb))
        if (length(face) == 2) {
          pairs[[length(pairs) + 1]] <- c(a, b)
        }
      }
    }
  }
  edges <- if (length(pairs) > 0) {
    do.call(rbind, pairs)
  } else {
    matrix(integer(0), ncol = 2)
  }
  list(points = points, edges = edges)
}

#' Projection that shows the hyperplane edge on
#'
#' The first direction is the normal of the hyperplane. The second is the
#' feature axis with the next largest coefficient, made orthogonal to the
#' first, so that the boundary appears as a vertical line.
#' @keywords internal
#' @noRd
kq_normal_basis <- function(normal, cols = names(normal)) {
  p <- length(normal)
  P1 <- as.numeric(normal) / sqrt(sum(normal^2))
  P2 <- NULL
  top <- which.max(abs(P1))
  # Point the view along the main feature's positive direction
  P1 <- P1 * sign(P1[top])
  for (j in setdiff(order(abs(P1), decreasing = TRUE), top)) {
    e <- rep(0, p)
    e[j] <- 1
    v <- e - sum(e * P1) * P1
    if (sqrt(sum(v^2)) > 1e-8) {
      P2 <- v / sqrt(sum(v^2))
      break
    }
  }
  basis <- cbind(P1, P2)
  dimnames(basis) <- list(cols, c("P1", "P2"))
  basis
}

# Tours ---------------------------------------------------------------------

#' Build a tour of a kumquat explanation
#'
#' Collects everything needed to look at a local explanation in more than two
#' dimensions: the neighbourhood as a cube, the perturbations, the point of
#' interest and the part of the surrogate's decision boundary (a hyperplane)
#' that lies inside the neighbourhood.
#'
#' Perturbations are coloured by the black-box prediction. Those where the
#' surrogate disagrees with the black box are faded, so the fidelity of the
#' surrogate is visible in every frame. Everything is scaled so that the
#' neighbourhood is the unit cube. The start basis looks along the normal of
#' the hyperplane, so the local boundary first appears edge-on as a line, as
#' in the two-dimensional plots.
#'
#' @param kq The result of [kumquat()], or a single element of it.
#' @param id Which point of interest to show.
#' @param cols Feature columns to tour. Defaults to all predictors. Features
#'   left out are fixed at the point of interest.
#' @param radius Optional radius of the neighbourhood. Defaults to the range of
#'   the perturbations.
#' @param max_points Maximum number of perturbations included. Perturbations
#'   where the surrogate disagrees with the black box are kept first, up to
#'   half of `max_points`; the rest are sampled from those where it agrees.
#' @param palette Optional colours for the predicted classes, unnamed or named
#'   by class.
#' @param disagree_alpha Opacity of the perturbations where the surrogate
#'   disagrees with the black box.
#' @param show_plane Whether to draw the surrogate's decision boundary.
#' @param show_train Whether to add the training points inside the
#'   neighbourhood as hollow grey points.
#' @param cube_colour,plane_colour Colours of the neighbourhood cube and of the
#'   decision boundary.
#'
#' @return An object of class `kumquat_tour` to pass to [animate_kumquat()] or
#'   [explore_kumquat()]. Its `basis` element is the `p x 2` start projection
#'   (rows in the order of `cols`), which can be used to start other tours,
#'   e.g. `tourr::local_tour(tour$basis)`.
#' @examplesIf rlang::is_installed(c("randomForest", "bundle"))
#' data(d_vertical)
#' set.seed(1)
#' d <- d_vertical
#' d$z <- runif(nrow(d), -1, 1)
#' rfmodel <- randomForest::randomForest(class ~ x + y + z, data = d)
#' ks <- kumquat(
#'   bundle::bundle(rfmodel),
#'   d,
#'   data.frame(x = 0.28, y = 0, z = 0),
#'   step = 0.02,
#'   predictor_vars = c("x", "y", "z"),
#'   nfolds = 5,
#'   class_names = levels(d$class)
#' )
#' tour <- make_kumquat_tour(ks, id = 1)
#' tour$basis
#' @export
make_kumquat_tour <- function(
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
) {
  kq_i <- kq_element(kq, id)
  if (is.null(cols)) {
    cols <- setdiff(names(kq_i$perturbations), "pred")
    if (!is.null(names(kq_i$local_model$importances))) {
      cols <- names(kq_i$local_model$importances)
    }
  }
  p <- length(cols)
  if (p < 2) {
    stop("At least two features are needed for a tour")
  }

  b <- kq_bounds(kq_i, cols, radius)
  hp <- kq_hyperplane(kq_i, cols)
  hp_unit <- if (is.null(hp)) NULL else kq_scale_hyperplane(hp, b$lower, b$upper)
  if (is.null(hp_unit)) {
    warning("The surrogate has no decision boundary (all predictions agree)")
  }

  # Perturbations and their agreement with the surrogate
  perturbs <- kq_i$perturbations
  pred <- as.character(perturbs$pred)
  glm_pred <- as.character(kq_i$local_model$glm_predictions)
  if (length(glm_pred) == 1) {
    glm_pred <- rep(glm_pred, length(pred))
  }
  agree <- glm_pred == pred

  keep <- seq_along(pred)
  if (length(keep) > max_points) {
    # Disagreements are kept first, but fill at most half of the sample so
    # that the rest of the neighbourhood stays visible
    dis <- which(!agree)
    agr <- which(agree)
    n_dis <- min(length(dis), max(floor(max_points / 2), max_points - length(agr)))
    keep <- c(sample_idx(dis, n_dis), sample_idx(agr, max_points - n_dis))
    keep <- sort(keep)
  }

  classes <- levels(as.factor(kq_i$perturbations$pred))
  if (show_train) {
    classes <- union(classes, levels(as.factor(kq_i$train_data$pred)))
  }
  if (is.null(palette)) {
    palette <- grDevices::hcl.colors(max(length(classes), 2), "Dark 3")
  }
  if (is.null(names(palette))) {
    palette <- stats::setNames(palette[seq_along(classes)], classes)
  }
  pert_col <- unname(palette[pred[keep]])
  faded <- !agree[keep]
  if (any(faded)) {
    pert_col[faded] <- grDevices::adjustcolor(pert_col[faded], alpha.f = disagree_alpha)
  }

  # Assemble the points: cube, boundary, point of interest, perturbations, train
  cube <- cube_wireframe(p)
  plane <- NULL
  if (show_plane && !is.null(hp_unit)) {
    plane <- hyperplane_wireframe(hp_unit$beta0, hp_unit$beta, cube)
  }
  n_cube <- nrow(cube$points)
  n_plane <- if (is.null(plane)) 0 else nrow(plane$points)

  x0 <- kq_scale(kq_i$point_of_interest, b$lower, b$upper)[1, , drop = FALSE]
  X_pert <- kq_scale(perturbs[keep, , drop = FALSE], b$lower, b$upper)

  points <- rbind(cube$points, if (!is.null(plane)) plane$points, x0, X_pert)
  colours <- c(
    rep(cube_colour, n_cube),
    rep(plane_colour, n_plane),
    "black",
    pert_col
  )
  pch <- c(rep(16, n_cube), rep(16, n_plane), 4, rep(16, length(keep)))
  cex <- c(rep(0.3, n_cube), rep(0.3, n_plane), 2, rep(0.5, length(keep)))

  if (show_train) {
    X_train <- kq_scale(kq_i$train_data, b$lower, b$upper)
    inside <- apply(X_train >= 0 & X_train <= 1, 1, all)
    X_train <- X_train[inside, , drop = FALSE]
    points <- rbind(points, X_train)
    colours <- c(colours, rep("grey40", nrow(X_train)))
    pch <- c(pch, rep(1, nrow(X_train)))
    cex <- c(cex, rep(0.8, nrow(X_train)))
  }
  colnames(points) <- cols
  rownames(points) <- NULL

  edges <- cube$edges
  edge_colours <- rep(cube_colour, nrow(edges))
  if (!is.null(plane) && nrow(plane$edges) > 0) {
    edges <- rbind(edges, plane$edges + n_cube)
    edge_colours <- c(edge_colours, rep(plane_colour, nrow(plane$edges)))
  }

  basis <- if (is.null(hp_unit)) {
    diag(1, p, 2, names = FALSE)
  } else {
    kq_normal_basis(hp_unit$normal, cols)
  }
  # tourr paths fail on bases with dimnames, so keep it bare; rows follow cols
  basis <- unname(basis)

  structure(
    list(
      points = points,
      edges = edges,
      edge_colours = edge_colours,
      colours = colours,
      pch = pch,
      cex = cex,
      basis = basis,
      anchor = x0,
      hyperplane = hp_unit,
      bounds = b,
      cols = cols,
      palette = palette,
      index = list(
        cube = seq_len(n_cube),
        plane = n_cube + seq_len(n_plane),
        poi = n_cube + n_plane + 1,
        perturbations = n_cube + n_plane + 1 + seq_along(keep)
      )
    ),
    class = "kumquat_tour"
  )
}

#' @export
print.kumquat_tour <- function(x, ...) {
  cat(
    "<kumquat_tour> ", length(x$cols), " features, ",
    length(x$index$perturbations), " perturbations",
    if (is.null(x$hyperplane)) ", no decision boundary" else "",
    "\n",
    sep = ""
  )
  invisible(x)
}

sample_idx <- function(x, n) {
  x[sample.int(length(x), n)]
}

check_kumquat_tour <- function(x) {
  if (!inherits(x, "kumquat_tour")) {
    stop("tour must be made by make_kumquat_tour()")
  }
}

#' Animate a kumquat explanation with a tour
#'
#' Plays a tour of a [make_kumquat_tour()] object with `tourr`, either as a
#' projection (`display = "xy"`) or as a slice tour (`display = "slice"`).
#'
#' A projection tour shows the whole neighbourhood, but the regular grid of
#' perturbations piles up in projection. The slice tour is centred at the point
#' of interest: perturbations close to the section through it are drawn large
#' and the rest small, so it shows the black-box boundary and the surrogate
#' near the point being explained.
#'
#' @param tour A `kumquat_tour` from [make_kumquat_tour()].
#' @param tour_path A `tourr` tour path. Defaults to a local tour around the
#'   view that looks along the normal of the decision boundary.
#' @param display `"xy"` for a projection tour or `"slice"` for a slice tour.
#' @param gif_file Optional path of a GIF to write instead of animating on
#'   screen. Requires the `gifski` package.
#' @param frames Number of frames.
#' @param half_range Half range of the plotting area, passed to the display.
#' @param v_rel Relative volume of the slice, passed to
#'   [tourr::display_slice()].
#' @param width,height Size in pixels of the GIF frames.
#' @param ... Passed to [tourr::display_xy()] or [tourr::display_slice()].
#'
#' @return The path of the GIF when `gif_file` is given, otherwise the tour
#'   history from [tourr::animate()], invisibly.
#' @examplesIf rlang::is_installed(c("randomForest", "bundle", "gifski"))
#' \donttest{
#' data(d_vertical)
#' set.seed(1)
#' d <- d_vertical
#' d$z <- runif(nrow(d), -1, 1)
#' rfmodel <- randomForest::randomForest(class ~ x + y + z, data = d)
#' ks <- kumquat(
#'   bundle::bundle(rfmodel),
#'   d,
#'   data.frame(x = 0.28, y = 0, z = 0),
#'   step = 0.02,
#'   predictor_vars = c("x", "y", "z"),
#'   nfolds = 5,
#'   class_names = levels(d$class)
#' )
#' tour <- make_kumquat_tour(ks)
#' animate_kumquat(tour, gif_file = tempfile(fileext = ".gif"), frames = 20)
#' animate_kumquat(
#'   tour,
#'   display = "slice",
#'   gif_file = tempfile(fileext = ".gif"),
#'   frames = 20
#' )
#' }
#' @export
animate_kumquat <- function(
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
) {
  check_kumquat_tour(tour)
  display <- match.arg(display)
  if (is.null(tour_path)) {
    tour_path <- tourr::local_tour(tour$basis, angle = pi / 4)
  }

  disp <- switch(
    display,
    xy = tourr::display_xy(
      col = tour$colours,
      pch = tour$pch,
      cex = tour$cex,
      edges = tour$edges,
      edges.col = tour$edge_colours,
      half_range = half_range,
      axes = "bottomleft",
      ...
    ),
    slice = tourr::display_slice(
      anchor = tour$anchor,
      col = tour$colours,
      edges = tour$edges,
      edges.col = tour$edge_colours,
      half_range = half_range,
      v_rel = v_rel,
      axes = "bottomleft",
      ...
    )
  )

  # Start other paths at the edge-on view. A local tour already starts at its
  # own basis, and tourr fails when it is also given a start basis.
  start <- tour$basis
  if (identical(attr(tour_path, "name"), "local")) {
    start <- NULL
  }

  if (!is.null(gif_file)) {
    rlang::check_installed("gifski", reason = "to write a GIF")
    tourr::render_gif(
      tour$points,
      tour_path,
      disp,
      gif_file = gif_file,
      frames = frames,
      start = start,
      width = width,
      height = height
    )
    return(invisible(gif_file))
  }

  invisible(tourr::animate(
    tour$points,
    tour_path,
    disp,
    start = start,
    max_frames = frames
  ))
}

#' Explore a kumquat explanation interactively
#'
#' Shows a [make_kumquat_tour()] object as an interactive `detourr` widget,
#' either as a projection (`display = "scatter"`) or as a slice tour centred at
#' the point of interest (`display = "slice"`).
#'
#' @param tour A `kumquat_tour` from [make_kumquat_tour()].
#' @param tour_path A `tourr` tour path. Defaults to `tourr::grand_tour(2)`.
#' @param display `"scatter"` for a projection or `"slice"` for a slice tour.
#' @param max_bases Number of bases of the tour path to generate.
#' @param size Size of the points.
#' @param ... Passed to [detourr::show_scatter()] or [detourr::show_slice()].
#'
#' @return A `detourr` htmlwidget.
#' @examplesIf rlang::is_installed(c("randomForest", "bundle", "detourr"))
#' \donttest{
#' data(d_vertical)
#' set.seed(1)
#' d <- d_vertical
#' d$z <- runif(nrow(d), -1, 1)
#' rfmodel <- randomForest::randomForest(class ~ x + y + z, data = d)
#' ks <- kumquat(
#'   bundle::bundle(rfmodel),
#'   d,
#'   data.frame(x = 0.28, y = 0, z = 0),
#'   step = 0.02,
#'   predictor_vars = c("x", "y", "z"),
#'   nfolds = 5,
#'   class_names = levels(d$class)
#' )
#' explore_kumquat(make_kumquat_tour(ks), display = "slice")
#' }
#' @export
explore_kumquat <- function(
  tour,
  tour_path = tourr::grand_tour(2),
  display = c("scatter", "slice"),
  max_bases = 10,
  size = 1,
  ...
) {
  check_kumquat_tour(tour)
  display <- match.arg(display)
  rlang::check_installed("detourr", reason = "to explore tours interactively")

  data <- as.data.frame(tour$points)
  cols <- tour$cols
  data$tour_colour <- tour$colours
  widget <- detourr::detour(
    data,
    detourr::tour_aes(
      projection = dplyr::all_of(cols),
      colour = I(.data$tour_colour)
    )
  ) |>
    detourr::tour_path(tour_path, max_bases = max_bases)

  switch(
    display,
    scatter = detourr::show_scatter(widget, edges = tour$edges, size = size, ...),
    slice = detourr::show_slice(
      widget,
      edges = tour$edges,
      anchor = as.numeric(tour$anchor),
      size = size,
      ...
    )
  )
}
