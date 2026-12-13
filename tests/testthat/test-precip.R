# Offline tests: NOAA's point table and grids are replaced with local files.

pilot_table <- function() readLines(test_path("fixtures", "pfds_point_intensity_100301030801.txt"))

test_that("the Atlas 14 volume and its download folder come from the point table", {
  v <- watershedharmonize:::atlas14_version(pilot_table())
  expect_equal(v, "NOAA Atlas 14 Volume 12 Version 2")
  expect_equal(watershedharmonize:::atlas14_folder(v, atlas14_volumes_path()), "inw")
  expect_error(watershedharmonize:::atlas14_folder("NOAA Atlas 14 Volume 99 Version 1",
                                                   atlas14_volumes_path()),
               "Volume 99 is not in")
  expect_true(is.na(watershedharmonize:::atlas14_version(c("Point precipitation", "no atlas"))))
})

test_that("durations and file names are read the way NOAA writes them", {
  h <- watershedharmonize:::duration_hours
  expect_equal(c(h("30m"), h("60m"), h("06h"), h("24h"), h("02d")), c(0.5, 1, 6, 24, 48))
  expect_error(h("6 hours"), "NOAA's form")
  expect_equal(watershedharmonize:::precip_layer_name("inw2yr30ma.zip"), "precip_2yr_30m")
  expect_equal(watershedharmonize:::precip_layer_name("mw100yr24ha.zip"), "precip_100yr_24h")
  expect_error(watershedharmonize:::precip_layer_name("rain.zip"), "not a NOAA")
})

test_that("conversion factors come from the crosswalk, or from the duration", {
  cw <- read.csv(crosswalk_path(), colClasses = "character", na.strings = "")
  f <- watershedharmonize:::precip_factor
  expect_equal(f("precip_2yr_30m", cw), 0.0508)
  expect_equal(f("precip_2yr_06h", cw), 0.004233333)
  expect_equal(f("precip_100yr_24h", cw), 0.0254 / 24)   # no crosswalk row
})

test_that("get_precip reuses saved files without going online", {
  dir <- withr::local_tempdir()
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(-111, 46.9), c(-110.9, 46.9), c(-110.9, 47),
                                             c(-111, 47), c(-111, 46.9)))), crs = 4269)
  ws_file <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030801", geometry = sq), ws_file, quiet = TRUE)

  meta <- file.path(dir, "meta"); out <- file.path(dir, "precip")
  dir.create(meta); dir.create(out)
  writeLines(pilot_table(), file.path(meta, "pfds_point_intensity_100301030801.txt"))
  for (d in c("30m", "06h")) file.create(file.path(out, paste0("inw2yr", d, "a.zip")))

  log <- file.path(dir, "log.csv")
  expect_message(
    files <- get_precip(ws_file, durations = c("30m", "06h"), out_dir = out,
                        meta_dir = meta, log_path = log),
    "Using existing precipitation downloads")
  expect_named(files, c("precip_2yr_30m", "precip_2yr_06h"))
  expect_equal(basename(files), c("inw2yr30ma.zip", "inw2yr06ha.zip"))
  expect_false(file.exists(log))
})

test_that("bad storm choices stop before anything is downloaded", {
  expect_error(get_precip("unused.gpkg", ari_years = "two"), "whole number")
  expect_error(get_precip("unused.gpkg", durations = "1 hour"), "NOAA's form")
})

test_that("harmonize_precip reads the grid from the zip and converts it to mm/hr", {
  skip_if(Sys.which("zip") == "" && Sys.getenv("R_ZIPCMD") == "", "no zip program")
  dir <- withr::local_tempdir()

  # A 2-year 30-minute grid of 1000 (thousandths of an inch) with no CRS file
  g <- terra::rast(xmin = -111.2, xmax = -110.7, ymin = 46.7, ymax = 47.2,
                   resolution = 1 / 120, crs = "EPSG:4269", vals = 1000)
  asc <- file.path(dir, "inw2yr30ma.asc")
  terra::writeRaster(g, asc, filetype = "AAIGrid")
  zf <- file.path(dir, "inw2yr30ma.zip")
  withr::with_dir(dir, utils::zip(basename(zf), basename(asc), flags = "-q"))

  # Watershed: a square in the output coordinate system inside the grid
  ctr <- sf::st_coordinates(sf::st_transform(sf::st_sfc(sf::st_point(c(-110.95, 46.95)), crs = 4269), 5070))
  x0 <- floor(ctr[1] / 10) * 10; y0 <- floor(ctr[2] / 10) * 10
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(x0, y0), c(x0 + 500, y0), c(x0 + 500, y0 + 500),
                                             c(x0, y0 + 500), c(x0, y0)))), crs = 5070)
  ws_file <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq), ws_file, quiet = TRUE)

  out <- harmonize_precip(c(precip_2yr_30m = zf), ws_file, out_dir = file.path(dir, "out"))
  expect_named(out, "precip_2yr_30m")
  expect_equal(basename(out), "precip_2yr_30m_999999999999_10m.tif")
  r <- terra::rast(out)
  expect_equal(terra::res(r), c(10, 10))
  v <- terra::values(r, na.rm = TRUE)
  expect_equal(range(v), c(50.8, 50.8), tolerance = 1e-5)   # 1000 * 0.0508
})
