# Draws maps of a small made-up watershed to PNG files.

make_layers <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 1000), c(0, 1000), c(0, 0)))),
                   crs = 5070)
  ws_file <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", watershed_name = "Test Creek", geometry = sq),
               ws_file, quiet = TRUE)

  dem <- terra::rast(xmin = 0, xmax = 1000, ymin = 0, ymax = 1000, resolution = 10, crs = "EPSG:5070")
  xy <- terra::crds(dem)
  terra::values(dem) <- 2000 + 0.3 * xy[, 2] + 50 * sin(xy[, 1] / 150)
  dem_file <- file.path(dir, "dem.tif"); terra::writeRaster(dem, dem_file)

  line <- function(...) sf::st_linestring(rbind(...))
  streams <- sf::st_sf(stream_order = c(1, 1, 2), geometry = sf::st_sfc(
    line(c(200, 900), c(500, 500)), line(c(800, 900), c(500, 500)), line(c(500, 500), c(500, 50)),
    crs = 5070))
  s_file <- file.path(dir, "streams.gpkg"); sf::st_write(streams, s_file, quiet = TRUE)
  roads <- sf::st_sf(road_id = "1", geometry = sf::st_sfc(line(c(50, 200), c(950, 300)), crs = 5070))
  r_file <- file.path(dir, "roads.gpkg"); sf::st_write(roads, r_file, quiet = TRUE)
  list(ws = ws_file, dem = dem_file, streams = s_file, roads = r_file)
}

test_that("a full map is saved as a PNG", {
  dir <- withr::local_tempdir()
  f <- make_layers(dir)
  out <- plot_watershed(f$ws, dem_file = f$dem, streams_file = f$streams, roads_file = f$roads,
                        out_file = file.path(dir, "maps", "map.png"), width = 4, height = 4, res = 72)
  expect_true(file.exists(out))
  expect_gt(file.size(out), 1000)
  expect_equal(readBin(out, "raw", 4), as.raw(c(0x89, 0x50, 0x4e, 0x47)))   # PNG signature
})

test_that("a map with only the boundary, or with empty roads, still draws", {
  dir <- withr::local_tempdir()
  f <- make_layers(dir)
  expect_true(file.exists(plot_watershed(f$ws, out_file = file.path(dir, "a.png"),
                                         width = 3, height = 3, res = 72)))
  empty_roads <- file.path(dir, "empty.gpkg")
  sf::st_write(sf::st_read(f$roads, quiet = TRUE)[0, ], empty_roads, quiet = TRUE)
  expect_true(file.exists(plot_watershed(f$ws, dem_file = f$dem, roads_file = empty_roads,
                                         out_file = file.path(dir, "b.png"),
                                         width = 3, height = 3, res = 72)))
})

test_that("titles, stream widths, and scale bars come out sensibly", {
  t <- watershedharmonize:::map_title
  expect_equal(t(data.frame(watershed_name = "A", huc12 = "1")), "A (HUC12 1)")
  expect_equal(t(data.frame(name = "B")), "B")
  expect_equal(t(data.frame(x = 1)), "")
  w <- watershedharmonize:::stream_widths
  expect_equal(w(data.frame(stream_order = c(1, 3, NA))), c(1.2, 2.4, 1.2))
  expect_equal(w(data.frame(id = 1:2)), 1)
  k <- watershedharmonize:::nice_km
  expect_equal(c(k(0.12), k(2.6), k(4), k(13)), c(0.1, 2, 5, 10))
})

test_that("a perfectly flat DEM still maps", {
  dir <- withr::local_tempdir()
  f <- make_layers(dir)
  flat <- file.path(dir, "flat.tif")
  terra::writeRaster(terra::rast(xmin = 0, xmax = 1000, ymin = 0, ymax = 1000, resolution = 10,
                                 crs = "EPSG:5070", vals = 1500), flat)
  expect_true(file.exists(plot_watershed(f$ws, dem_file = flat, out_file = file.path(dir, "f.png"),
                                         width = 3, height = 3, res = 72)))
})
