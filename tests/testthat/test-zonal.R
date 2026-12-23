# A 1 km square watershed on a 10 m grid, a stream down the middle (x = 500),
# a raster whose value is the cell's x coordinate, and a land cover raster:
# Forest (1) in the west half, Shrub (2) in the east.
zonal_fixture <- function(dir) {
  sq <- function(x0, y0, x1, y1) sf::st_polygon(list(rbind(c(x0, y0), c(x1, y0), c(x1, y1),
                                                          c(x0, y1), c(x0, y0))))
  ws <- file.path(dir, "watershed_999999999999.gpkg")
  sf::st_write(sf::st_sf(huc12 = "099999999999", geometry = sf::st_sfc(sq(0, 0, 1000, 1000), crs = 5070)),
               ws, quiet = TRUE)
  st <- file.path(dir, "streams.gpkg")
  sf::st_write(sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_linestring(rbind(c(500, 1000), c(500, 0))),
                                                       crs = 5070)), st, quiet = TRUE)
  g <- terra::rast(xmin = -100, xmax = 1100, ymin = -100, ymax = 1100, resolution = 10, crs = "EPSG:5070")
  xr <- g; terra::values(xr) <- terra::crds(g)[, 1]; names(xr) <- "x_m"
  xf <- file.path(dir, "x_999999999999_10m.tif"); terra::writeRaster(xr, xf)
  lc <- g; terra::values(lc) <- ifelse(terra::crds(g)[, 1] < 500, 1L, 2L)
  levels(lc) <- data.frame(value = 1:2, land_cover = c("Forest", "Shrub"))
  lf <- file.path(dir, "landcover_999999999999_10m.tif"); terra::writeRaster(lc, lf)
  half <- g; terra::values(half) <- ifelse(terra::crds(g)[, 2] > 500, NA, 1); names(half) <- "half"
  hf <- file.path(dir, "half_999999999999_10m.tif"); terra::writeRaster(half, hf)
  own <- file.path(dir, "ownership.gpkg")
  sf::st_write(sf::st_sf(manager_type = c("FED", "PVT", "PVT", "STAT"),
                         geometry = sf::st_sfc(sq(0, 0, 500, 1000), sq(500, 0, 1000, 500),
                                               sq(500, 500, 1000, 1000), sq(3000, 0, 4000, 1000),
                                               crs = 5070)), own, quiet = TRUE)
  list(ws = ws, st = st, x = xf, lc = lf, half = hf, own = own)
}

test_that("continuous rasters are summarized over the watershed, buffers, and zones", {
  dir <- withr::local_tempdir()
  f <- zonal_fixture(dir)
  out <- zonal_summary(f$x, f$ws, zones_file = f$own, zone_field = "manager_type",
                       streams_file = f$st, buffers_m = c(100, 30),
                       out_file = file.path(dir, "z.csv"))
  d <- utils::read.csv(out, colClasses = c(huc12 = "character"))
  expect_equal(d$huc12[1], "099999999999")
  expect_equal(d$zone, c("watershed", "within 30 m of a stream", "within 100 m of a stream",
                         "FED", "PVT"))                    # the zone outside is dropped
  expect_equal(d$zone_type, c("watershed", "stream buffer", "stream buffer",
                              "manager_type", "manager_type"))
  w <- d[1, ]
  expect_equal(w$zone_area_km2, 1)
  expect_equal(w$pct_with_data, 100)
  expect_equal(w$mean, 500)
  expect_equal(c(w$min, w$max), c(5, 995))
  b30 <- d[d$buffer_m %in% 30, ]
  expect_equal(b30$zone_area_km2, 0.06)                   # 6 columns of cells
  expect_equal(b30$mean, 500)
  expect_equal(c(b30$min, b30$max), c(475, 525))
  fed <- d[d$zone == "FED", ]
  expect_equal(fed$zone_area_km2, 0.5)
  expect_equal(fed$mean, 250)
  pvt <- d[d$zone == "PVT", ]                             # two polygons combined
  expect_equal(pvt$zone_area_km2, 0.5)
  expect_equal(pvt$median, 750)
  expect_true(all(is.na(d$class)))
})

test_that("categorical rasters give the area and percent of each labeled class", {
  dir <- withr::local_tempdir()
  f <- zonal_fixture(dir)
  d <- utils::read.csv(zonal_summary(f$lc, f$ws, zones_file = f$own, zone_field = "manager_type",
                                     out_file = file.path(dir, "z.csv")),
                       colClasses = c(huc12 = "character", class = "character"))
  w <- d[d$zone == "watershed", ]
  expect_equal(nrow(w), 2)
  expect_setequal(w$class_label, c("Forest", "Shrub"))
  expect_equal(w$class_percent, c(50, 50))
  expect_equal(sum(w$class_area_km2), 1)
  fed <- d[d$zone == "FED", ]
  expect_equal(fed$class_label, "Forest")
  expect_equal(fed$class_percent, 100)
  expect_true(all(is.na(d$mean)))
  # The same raster forced to be continuous
  d2 <- utils::read.csv(zonal_summary(f$lc, f$ws, categorical = FALSE,
                                      out_file = file.path(dir, "z2.csv")))
  expect_equal(d2$mean, 1.5)
})

test_that("several rasters go in one table, and partial coverage is reported", {
  dir <- withr::local_tempdir()
  f <- zonal_fixture(dir)
  d <- utils::read.csv(zonal_summary(c(f$x, f$half), f$ws, out_file = file.path(dir, "z.csv")))
  expect_equal(d$variable, c("x_m", "half"))
  expect_equal(d$pct_with_data, c(100, 50))
  expect_equal(d$zone_area_km2, c(1, 1))
})

test_that("each polygon is its own zone without a zone field, and bad input is refused", {
  dir <- withr::local_tempdir()
  f <- zonal_fixture(dir)
  d <- utils::read.csv(zonal_summary(f$x, f$ws, zones_file = f$own, out_file = file.path(dir, "z.csv")))
  expect_equal(d$zone, c("watershed", "1", "2", "3"))
  expect_equal(d$zone_type[2], "polygon")
  expect_error(zonal_summary(f$x, f$ws, zones_file = f$own, zone_field = "owner"),
               "\"owner\" is not a column.*manager_type")
  expect_error(zonal_summary(f$x, f$ws, buffers_m = 30), "needs `streams_file`")
  expect_error(zonal_summary(c(f$x, NA), f$ws), "not found: NA.*list.files")
  expect_error(zonal_summary(file.path(dir, "nope.tif"), f$ws), "not found: .*nope.tif")
})
