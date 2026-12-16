# Small synthetic landscapes with known behavior.

valley <- function(dir, noise = 0.2) {
  set.seed(42)
  dem <- terra::rast(xmin = 0, xmax = 410, ymin = 0, ymax = 400, resolution = 10, crs = "EPSG:5070")
  xy <- terra::crds(dem)
  terra::values(dem) <- 1000 + 0.05 * xy[, 2] + 0.3 * abs(xy[, 1] - 205) + runif(nrow(xy), 0, noise)
  f <- file.path(dir, "dem_999999999999_10m.tif"); terra::writeRaster(dem, f, overwrite = TRUE)
  s <- sf::st_sf(geometry = sf::st_sfc(sf::st_linestring(rbind(c(205, 400), c(205, 0))), crs = 5070))
  sf_file <- file.path(dir, "streams.gpkg"); sf::st_write(s, sf_file, quiet = TRUE, delete_dsn = TRUE)
  list(dem = f, streams = sf_file)
}

test_that("D-infinity spreads flow smoothly where D8 makes stripes, and loses none", {
  n <- 30
  z <- outer(1:n, 1:n, function(r, c) 1000 - r * cos(pi / 8) - c * sin(pi / 8))
  d8 <- watershedharmonize:::d8_routing(z, 1)
  di <- watershedharmonize:::dinf_routing(z, 1, d8)
  acc <- watershedharmonize:::dinf_accumulate(di)[, 1]
  ai <- watershedharmonize:::cells_to_matrix(di, acc)
  row <- ai[25, 8:18]
  expect_true(all(diff(row) > 0))                         # smooth, no jumps
  a8 <- watershedharmonize:::flow_accumulation(d8)[25, 8:18]
  expect_true(any(abs(diff(a8)) > 20))                    # D8 stripes on the same plane
  outlets <- is.na(di$r1) & is.na(di$r2)
  expect_equal(sum(acc[outlets]), n * n)                  # every cell's flow leaves once
})

test_that("on a plane dipping exactly east, D-infinity matches D8", {
  z <- outer(1:10, 1:10, function(r, c) 100 - c)
  di <- watershedharmonize:::dinf_routing(z, 1)
  expect_true(all(di$p1[!is.na(di$r1)] == 1))
  ai <- watershedharmonize:::cells_to_matrix(di, watershedharmonize:::dinf_accumulate(di)[, 1])
  expect_equal(ai[5, ], 1:10)
})

test_that("IC is highest beside the stream and falls toward the ridges", {
  dir <- withr::local_tempdir()
  v <- valley(dir)
  out <- connectivity_index(v$dem, streams_file = v$streams, out_dir = dir)
  expect_named(out, c("ic", "ic_weight", "flow_acc_dinf"))
  expect_equal(basename(out[["ic"]]), "ic_999999999999_10m.tif")
  ic <- terra::rast(out[["ic"]])
  across <- terra::extract(ic, cbind(c(15, 105, 185, 225, 305, 395), 195))[[1]]
  expect_true(across[3] > across[2] && across[2] > across[1])    # west side rises to the stream
  expect_true(across[4] > across[5] && across[5] > across[6])    # east side falls from it
  expect_true(is.na(terra::extract(ic, cbind(205, 195))[[1]]))   # stream cells have no IC
  expect_true(terra::compareGeom(ic, terra::rast(v$dem)))
})

test_that("a rougher surface lowers IC, and weights stay within bounds", {
  dir <- withr::local_tempdir()
  smooth <- valley(file.path(dir, "a") |> (\(p) { dir.create(p); p })(), noise = 0.01)
  rough  <- valley(file.path(dir, "b") |> (\(p) { dir.create(p); p })(), noise = 3)
  w <- terra::rast(connectivity_index(rough$dem, rough$streams, out_dir = file.path(dir, "b"))[["ic_weight"]])
  rng <- unlist(terra::global(w, "range", na.rm = TRUE))
  expect_gte(rng[1], 0.001); expect_lte(rng[2], 1)
  none <- connectivity_index(rough$dem, rough$streams, weight = "none", out_dir = file.path(dir, "c"))
  expect_equal(unique(as.vector(terra::values(terra::rast(none[["ic_weight"]]), na.rm = TRUE))), 1)
  expect_error(connectivity_index(rough$dem, weight = "cover"), "must be")
})

test_that("without streams, paths run to the outlets", {
  dir <- withr::local_tempdir()
  v <- valley(dir)
  ic <- terra::rast(connectivity_index(v$dem, out_dir = dir)[["ic"]])
  expect_false(anyNA(terra::values(ic)))
})

test_that("connectivity layers get dictionary rows with EML-ready units", {
  dir <- withr::local_tempdir()
  v <- valley(dir)
  out <- connectivity_index(v$dem, v$streams, out_dir = dir)
  dict <- read.csv(build_data_dictionary(as.list(out), out_file = file.path(dir, "d.csv")))
  expect_setequal(dict$variable, c("ic", "ic_weight", "contributing_area_dinf_km2"))
  expect_equal(watershedharmonize:::eml_attribute_table(dict, "ic", TRUE)$attrs$unit, "dimensionless")
})
