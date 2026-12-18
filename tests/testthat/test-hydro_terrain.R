# Offline tests on synthetic surfaces with known answers.

surf <- function(dir, name, fun, n = 41, L = 10) {
  r <- terra::rast(xmin = 0, xmax = n * L, ymin = 0, ymax = n * L, resolution = L, crs = "EPSG:5070")
  xy <- terra::crds(r)
  terra::values(r) <- fun(xy[, 1], xy[, 2])
  f <- file.path(dir, paste0("dem_", name, "_10m.tif"))
  terra::writeRaster(r, f, overwrite = TRUE)
  f
}
at <- function(f, x, y) { r <- terra::rast(f); unname(terra::values(r)[terra::cellFromXY(r, cbind(x, y)), 1]) }

test_that("aspect and curvature signs follow the shape of the ground", {
  dir <- withr::local_tempdir()
  dome  <- surf(dir, "dome", function(x, y) 500 - ((x - 205)^2 + (y - 205)^2) / 1000)
  bowl  <- surf(dir, "bowl", function(x, y) 500 + ((x - 205)^2 + (y - 205)^2) / 1000)
  plane <- surf(dir, "plane", function(x, y) 500 + 0.1 * y)         # rises to the north
  d <- surface_layers(dome, out_dir = dir)
  expect_named(d, c("aspect", "curvature", "profile_curvature", "plan_curvature"))
  expect_match(basename(d[["curvature"]]), "^curvature_dome_10m\\.tif$")
  expect_gt(at(d[["curvature"]], 205, 205), 0)                       # hilltop: convex
  expect_gt(at(d[["profile_curvature"]], 305, 205), 0)               # steepens downhill
  expect_gt(at(d[["plan_curvature"]], 305, 205), 0)                  # flow spreads
  expect_equal(at(d[["aspect"]], 305, 205), 90, tolerance = 1)       # east side faces east
  b <- surface_layers(bowl, out_dir = dir)
  expect_lt(at(b[["curvature"]], 205, 205), 0)
  expect_lt(at(b[["plan_curvature"]], 305, 205), 0)                  # flow gathers
  p <- surface_layers(plane, out_dir = dir)
  expect_equal(at(p[["aspect"]], 205, 205), 180, tolerance = 0.5)    # faces south
  expect_equal(at(p[["curvature"]], 205, 205), 0, tolerance = 1e-9)
  # Total curvature of z = -r^2/1000 is 4/1000 per meter
  expect_equal(as.numeric(at(d[["curvature"]], 205, 205)), 0.004, tolerance = 1e-3)
})

valley <- function(dir) {
  # V-shaped valley draining south: sides 0.1 m/m, floor 0.01 m/m
  surf(dir, "valley", function(x, y) 100 + 0.1 * abs(x - 205) + 0.01 * y)
}

test_that("the wetness index is highest in the valley floor and grows downstream", {
  dir <- withr::local_tempdir()
  f <- valley(dir)
  for (rt in c("dinf", "d8")) {
    w <- wetness_index(f, routing = rt, out_dir = dir)
    expect_gt(at(w, 205, 105), at(w, 305, 105))     # floor wetter than the side slope
    expect_gt(at(w, 205, 55), at(w, 205, 355))      # downstream wetter than upstream
  }
})

test_that("HAND and flow distance measure the way down to the stream", {
  dir <- withr::local_tempdir()
  f <- valley(dir)
  st <- file.path(dir, "st.gpkg")
  sf::st_write(sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_linestring(rbind(c(205, 0), c(205, 410))),
                                                       crs = 5070)), st, quiet = TRUE)
  s <- stream_distance_layers(f, st, out_dir = dir)
  expect_named(s, c("hand", "stream_distance"))
  expect_equal(at(s[["hand"]], 205, 205), 0)
  # 10 cells east of the stream: 100 m away and about 10 m higher (0.1 m/m)
  expect_equal(at(s[["stream_distance"]], 305, 205), 100, tolerance = 15)
  expect_equal(at(s[["hand"]], 305, 205), 10, tolerance = 1.5)
  expect_gt(at(s[["hand"]], 395, 205), at(s[["hand"]], 305, 205))
})

test_that("catchments contain what drains to each point, after snapping to the stream", {
  dir <- withr::local_tempdir()
  f <- valley(dir)
  pts <- sf::st_sf(name = c("outlet", "midway"),
                   geometry = sf::st_sfc(sf::st_point(c(215, 15)), sf::st_point(c(205, 205)),
                                         crs = 5070))
  out <- delineate_catchments(f, pts, snap_m = 30, out_file = file.path(dir, "c.gpkg"))
  c <- sf::st_read(out, quiet = TRUE)
  expect_equal(c$name, c("outlet", "midway"))
  expect_equal(c$outlet_x[1], 205)                   # snapped onto the valley floor
  expect_gt(c$area_km2[1], 0.9 * 0.41 * 0.41)        # nearly the whole 410 m square
  # Snapping moves the point a few cells downstream, so a bit over half
  expect_gt(c$area_km2[2] / c$area_km2[1], 0.5)
  expect_lt(c$area_km2[2] / c$area_km2[1], 0.62)
  expect_true(sf::st_within(sf::st_sfc(sf::st_point(c(100, 300)), crs = 5070), c[2, ], sparse = FALSE)[1, 1])
  expect_false(sf::st_within(sf::st_sfc(sf::st_point(c(100, 100)), crs = 5070), c[2, ], sparse = FALSE)[1, 1])
})
