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

test_that("every optional layer draws, and the legend lists only what was drawn", {
  dir <- withr::local_tempdir()
  f <- make_layers(dir)
  sqr <- function(x0, y0, s) sf::st_polygon(list(rbind(c(x0, y0), c(x0 + s, y0), c(x0 + s, y0 + s),
                                                       c(x0, y0 + s), c(x0, y0))))
  write <- function(x, name) { p <- file.path(dir, name); sf::st_write(x, p, quiet = TRUE); p }
  geo <- write(sf::st_sf(generalized_lithology = c("Sedimentary, carbonate", "Igneous, volcanic"),
                         geometry = sf::st_sfc(sqr(0, 0, 500), sqr(500, 0, 500), crs = 5070)), "geo.gpkg")
  wet <- write(sf::st_sf(cowardin_code = "PEM1A", geometry = sf::st_sfc(sqr(100, 600, 100), crs = 5070)),
               "wet.gpkg")
  wb  <- write(sf::st_sf(waterbody_name = NA, geometry = sf::st_sfc(sqr(700, 700, 50), crs = 5070)),
               "wb.gpkg")
  fire <- write(sf::st_sf(fire_name = "ELLIS", fire_year = 2021,
                          geometry = sf::st_sfc(sqr(300, 300, 300), crs = 5070)), "fire.gpkg")
  dams <- write(sf::st_sf(dam_name = c("In", "Far"),
                          geometry = sf::st_sfc(sf::st_point(c(400, 400)), sf::st_point(c(9000, 9000)),
                                                crs = 5070)), "dams.gpkg")
  sn <- write(sf::st_sf(station_name = "Onion Park",
                        geometry = sf::st_sfc(sf::st_point(c(600, 800)), crs = 5070)), "sn.gpkg")
  sev <- terra::rast(f$dem); terra::values(sev) <- rep(c(0, 2, 4), length.out = terra::ncell(sev))
  levels(sev) <- data.frame(value = c(0, 2, 4), severity = c("Outside mapped fire", "Low", "High"))
  sev_file <- file.path(dir, "sev.tif"); terra::writeRaster(sev, sev_file)

  out <- plot_watershed(f$ws, dem_file = f$dem, streams_file = f$streams, roads_file = f$roads,
                        background = sev_file, geology_file = geo, wetlands_file = wet,
                        waterbodies_file = wb, fires_file = fire, dams_file = dams,
                        snotel_file = sn, out_file = file.path(dir, "all.png"),
                        width = 5, height = 5, res = 72)
  expect_true(file.exists(out))
  expect_equal(attr(out, "legend"),
               c("Watershed boundary", "Igneous, volcanic", "Sedimentary, carbonate",
                 "Wetlands (NWI)", "Lakes and ponds", "Roads", "Streams",
                 "Fire perimeter (MTBS)", "Dam (NID)", "SNOTEL station"))

  # A number raster as background, no DEM
  ic <- file.path(dir, "ic.tif")
  terra::writeRaster(terra::rast(f$dem) / 1000, ic)
  out2 <- plot_watershed(f$ws, background = ic, background_title = "IC",
                         out_file = file.path(dir, "ic.png"), width = 4, height = 4, res = 72)
  expect_equal(attr(out2, "legend"), "Watershed boundary")
})

test_that("the legend avoids the watershed and skips layers with nothing on the map", {
  dir <- withr::local_tempdir()
  # An L-shaped watershed: the top-right corner of the map is empty
  L <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 400), c(400, 400),
                                            c(400, 1000), c(0, 1000), c(0, 0)))), crs = 5070)
  ws <- file.path(dir, "L.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = L), ws, quiet = TRUE)
  far <- file.path(dir, "far.gpkg")
  sf::st_write(sf::st_sf(id = 1, geometry = sf::st_sfc(sf::st_point(c(50000, 50000)), crs = 5070)),
               far, quiet = TRUE)
  png(file.path(dir, "l.png")); withr::defer(dev.off())
  out <- plot_watershed(ws, dams_file = far, snotel_file = far)
  expect_equal(attr(out, "legend"), "Watershed boundary")      # no dam or SNOTEL entry
  expect_equal(watershedharmonize:::known_palette("severity", c(0, 4)), c("#00000000", "#ff0000"))
  expect_equal(watershedharmonize:::known_palette("land_cover", 42), "#1c5f2c")
  expect_null(watershedharmonize:::known_palette("manager", 1))
})

