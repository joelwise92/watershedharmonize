# A plane rising 0.1 m/m to the north on a 41 x 41 grid of 10 m cells, so
# with D8 flow straight south the contributing area per unit width grows by
# 10 m per row.
rusle_fixture <- function(dir) {
  g <- terra::rast(xmin = 0, xmax = 410, ymin = 0, ymax = 410, resolution = 10, crs = "EPSG:5070")
  dem <- g; terra::values(dem) <- 100 + 0.1 * terra::crds(g)[, 2]
  df <- file.path(dir, "dem_999999999999_10m.tif"); terra::writeRaster(dem, df)
  k <- g; terra::values(k) <- 0.3
  kf <- file.path(dir, "k.tif"); terra::writeRaster(k, kf)
  lc <- g; terra::values(lc) <- ifelse(terra::crds(g)[, 1] < 205, 42L, 52L)
  levels(lc) <- data.frame(value = c(42L, 52L), land_cover = c("Evergreen Forest", "Shrub/Scrub"))
  lf <- file.path(dir, "lc.tif"); terra::writeRaster(lc, lf)
  list(dem = df, k = kf, lc = lf)
}
at <- function(f, x, y) { r <- terra::rast(f); as.numeric(terra::values(r)[terra::cellFromXY(r, cbind(x, y)), 1]) }

test_that("each factor and the soil loss follow the RUSLE formulas", {
  dir <- withr::local_tempdir()
  f <- rusle_fixture(dir)
  expect_message(out <- rusle(f$dem, f$k, r_factor = 1000, c_factor = 0.01, routing = "d8",
                              max_slope_length_m = 300, out_dir = dir), "Mean soil loss")
  expect_named(out, c("rusle_r", "rusle_k", "rusle_ls", "rusle_c", "rusle_p", "rusle_a"))
  expect_match(basename(out[["rusle_a"]]), "^rusle_a_999999999999_10m\\.tif$")
  s <- sin(atan(0.1))
  ls_at <- function(as) (as / 22.13)^0.4 * (s / 0.0896)^1.3
  # Row 10 from the top (cell centre y = 315): 10 cells drain through it
  expect_equal(at(out[["rusle_ls"]], 205, 315), ls_at(100), tolerance = 1e-4)
  # Near the bottom the contributing width passes 300 m and is capped
  expect_equal(at(out[["rusle_ls"]], 205, 55), ls_at(300), tolerance = 1e-4)
  expect_equal(at(out[["rusle_k"]], 205, 205), 0.3 * 0.1317, tolerance = 1e-5)
  expect_equal(at(out[["rusle_a"]], 205, 315),
               1000 * 0.3 * 0.1317 * ls_at(100) * 0.01, tolerance = 1e-4)
  expect_equal(at(out[["rusle_p"]], 205, 205), 1)
})

test_that("C comes from land cover classes, and unknown classes are flagged", {
  dir <- withr::local_tempdir()
  f <- rusle_fixture(dir)
  out <- suppressMessages(rusle(f$dem, f$k, r_factor = 1000, landcover_file = f$lc, out_dir = dir))
  tab <- utils::read.csv(rusle_c_template())
  expect_equal(at(out[["rusle_c"]], 105, 205), tab$c[tab$code == 42], tolerance = 1e-6)
  expect_equal(at(out[["rusle_c"]], 305, 205), tab$c[tab$code == 52], tolerance = 1e-6)
  expect_gt(at(out[["rusle_a"]], 305, 205), at(out[["rusle_a"]], 105, 205))   # shrub > forest
  expect_warning(suppressMessages(rusle(f$dem, f$k, r_factor = 1000, landcover_file = f$lc,
                                        c_table = data.frame(code = 42, c = 0.003), out_dir = dir)),
                 "no C value.*52")
  expect_error(rusle(f$dem, f$k, 1000, landcover_file = f$lc, c_table = data.frame(code = 42, c = 2)),
               "between 0 and 1")
})

test_that("R from annual precipitation follows Renard and Freimund (1994)", {
  dir <- withr::local_tempdir()
  p <- terra::rast(nrows = 1, ncols = 2, xmin = 0, xmax = 20, ymin = 0, ymax = 10, crs = "EPSG:5070")
  terra::values(p) <- c(400, 1000)
  pf <- file.path(dir, "p.tif"); terra::writeRaster(p, pf)
  r <- terra::values(terra::rast(rusle_r_from_precip(pf, file.path(dir, "r.tif"))))[, 1]
  expect_equal(r, c(0.0483 * 400^1.61, 587.8 - 1219 + 4105), tolerance = 1e-5)
})

test_that("bad C choices and rasters off the grid are refused", {
  dir <- withr::local_tempdir()
  f <- rusle_fixture(dir)
  expect_error(rusle(f$dem, f$k, 1000), "either `c_factor`")
  expect_error(rusle(f$dem, f$k, 1000, c_factor = 0.1, landcover_file = f$lc), "not both")
  off <- terra::rast(xmin = 5, xmax = 415, ymin = 0, ymax = 410, resolution = 10, crs = "EPSG:5070")
  terra::values(off) <- 0.3
  of <- file.path(dir, "off.tif"); terra::writeRaster(off, of)
  expect_error(rusle(f$dem, of, 1000, c_factor = 0.1), "K raster off.tif is not on the DEM's grid")
})

test_that("the C template covers every NLCD class with values between 0 and 1", {
  tab <- utils::read.csv(rusle_c_template())
  expect_setequal(tab$code, utils::read.csv(nlcd_classes_path())$code)
  expect_true(all(tab$c >= 0 & tab$c <= 1))
})
