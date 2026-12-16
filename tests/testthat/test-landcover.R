# Offline tests: the MRLC Web Coverage Service and the Source Cooperative
# mosaics are replaced with local files.

describe_xml <- function(years = 2023:2025) paste0(
  '<?xml version="1.0"?><wcs:CoverageDescriptions xmlns:wcs="http://www.opengis.net/wcs/2.0" ',
  'xmlns:gml="http://www.opengis.net/gml/3.2"><wcs:CoverageDescription>',
  '<gml:boundedBy><gml:EnvelopeWithTimePeriod srsName="http://www.opengis.net/def/crs/EPSG/0/5070" ',
  'axisLabels="X Y time">', paste0('<gml:timePosition>', years, '-01-01T00:00:00.000Z</gml:timePosition>',
                                   collapse = ""),
  '</gml:EnvelopeWithTimePeriod></gml:boundedBy></wcs:CoverageDescription></wcs:CoverageDescriptions>')

caps_xml <- '<wcs:Capabilities xmlns:wcs="http://www.opengis.net/wcs/2.0"><wcs:Contents><wcs:CoverageSummary><wcs:CoverageId>mrlc_Land-Cover-Native_conus_year_data__Land-Cover-Native_conus_year_data</wcs:CoverageId></wcs:CoverageSummary></wcs:Contents></wcs:Capabilities>'

ws_file <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(300, 0), c(300, 300), c(0, 300), c(0, 0)))),
                   crs = 5070)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq), f, quiet = TRUE)
  f
}

# A 30 m land cover grid: west half evergreen forest (42), east half grassland (71)
fake_tiff <- function(dest, year) {
  r <- terra::rast(xmin = -600, xmax = 900, ymin = -600, ymax = 900, resolution = 30, crs = "EPSG:5070")
  x <- terra::crds(r)[, 1]
  terra::values(r) <- ifelse(x < 150, 42, if (year >= 2025) 71 else 52)
  terra::writeRaster(r, dest, overwrite = TRUE)
}

mock_wcs <- function(env) function(url, dest, ...) {
  env$urls <- c(env$urls, url)
  if (grepl("GetCapabilities", url)) writeLines(caps_xml, dest)
  else if (grepl("DescribeCoverage", url)) writeLines(describe_xml(), dest)
  else fake_tiff(dest, as.integer(sub('.*time%28%22([0-9]{4}).*', "\\1", url)))
  invisible(dest)
}

test_that("the service description gives the coverage, coordinate system, and years", {
  info <- watershedharmonize:::parse_wcs_description(describe_xml(1985:1987), "cov")
  expect_equal(info$epsg, 5070L)
  expect_equal(info$years, 1985:1987)
  expect_equal(info$time_values[1], "1985-01-01T00:00:00.000Z")
  u <- watershedharmonize:::wcs_getcoverage_url("https://x/wcs", "cov",
          c(xmin = 1, ymin = 2, xmax = 3, ymax = 4), "2025-01-01T00:00:00.000Z")
  expect_match(u, "subset=X%281.000%2C3.000%29")
  expect_match(u, "subset=time%28%222025-01-01T00%3A00%3A00.000Z%22%29")
})

test_that("get_landcover downloads one GeoTIFF per year and checks the years exist", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_wcs(env))
  ws <- ws_file(dir)
  out <- get_landcover(ws, years = c(2023, 2025), out_dir = file.path(dir, "lc"),
                       meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv"))
  expect_named(out, c("land_cover_2023", "land_cover_2025"))
  expect_true(all(file.exists(out)))
  expect_equal(sum(grepl("GetCoverage", env$urls)), 2)
  expect_true(file.exists(file.path(dir, "m", "annual_nlcd_land_cover_describe_coverage.xml")))
  expect_error(get_landcover(ws, years = 1990, out_dir = file.path(dir, "lc2"),
                             meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv")),
               "no year 1990 in the MRLC service. Available: 2023-2025")
})

test_that("an error page instead of a GeoTIFF is reported with the server's message", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(fetch_file = function(url, dest, ...) {
    if (grepl("GetCapabilities", url)) writeLines(caps_xml, dest)
    else if (grepl("DescribeCoverage", url)) writeLines(describe_xml(), dest)
    else writeLines("<ows:ExceptionReport><ows:ExceptionText>Bad subset</ows:ExceptionText></ows:ExceptionReport>", dest)
    invisible(dest)
  })
  expect_error(get_landcover(ws_file(dir), years = 2025, source = "mrlc",
                             out_dir = file.path(dir, "lc"), meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv")),
               "did not return a GeoTIFF.*Bad subset")
})