test_that("class colors follow the class codes, not their order", {
  r <- terra::rast(nrows = 2, ncols = 3, vals = c(0, 1, 2, 3, 4, 4))
  levels(r) <- data.frame(value = 0:6, severity = c("Outside mapped fire", "Unburned to low", "Low",
                                                    "Moderate", "High", "Increased greenness",
                                                    "Non-processing area"))
  ct <- terra::coltab(watershedharmonize:::with_class_colors(r))[[1]]
  rgb_of <- function(code) { i <- ct$value == code; grDevices::rgb(ct$red[i], ct$green[i], ct$blue[i], maxColorValue = 255) }
  expect_equal(rgb_of(2), "#7FFFD4")   # low: aquamarine
  expect_equal(rgb_of(3), "#FFFF00")   # moderate: yellow
  expect_equal(rgb_of(4), "#FF0000")   # high: red
  expect_equal(ct$alpha[ct$value == 0], 0)
  lc <- terra::rast(nrows = 1, ncols = 2, vals = c(42, 52))
  levels(lc) <- data.frame(value = c(11, 42, 52), land_cover = c("Open Water", "Evergreen Forest", "Shrub/Scrub"))
  ct2 <- terra::coltab(watershedharmonize:::with_class_colors(lc))[[1]]
  expect_equal(grDevices::rgb(ct2$red[ct2$value == 42], ct2$green[ct2$value == 42],
                              ct2$blue[ct2$value == 42], maxColorValue = 255), "#1C5F2C")
})

test_that("legend titles are made from product file names", {
  lt <- watershedharmonize:::layer_title
  expect_equal(lt("x/land_cover_2024_100301030705_10m.tif", "land_cover"), "Land cover 2024")
  expect_equal(lt("fire_severity_2021_100301030705_10m.tif", "fire_severity_2021"), "Burn severity 2021")
  expect_equal(lt("ic_100301030705_10m.tif", "ic"), "Connectivity index (IC)")
  expect_equal(lt("gridmet_precip_1991_2020_100301030705_10m.tif", "x"), "Precipitation (mm/yr) 1991-2020")
  expect_equal(lt("my_raster.tif", "band1"), "band1")
})

test_that("palette and colors change colors and nothing else", {
  dir <- withr::local_tempdir()
  f <- make_layers(dir)
  out <- plot_watershed(f$ws, dem_file = f$dem, streams_file = f$streams, palette = "YlOrRd",
                        colors = list(streams = "black", boundary = "red"),
                        out_file = file.path(dir, "p.png"), width = 5, height = 5, res = 72)
  expect_true(file.exists(out))
  expect_error(plot_watershed(f$ws, colors = list(stream = "black")), "not stream")
  expect_error(plot_watershed(f$ws, dem_file = f$dem, palette = "NotAPalette",
                              out_file = file.path(dir, "q.png")), "palette name")

  ramp <- watershedharmonize:::ramp
  expect_length(ramp("Blues", "viridis"), 100)
  expect_equal(ramp(c("white", "black"), NULL, n = 3), c("#FFFFFFFF", "#7F7F7FFF", "#000000FF"))

  r <- terra::rast(nrows = 1, ncols = 3, vals = c(2, 3, 4))
  levels(r) <- data.frame(value = 0:4, severity = c("Outside mapped fire", "Unburned to low",
                                                    "Low", "Moderate", "High"))
  col_of <- function(x, code) { ct <- terra::coltab(x)[[1]]; i <- ct$value == code
                                grDevices::rgb(ct$red[i], ct$green[i], ct$blue[i], maxColorValue = 255) }
  w <- watershedharmonize:::with_class_colors
  x <- w(r, c(High = "black"))                  # just one class changed
  expect_equal(col_of(x, 4), "#000000")
  expect_equal(col_of(x, 3), "#FFFF00")         # moderate keeps its MTBS yellow
  y <- w(r, c(`2` = "#123456"))                 # by code
  expect_equal(col_of(y, 2), "#123456")
  expect_error(w(r, c(Severe = "black")), "no class called Severe")
  z <- w(r, "Reds")                             # whole palette, in class order
  expect_equal(col_of(z, 0), substr(grDevices::hcl.colors(5, "Reds")[1], 1, 7))
})

test_that("fires can be named in the legend, each in its own color", {
  dir <- withr::local_tempdir()
  f <- make_layers(dir)
  sqr <- function(x0, y0, s) sf::st_polygon(list(rbind(c(x0, y0), c(x0 + s, y0), c(x0 + s, y0 + s),
                                                       c(x0, y0 + s), c(x0, y0))))
  fires <- file.path(dir, "fires.gpkg")
  sf::st_write(sf::st_sf(fire_name = c("ELLIS", "BIG SNOWY"), fire_year = c(2021, 2006),
                         geometry = sf::st_sfc(sqr(100, 100, 200), sqr(500, 500, 300), crs = 5070)),
               fires, quiet = TRUE)
  png(file.path(dir, "f.png"), width = 800, height = 600); withr::defer(dev.off())
  out <- plot_watershed(f$ws, fires_file = fires, fire_labels = "legend")
  expect_equal(attr(out, "legend"), c("Watershed boundary", "Big Snowy (2006)", "Ellis (2021)"))
  out2 <- plot_watershed(f$ws, fires_file = fires, fire_labels = "none")
  expect_equal(attr(out2, "legend"), c("Watershed boundary", "Fire perimeter (MTBS)"))
  out3 <- plot_watershed(f$ws, fires_file = fires, fire_labels = "legend",
                         colors = list(fires = c("black", "orange")))
  expect_length(attr(out3, "legend"), 3)
})

