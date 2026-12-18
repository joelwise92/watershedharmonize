# Offline tests on a 1 x 2 km rectangle with a plane DEM rising 0.1 m per m.

morph_layers <- function(dir) {
  rect <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 2000), c(0, 2000),
                                               c(0, 0)))), crs = 5070)
  ws <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030705", geometry = rect), ws, quiet = TRUE)
  dem <- terra::rast(xmin = -20, xmax = 1020, ymin = -20, ymax = 2020, resolution = 10,
                     crs = "EPSG:5070")
  terra::values(dem) <- 1000 + 0.1 * terra::crds(dem)[, 2]
  demf <- file.path(dir, "dem.tif"); terra::writeRaster(dem, demf)
  ln <- function(...) sf::st_linestring(rbind(...))
  st <- file.path(dir, "streams.gpkg")
  sf::st_write(sf::st_sf(stream_order = c(2, 1),
                         geometry = sf::st_sfc(ln(c(500, 0), c(500, 1500)),
                                               ln(c(500, 1500), c(500, 2500)), crs = 5070)),
               st, quiet = TRUE)
  list(ws = ws, dem = demf, streams = st)
}

test_that("shape, relief, slope, and drainage metrics are right for a known shape", {
  dir <- withr::local_tempdir()
  f <- morph_layers(dir)
  out <- watershed_metrics(f$ws, f$dem, f$streams, out_dir = dir)
  m <- read.csv(out[["watershed_metrics"]], colClasses = c(huc12 = "character"))
  expect_equal(m$huc12, "100301030705")
  expect_equal(m$area_km2, 2)
  expect_equal(m$perimeter_km, 6)
  expect_equal(m$basin_length_km, sqrt(5), tolerance = 1e-5)
  expect_equal(m$elongation_ratio, 2 * sqrt(2e6 / pi) / (sqrt(5) * 1000), tolerance = 1e-5)
  expect_equal(m$circularity_ratio, 4 * pi * 2e6 / 6000^2, tolerance = 1e-5)
  expect_equal(m$form_factor, 2e6 / 5e6, tolerance = 1e-5)
  expect_equal(m$relief_m, 199, tolerance = 0.01)                # cell centers 5 to 1995 m
  expect_equal(m$hypsometric_integral, 0.5, tolerance = 1e-3)    # a plane is half full
  expect_equal(m$mean_slope_mm, 0.1, tolerance = 1e-3)
  expect_equal(m$mean_slope_deg, atan(0.1) * 180 / pi, tolerance = 1e-3)
  expect_equal(m$stream_length_km, 2)                            # clipped at the boundary
  expect_equal(m$drainage_density_km_km2, 1)
  expect_equal(m$max_stream_order, 2)

  h <- read.csv(out[["hypsometric_curve"]])
  expect_equal(nrow(h), 21)
  expect_equal(h$relative_area_above[1], 1)
  expect_equal(h$relative_area_above[11], 0.5, tolerance = 0.01)

  dict <- read.csv(build_data_dictionary(as.list(out), out_file = file.path(dir, "dict.csv")))
  expect_equal(dict$units[dict$variable == "drainage_density_km_km2"], "km/km2")
})

test_that("without streams the drainage metrics are NA, and mismatched files are refused", {
  dir <- withr::local_tempdir()
  f <- morph_layers(dir)
  m <- read.csv(watershed_metrics(f$ws, f$dem, out_dir = dir)[["watershed_metrics"]])
  expect_true(is.na(m$drainage_density_km_km2))
  ll <- file.path(dir, "ll.gpkg")
  sf::st_write(sf::st_transform(sf::st_read(f$ws, quiet = TRUE), 4326), ll, quiet = TRUE)
  expect_error(watershed_metrics(ll, f$dem), "projected files")
})