test_that("harmonize_landcover grids each year and tabulates classes", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_wcs(env))
  ws <- ws_file(dir)
  lc <- get_landcover(ws, years = c(2023, 2025), out_dir = file.path(dir, "lc"),
                      meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv"))
  out <- harmonize_landcover(lc, ws, out_dir = file.path(dir, "d"))
  expect_named(out, c("land_cover_2023", "land_cover_2025", "land_cover_summary"))
  r <- terra::rast(out[["land_cover_2025"]])
  expect_equal(terra::res(r), c(10, 10))
  code_at <- function(x, y) unname(terra::values(r)[terra::cellFromXY(r, cbind(x, y)), 1])
  expect_equal(code_at(50, 150), 42)
  expect_equal(code_at(250, 150), 71)
  expect_equal(as.character(terra::extract(r, cbind(50, 150))[[1]]), "Evergreen Forest")
  s <- read.csv(out[["land_cover_summary"]])
  expect_equal(sort(unique(s$year)), c(2023, 2025))
  expect_equal(s$class_name[s$year == 2023 & s$class_code == 52], "Shrub/Scrub")
  expect_equal(sum(s$percent_of_watershed[s$year == 2025]), 100, tolerance = 0.01)

  # Dictionary rows for each year, and EML codes for land cover
  dict <- read.csv(build_data_dictionary(as.list(out), out_file = file.path(dir, "dict.csv")))
  expect_true(all(c("land_cover_2023", "land_cover_2025", "percent_of_watershed") %in% dict$variable))
  t <- watershedharmonize:::eml_attribute_table(dict, "land_cover_2025", TRUE)
  expect_equal(t$cls, "factor")
  expect_equal(nrow(t$codes), 16)
})

test_that("without years, the latest year the service holds is used", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_wcs(env))
  expect_message(out <- get_landcover(ws_file(dir), out_dir = file.path(dir, "lc"),
                                      meta_dir = file.path(dir, "m"),
                                      log_path = file.path(dir, "log.csv")),
                 "latest Annual NLCD year: 2025")
  expect_named(out, "land_cover_2025")
  expect_equal(read.csv(file.path(dir, "log.csv"))$layer, "landcover")
})

# Local stand-ins for the national mosaics, in a different coordinate system
# (as the real ones are) so the window has to be found by reprojecting.
fake_mosaics <- function(dir) {
  for (yr in c(2023, 2024)) {
    r <- terra::rast(xmin = -2000, xmax = 2000, ymin = -2000, ymax = 2000, resolution = 30,
                     crs = "EPSG:5070")
    terra::values(r) <- ifelse(terra::crds(r)[, 1] < 150, 42, 71)
    r <- terra::project(r, "EPSG:5069", method = "near")
    terra::writeRaster(r, file.path(dir, sprintf("LndCov_%d.tif", yr)), datatype = "INT1U",
                       overwrite = TRUE)
  }
  function(product, year) file.path(dir, sprintf("LndCov_%d.tif", year))
}

test_that("the mirror route reads only the watershed's window, in the source's own form", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(nlcd_mirror_url = fake_mosaics(dir),
                        nlcd_mirror_years = function() 1985:2024,
                        fetch_file = function(...) stop("MRLC should not be called"))
  ws <- ws_file(dir)
  expect_message(out <- get_landcover(ws, source = "mirror", out_dir = file.path(dir, "lc"),
                                      meta_dir = file.path(dir, "m"),
                                      log_path = file.path(dir, "log.csv")),
                 "latest Annual NLCD year: 2024")
  expect_named(out, "land_cover_2024")
  r <- terra::rast(out[[1]])
  expect_true(terra::same.crs(r, "EPSG:5069"))
  expect_lt(terra::ncell(r), 1000)                    # a window, not the whole mosaic
  expect_setequal(stats::na.omit(unique(terra::values(r)[, 1])), c(42, 71))
  expect_equal(terra::datatype(r), "INT1U")
  log <- read.csv(file.path(dir, "log.csv"))
  expect_match(log$source, "Source Cooperative")
  expect_match(log$version, "Collection 1.1")
  expect_true(file.exists(file.path(dir, "m", "LndCov_2024_source_info.txt")))

  # Grids like an MRLC download
  h <- harmonize_landcover(out, ws, out_dir = file.path(dir, "d"))
  g <- terra::rast(h[["land_cover_2024"]])
  expect_equal(as.character(terra::extract(g, cbind(50, 150))[[1]]), "Evergreen Forest")
  expect_equal(as.character(terra::extract(g, cbind(250, 150))[[1]]), "Grassland/Herbaceous")

  expect_error(get_landcover(ws, years = 2025, source = "mirror", out_dir = file.path(dir, "lc"),
                             meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv")),
               "no year 2025 in the Source Cooperative copy")
})

test_that("auto falls back to the mirror for every year when MRLC fails", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(
    nlcd_mirror_url = fake_mosaics(dir),
    fetch_file = function(url, dest, ...) {
      if (grepl("GetCapabilities", url)) writeLines(caps_xml, dest)
      else if (grepl("DescribeCoverage", url)) writeLines(describe_xml(2023:2025), dest)
      else writeLines("<ows:ExceptionText>   because &amp;quot;startTime&amp;quot; is null</ows:ExceptionText>", dest)
      invisible(dest)
    })
  expect_message(out <- get_landcover(ws_file(dir), years = c(2023, 2024),
                                      out_dir = file.path(dir, "lc"), meta_dir = file.path(dir, "m"),
                                      log_path = file.path(dir, "log.csv")),
                 "MRLC land cover service failed \\(.*GeoTIFF.*It said: because \"startTime\" is null\\)")
  expect_equal(attr(out, "source"), "mirror")
  expect_true(all(file.exists(out)))
  expect_equal(nrow(read.csv(file.path(dir, "log.csv"))), 1)
})
