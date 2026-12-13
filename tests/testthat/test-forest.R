# Offline tests. The LANDFIRE service is replaced with a local zip.

square <- function(x0, y0, size) {
  sf::st_sfc(sf::st_polygon(list(rbind(c(x0, y0), c(x0 + size, y0), c(x0 + size, y0 + size),
                                       c(x0, y0 + size), c(x0, y0)))), crs = 5070)
}

# A two-band LANDFIRE-style zip: canopy cover 45 and canopy height 110 dm.
fake_forest_zip <- function(dir) {
  r <- terra::rast(xmin = -60, xmax = 160, ymin = -60, ymax = 160, resolution = 30,
                   crs = "EPSG:5070", nlyrs = 2)
  terra::values(r) <- cbind(rep(45, terra::ncell(r)), rep(110, terra::ncell(r)))
  names(r) <- c("LF2024_CC_CONUS", "LF2024_CH_CONUS")
  tif <- file.path(dir, "landfire.tif")
  terra::writeRaster(r, tif, overwrite = TRUE)
  zf <- file.path(dir, "lf.zip")
  withr::with_dir(dir, utils::zip(basename(zf), basename(tif), flags = "-q"))
  zf
}

test_that("a missing or malformed email stops with instructions", {
  expect_error(watershedharmonize:::check_landfire_email(""), "LANDFIRE_EMAIL")
  expect_error(watershedharmonize:::check_landfire_email("not an email"), "edit_r_environ")
  expect_equal(watershedharmonize:::check_landfire_email("a@b.edu"), "a@b.edu")
})

test_that("a failed LANDFIRE request stops with a clear message", {
  local_mocked_bindings(landfireAPIv2 = function(...) stop("HTTP 503"), .package = "rlandfire")
  expect_error(watershedharmonize:::landfire_request("LF2024_CC", 1:4, "a@b.edu", 5070, "test"),
               "HTTP 503.*busy or down")
  local_mocked_bindings(landfireAPIv2 = function(...) list(path = NULL), .package = "rlandfire")
  expect_error(watershedharmonize:::landfire_request("LF2024_CC", 1:4, "a@b.edu", 5070, "test"),
               "did not return a file")
})

test_that("get_forest saves the zip and a request record without the email", {
  skip_if(Sys.which("zip") == "" && Sys.getenv("R_ZIPCMD") == "", "no zip program")
  dir <- withr::local_tempdir()
  ws_file <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = square(0, 0, 100)), ws_file, quiet = TRUE)
  zf <- fake_forest_zip(dir)
  sent <- NULL
  local_mocked_bindings(
    getAOI = function(...) c(-111, 46.9, -110.9, 47),
    landfireAPIv2 = function(products, aoi, email, projection, path) {
      sent <<- list(products = products, email = email, projection = projection)
      file.copy(zf, path); list(path = path)
    },
    .package = "rlandfire")

  out <- get_forest(ws_file, email = "me@example.edu", out_dir = file.path(dir, "f"),
                    meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv"))
  expect_equal(basename(out), "landfire_LF2024_CC_LF2024_CH_huc12_999999999999.zip")
  expect_equal(sent$products, c("LF2024_CC", "LF2024_CH"))
  expect_equal(sent$projection, 5070)
  record <- readLines(file.path(dir, "m", "landfire_request_999999999999.txt"))
  expect_false(any(grepl("me@example.edu", record)))
  expect_false(any(grepl("me@example.edu", readLines(file.path(dir, "log.csv")))))

  # Second call reuses the zip, and needs no email
  expect_message(get_forest(ws_file, email = "", out_dir = file.path(dir, "f")),
                 "Using existing LANDFIRE download")
})

test_that("harmonize_forest converts height to meters on the common grid", {
  skip_if(Sys.which("zip") == "" && Sys.getenv("R_ZIPCMD") == "", "no zip program")
  dir <- withr::local_tempdir()
  ws_file <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = square(0, 0, 100)), ws_file, quiet = TRUE)
  out <- harmonize_forest(fake_forest_zip(dir), ws_file, out_dir = file.path(dir, "out"))
  expect_named(out, c("forest_cc", "forest_ch"))
  cc <- terra::rast(out[["forest_cc"]]); ch <- terra::rast(out[["forest_ch"]])
  expect_equal(terra::res(cc), c(10, 10))
  expect_equal(unique(as.vector(terra::values(cc, na.rm = TRUE))), 45)
  expect_equal(unique(as.vector(terra::values(ch, na.rm = TRUE))), 11, tolerance = 1e-6)
})