test_that("the scale bar, north arrow, title, and legend can each be left off", {
  dir <- withr::local_tempdir()
  f <- make_layers(dir)
  out <- plot_watershed(f$ws, dem_file = f$dem, scale_bar = FALSE, north_arrow = FALSE, main = "",
                        raster_legend = FALSE,
                        legend_pos = "none", out_file = file.path(dir, "bare.png"),
                        width = 5, height = 5, res = 72)
  expect_true(file.exists(out))
})

test_that("zlim caps a skewed raster's colors and says so, and rev_palette flips them", {
  dir <- withr::local_tempdir()
  sq <- sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 1000), c(0, 1000), c(0, 0))))
  ws <- file.path(dir, "watershed_999999999999.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sf::st_sfc(sq, crs = 5070)), ws, quiet = TRUE)
  r <- terra::rast(xmin = 0, xmax = 1000, ymin = 0, ymax = 1000, resolution = 10, crs = "EPSG:5070")
  terra::values(r) <- c(rep(1, 9999), 80)
  f <- file.path(dir, "rusle_a_999999999999_10m.tif"); terra::writeRaster(r, f)
  lim <- limit_colors(terra::rast(f), c(0, 10), "Soil loss (t/ha/yr)", function(x) range(x))
  expect_equal(as.numeric(terra::minmax(lim$r))[2], 10)
  expect_equal(lim$range, c(0, 10))
  expect_equal(lim$title, "Soil loss (t/ha/yr)\n(> 10 at top)")
  expect_error(limit_colors(terra::rast(f), c(10, 0), "x", range), "low then high")
  expect_equal(layer_title(f, "rusle_a"), "Soil loss (t/ha/yr)")
  expect_equal(layer_title(file.path(dir, "gridmet_precip_1991_2020_999999999999_10m.tif"), "x"),
               "Precipitation (mm/yr) 1991-2020")
  expect_equal(ramp("YlOrRd", NULL, n = 5, rev = TRUE), rev(ramp("YlOrRd", NULL, n = 5)))
  expect_equal(ramp(c("white", "red"), NULL, n = 2, rev = TRUE), ramp(c("red", "white"), NULL, n = 2))
  png(file.path(dir, "m.png")); withr::defer(dev.off())
  expect_silent(plot_watershed(ws, background = f, palette = "YlOrRd", rev_palette = TRUE,
                               zlim = c(0, 10)))
})

test_that("a wide legend below a narrow map stays on the page", {
  dir <- withr::local_tempdir()
  # A tall, narrow watershed with long geology labels
  sq <- sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 4000), c(0, 4000), c(0, 0))))
  ws <- file.path(dir, "watershed_999999999999.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", name = "Narrow Creek",
                         geometry = sf::st_sfc(sq, crs = 5070)), ws, quiet = TRUE)
  strip <- function(y0) sf::st_polygon(list(rbind(c(0, y0), c(1000, y0), c(1000, y0 + 800),
                                                  c(0, y0 + 800), c(0, y0))))
  geo <- file.path(dir, "geology_999999999999.gpkg")
  sf::st_write(sf::st_sf(generalized_lithology = c("Igneous, intrusive", "Metamorphic, gneiss",
                                                   "Sedimentary, carbonate", "Sedimentary, clastic",
                                                   "Sedimentary, undifferentiated"),
                         geometry = sf::st_sfc(lapply(c(0, 800, 1600, 2400, 3200), strip), crs = 5070)),
               geo, quiet = TRUE)
  out <- file.path(dir, "m.png")
  png(out, width = 640, height = 540)
  ok <- tryCatch({ plot_watershed(ws, geology_file = geo, legend_pos = "below"); TRUE },
                 finally = dev.off())          # macOS writes the PNG only when it closes
  expect_true(ok)
  expect_true(file.exists(out))
})

test_that("long color-bar titles wrap before their parentheses", {
  expect_equal(wrap_legend_title("Connectivity index (IC)"), "Connectivity index\n(IC)")
  expect_equal(wrap_legend_title("Elevation (m)"), "Elevation (m)")
  expect_equal(wrap_legend_title("A long title with no units"), "A long title with no units")
  expect_equal(wrap_legend_title("Already\n(two lines) and long"), "Already\n(two lines) and long")
})
