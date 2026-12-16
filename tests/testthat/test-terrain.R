# Small grids with known answers. Row 1 of a matrix is north.

test_that("a pit is filled to its spill point, and nothing else changes", {
  # A pit (1) inside a ring of 5s; the only way out is through the 5 at
  # row 4, column 4, next to the low edge cell (4) on the east
  z <- matrix(c(9, 9, 9, 9, 9,
                9, 5, 5, 5, 9,
                9, 5, 1, 5, 9,
                9, 5, 5, 5, 4,
                9, 9, 9, 9, 9), 5, byrow = TRUE)
  f <- watershedharmonize:::fill_depressions(z, eps = 0.01)
  expect_true(all(f >= z))
  expect_equal(f[1, ], z[1, ])                  # edge cells are outlets
  expect_equal(f[4, 4], 5)                      # already drains east: unchanged
  expect_gt(f[3, 3], 5)                         # the pit is raised just above the ring
  expect_lt(f[3, 3], 5.05)
  expect_lt(max(f - z), 4.1)                    # filled no higher than it must be
})

test_that("flow goes downhill, and every cell drains to an outlet after filling", {
  z <- outer(1:6, 1:6, function(r, c) 100 + r * 2 + c)     # rises to the south and east
  z[3, 3] <- 90                                            # a pit
  f <- watershedharmonize:::fill_depressions(z)
  rt <- watershedharmonize:::d8_routing(f, res = 10)
  expect_true(all(rt$code[2:5, 2:5] != 0))                 # no interior pits left
  has_ds <- !is.na(rt$ds)
  expect_true(all(rt$elev[has_ds] > rt$elev[rt$ds[has_ds]]))  # always to a lower cell
})

test_that("contributing area adds up along a V-shaped valley", {
  # Two slopes draining to a center column that runs south
  z <- outer(1:5, 1:5, function(r, c) 50 - r + 3 * abs(c - 3))
  rt <- watershedharmonize:::d8_routing(z, res = 1)
  acc <- watershedharmonize:::flow_accumulation(rt)
  expect_equal(max(acc), 25)                         # everything reaches the outlet
  expect_equal(which(acc == 25), 5 + 2 * 5)          # bottom of the center column
  w <- watershedharmonize:::flow_accumulation(rt, weight = rep(2, 25))
  expect_equal(max(w), 50)
})

test_that("terrain_layers writes four aligned layers with the right units", {
  dir <- withr::local_tempdir()
  dem <- terra::rast(xmin = 0, xmax = 200, ymin = 0, ymax = 200, resolution = 10,
                     crs = "EPSG:5070")
  xy <- terra::crds(dem)
  terra::values(dem) <- 1000 + 0.1 * xy[, 2] + 0.05 * abs(xy[, 1] - 100)   # slopes to the south
  dem_file <- file.path(dir, "dem_999999999999_10m.tif"); terra::writeRaster(dem, dem_file)

  out <- terrain_layers(dem_file, out_dir = file.path(dir, "out"))
  expect_named(out, c("dem_filled", "slope", "flow_dir", "flow_acc"))
  expect_equal(basename(out[["slope"]]), "slope_999999999999_10m.tif")
  r <- terra::rast(out)
  expect_true(terra::compareGeom(r, dem))
  # Interior slope is about 0.1 m/m north-south plus 0.05 east-west
  s <- terra::extract(terra::rast(out[["slope"]]), cbind(55, 105))[[1]]
  expect_equal(s, sqrt(0.1^2 + 0.05^2), tolerance = 0.01)
  # The whole 4 ha grid drains out, so the largest contributing area is near 0.04 km2
  acc <- terra::rast(out[["flow_acc"]])
  expect_lte(terra::global(acc, "max", na.rm = TRUE)[[1]], 0.04 + 1e-9)
  expect_gt(terra::global(acc, "max", na.rm = TRUE)[[1]], 0.002)
})

test_that("terrain layers get dictionary rows and EML flow-direction codes", {
  dir <- withr::local_tempdir()
  dem <- terra::rast(xmin = 0, xmax = 100, ymin = 0, ymax = 100, resolution = 10,
                     crs = "EPSG:5070", vals = 1000 + 1:100 + runif(100))
  dem_file <- file.path(dir, "dem_999999999999_10m.tif"); terra::writeRaster(dem, dem_file)
  out <- terrain_layers(dem_file, out_dir = dir)
  dict <- read.csv(build_data_dictionary(as.list(out), out_file = file.path(dir, "dict.csv")))
  expect_setequal(dict$variable, c("elevation_filled_m", "slope_m_per_m", "flow_direction_d8",
                                   "contributing_area_km2"))
  t <- watershedharmonize:::eml_attribute_table(dict, "flow_dir", TRUE)
  expect_equal(t$cls, "factor")
  expect_equal(nrow(t$codes), 9)
  expect_equal(watershedharmonize:::eml_attribute_table(dict, "flow_acc", TRUE)$attrs$unit,
               "squareKilometer")
})
