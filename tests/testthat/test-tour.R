describe("hyperplane_wireframe", {
  it("cuts the unit square in a single segment", {
    wf <- hyperplane_wireframe(-0.5, c(1, 1))
    expect_equal(nrow(wf$points), 2)
    expect_equal(nrow(wf$edges), 1)
  })

  it("cuts the unit cube in a square for x = 0.5", {
    wf <- hyperplane_wireframe(-0.5, c(1, 0, 0))
    expect_equal(nrow(wf$points), 4)
    expect_equal(nrow(wf$edges), 4)
    expect_equal(wf$points[, 1], rep(0.5, 4))
    # every vertex has degree two in a closed polygon
    expect_equal(as.numeric(table(c(wf$edges))), rep(2, 4))
  })

  it("puts every vertex on the hyperplane", {
    beta <- c(0.3, -1.2, 0.7, 0.4)
    wf <- hyperplane_wireframe(0.2, beta)
    expect_equal(as.numeric(0.2 + wf$points %*% beta), rep(0, nrow(wf$points)))
  })

  it("returns NULL when the hyperplane misses the cube", {
    expect_null(hyperplane_wireframe(5, c(1, 1, 1)))
  })
})

describe("kq_normal_basis", {
  it("is orthonormal and starts along the normal", {
    n <- c(a = 0.2, b = -0.9, c = 0.1, d = 0.4)
    n <- n / sqrt(sum(n^2))
    B <- kq_normal_basis(n)
    expect_equal(crossprod(B), diag(2), ignore_attr = TRUE)
    expect_equal(as.numeric(B[, 1]), -as.numeric(n))
  })

  it("handles a normal along a single axis", {
    B <- kq_normal_basis(c(x = -1, y = 0, z = 0))
    expect_equal(crossprod(B), diag(2), ignore_attr = TRUE)
    expect_equal(as.numeric(B[, 1]), c(1, 0, 0))
  })
})

describe("kq_scale_hyperplane", {
  it("describes the same boundary in unit cube coordinates", {
    hp <- list(beta0 = -0.3, beta = c(x = 2, y = -1))
    lower <- c(x = 0.1, y = -0.2)
    upper <- c(x = 0.5, y = 0.6)
    hp_u <- kq_scale_hyperplane(hp, lower, upper)
    u <- c(0.25, 0.8)
    x <- lower + (upper - lower) * u
    expect_equal(
      hp_u$beta0 + sum(hp_u$beta * u),
      hp$beta0 + sum(hp$beta * x)
    )
  })
})

# A fake kumquat() result with a known linear boundary x + y = 0.1
fake_kumquat <- function(boundary = TRUE) {
  grid <- expand.grid(
    x = seq(-0.1, 0.1, by = 0.05),
    y = seq(-0.1, 0.1, by = 0.05),
    z = seq(-0.1, 0.1, by = 0.05)
  )
  grid$pred <- factor(ifelse(grid$x + grid$y > 0.1, "B", "A"), c("A", "B"))
  coef_mat <- matrix(c(-1, 10, 10, 0), ncol = 1,
                     dimnames = list(c("(Intercept)", "x", "y", "z"), "s1"))
  local_model <- list(
    glm_predictions = as.character(grid$pred),
    importances = c(x = 10, y = 10, z = 0),
    coef_mat = coef_mat,
    model = "fitted"
  )
  if (!boundary) {
    grid$pred <- factor("A", c("A", "B"))
    local_model <- list(
      glm_predictions = "A",
      importances = c(x = 0.5, y = 0.5, z = 0.5),
      model = NULL
    )
  }
  list(list(
    perturbations = grid,
    local_model = local_model,
    point_of_interest = data.frame(x = 0, y = 0, z = 0),
    train_data = cbind(grid[1:5, c("x", "y", "z")], pred = grid$pred[1:5])
  ))
}

describe("make_kumquat_tour", {
  it("assembles the cube, boundary, point of interest and perturbations", {
    tour <- make_kumquat_tour(fake_kumquat())
    expect_s3_class(tour, "kumquat_tour")
    n_pert <- 5^3
    expect_equal(length(tour$index$cube), 8)
    expect_equal(length(tour$index$perturbations), n_pert)
    expect_equal(nrow(tour$points), length(tour$colours))
    expect_equal(nrow(tour$edges), length(tour$edge_colours))
    expect_true(all(tour$edges <= nrow(tour$points)))
    # x + y = 0.1 cuts the cube in a quadrilateral parallel to z
    expect_equal(length(tour$index$plane), 4)
    expect_equal(as.numeric(tour$anchor), c(0.5, 0.5, 0.5))
    expect_equal(crossprod(tour$basis), diag(2), ignore_attr = TRUE)
    expect_equal(abs(as.numeric(tour$basis[, 1])), c(1, 1, 0) / sqrt(2))
  })

  it("keeps disagreeing perturbations when subsampling", {
    kq <- fake_kumquat()
    kq[[1]]$local_model$glm_predictions[1:3] <- "B"
    tour <- make_kumquat_tour(kq, max_points = 10)
    expect_equal(length(tour$index$perturbations), 10)
    faded <- grepl("^#[0-9A-F]{8}$", tour$colours[tour$index$perturbations])
    expect_equal(sum(faded), 3)
  })

  it("caps disagreeing perturbations at half of the sample", {
    kq <- fake_kumquat()
    kq[[1]]$local_model$glm_predictions[1:100] <- "C"
    tour <- make_kumquat_tour(kq, max_points = 20)
    faded <- grepl("^#[0-9A-F]{8}$", tour$colours[tour$index$perturbations])
    expect_equal(sum(faded), 10)
  })

  it("warns and drops the boundary without a surrogate", {
    expect_warning(tour <- make_kumquat_tour(fake_kumquat(FALSE)), "no decision boundary")
    expect_null(tour$hyperplane)
    expect_length(tour$index$plane, 0)
  })

  it("fixes features left out at the point of interest", {
    tour <- make_kumquat_tour(fake_kumquat(), cols = c("x", "z"))
    expect_equal(tour$cols, c("x", "z"))
    expect_equal(ncol(tour$points), 2)
  })
})
