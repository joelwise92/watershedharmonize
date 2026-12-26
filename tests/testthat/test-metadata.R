# A tiny two-layer dataset (watershed boundary and DEM) made locally, run
# through the catalog, dictionary, and EML builders.

make_dataset <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(100, 0), c(100, 100), c(0, 100), c(0, 0)))),
                   crs = 5070)
  ws <- sf::st_sf(huc12 = "999999999999", name = "Test Creek", states = "MT",
                  areasqkm = 0.01, tohuc = "999999999998",
                  loaddate = as.POSIXct("2024-05-01 12:00:00", tz = "UTC"), geometry = sq)
  ws_raw <- file.path(dir, "raw", "wbd_huc12_999999999999.gpkg")
  dir.create(dirname(ws_raw), recursive = TRUE)
  sf::st_write(ws, ws_raw, quiet = TRUE)

  dem_raw <- file.path(dir, "raw", "dem.tif")
  terra::writeRaster(terra::rast(xmin = 0, xmax = 100, ymin = 0, ymax = 100, resolution = 10,
                                 crs = "EPSG:5070", vals = 1000 + 1:100), dem_raw)
  log <- file.path(dir, "log.csv")
  log_retrieval("watershed_boundary", "Test WBD", "https://example.org/wbd", "2024", ws_raw, log)
  log_retrieval("dem", "Test DEM", "https://example.org/dem", "tile 2020", dem_raw, log)

  ws_final  <- harmonize_attributes(ws_raw, "watershed_boundary", out_dir = file.path(dir, "final"))
  dem_final <- harmonize_dem(dem_raw, ws_raw, out_dir = file.path(dir, "final"),
                             inc_dir = file.path(dir, "inc"))
  list(log = log, ws_raw = ws_raw, dem_raw = dem_raw, ws_final = ws_final, dem_final = dem_final)
}

test_that("describe_layer reports rasters, vectors, and grids without a CRS", {
  dir <- withr::local_tempdir()
  d <- make_dataset(dir)
  r <- describe_layer(d$dem_final)
  expect_equal(r$type, "raster")
  expect_match(r$crs, "EPSG:5070")
  expect_equal(r$resolution, "10 x 10")
  v <- describe_layer(d$ws_final)
  expect_match(v$type, "vector")
  expect_equal(v$size, "1 features")

  asc <- file.path(dir, "nocrs.asc")
  g <- terra::rast(xmin = 5e5, xmax = 5e5 + 2, ymin = 5e5, ymax = 5e5 + 2, resolution = 1, vals = 1:4)  # outside lon/lat range, so terra cannot guess one
  terra::crs(g) <- ""
  terra::writeRaster(g, asc)
  unlink(sub("asc$", "prj", asc))
  expect_equal(describe_layer(asc)$crs, "not defined in source file")
})

test_that("the layer catalog joins the log, file properties, and processing notes", {
  dir <- withr::local_tempdir()
  d <- make_dataset(dir)
  out <- build_layer_catalog(
    raw = list(watershed_boundary = d$ws_raw, dem = d$dem_raw),
    harmonized = list(watershed_boundary = d$ws_final, dem = d$dem_final),
    log_path = d$log, code_version = "git commit abc123",
    out_file = file.path(dir, "catalog.csv"))
  cat <- read.csv(out)
  expect_equal(cat$layer, c("watershed_boundary", "dem"))
  expect_equal(cat$source, c("Test WBD", "Test DEM"))
  expect_equal(nchar(cat$source_md5), c(32, 32))
  expect_match(cat$processing[2], "bilinear")
  expect_match(cat$functions[2], "harmonize_dem")
  expect_match(cat$code_version[1], "^watershedharmonize .*; git commit abc123$")

  expect_error(build_layer_catalog(list(dem = file.path(dir, "other.tif")),
                                   list(dem = d$dem_final), log_path = d$log,
                                   out_file = file.path(dir, "c2.csv")),
               "No retrieval log entry")
})

test_that("the data dictionary lists each kept variable with its real values", {
  dir <- withr::local_tempdir()
  d <- make_dataset(dir)
  out <- build_data_dictionary(list(watershed_boundary = d$ws_final, dem = d$dem_final),
                               out_file = file.path(dir, "dict.csv"))
  dict <- read.csv(out)
  expect_setequal(dict$variable, c("wbd_load_date", "area_km2", "states", "huc12",
                                   "watershed_name", "downstream_huc12", "elevation_m"))
  expect_equal(dict$range[dict$variable == "elevation_m"], "1001 to 1100")
  expect_equal(dict$processing[dict$variable == "watershed_name"], "renamed from name")
  expect_equal(dict$data_type[dict$variable == "wbd_load_date"], "Date")
  expect_error(build_data_dictionary(list(nothing = d$dem_final), out_file = file.path(dir, "x.csv")),
               "None of the names")
})

test_that("EML settings must be complete and filled in", {
  expect_error(watershedharmonize:::read_eml_settings(list(title = "x")), "missing")
  expect_error(watershedharmonize:::read_eml_settings(eml_settings_template()), "bracketed")
})

test_that("changelog dates are accepted as written by people or by Excel", {
  f <- withr::local_tempfile(fileext = ".csv")
  write.csv(data.frame(revision = c(2, 1), date = c("10/21/2026", "2026-10-01"),
                       scope = "all", change = c("b", "a")), f, row.names = FALSE)
  cl <- watershedharmonize:::read_changelog(f)
  expect_equal(cl$revision, c(1, 2))
  expect_equal(cl$date, c("2026-10-01", "2026-10-21"))
  write.csv(data.frame(revision = 1, date = "Oct 21", scope = "all", change = "a"), f, row.names = FALSE)
  expect_error(watershedharmonize:::read_changelog(f), "Unreadable dates")
})

test_that("every unit in the default crosswalk has an EML unit", {
  cw <- read.csv(crosswalk_path(), colClasses = "character", na.strings = "")
  units <- unique(cw$units[toupper(cw$keep) == "TRUE" & !is.na(cw$units)])
  units <- setdiff(units, "date")
  expect_true(all(units %in% names(watershedharmonize:::eml_unit_map)),
              info = paste(setdiff(units, names(watershedharmonize:::eml_unit_map)), collapse = ", "))
  custom <- setdiff(unname(watershedharmonize:::eml_unit_map), c("meter", "kilometer", "nominalYear", "millimeter",
                                                                    "celsius", "kilopascal", "centimeter", "cubicMeter", "degree", "minute",
                                                                    "metersPerSecond"))
  expect_true(all(custom %in% watershedharmonize:::eml_custom_units$id))
})

test_that("the attribute table marks raster NoData and lists severity codes", {
  dict <- data.frame(variable = c("elevation_m", "dist_last_severity"),
                     layer = c("dem", "dist_last_severity"), description = c("Elevation", "Severity"),
                     units = c("m", ""), data_type = "numeric (raster)")
  t <- watershedharmonize:::eml_attribute_table(dict, "dem", TRUE)
  expect_equal(t$attrs$unit, "meter")
  expect_equal(t$attrs$missingValueCode, "-9999")
  s <- watershedharmonize:::eml_attribute_table(dict, "dist_last_severity", TRUE)
  expect_equal(s$cls, "factor")
  expect_equal(s$codes$code, c("0", "1", "2", "3"))
})

test_that("build_eml writes valid EML", {
  skip_if_not_installed("EML")
  dir <- withr::local_tempdir()
  d <- make_dataset(dir)
  files <- list(watershed_boundary = d$ws_final, dem = d$dem_final)
  catalog <- build_layer_catalog(list(watershed_boundary = d$ws_raw, dem = d$dem_raw), files,
                                 log_path = d$log, out_file = file.path(dir, "catalog.csv"))
  dict <- build_data_dictionary(files, out_file = file.path(dir, "dict.csv"))
  settings <- list(title = "Test data", abstract = "A test.",
                   creator = list(given_name = "A", sur_name = "B", organization = "C",
                                  email = "a@example.edu"),
                   keywords = c("test"), intellectual_rights = "CC BY 4.0",
                   methods_overview = "Made in a test.")
  out <- build_eml(dict, catalog, d$ws_final, files, settings,
                   out_file = file.path(dir, "eml.xml"))
  expect_true(isTRUE(EML::eml_validate(out)))
  xml <- paste(readLines(out), collapse = "\n")
  expect_match(xml, "Test Creek")
  expect_match(xml, "elevation_m")
  expect_match(xml, "-9999")
})

test_that("describe_layer handles NetCDF, CSV tables, and files it cannot open", {
  dir <- withr::local_tempdir()
  r <- terra::rast(nrows = 3, ncols = 4, nlyrs = 2, xmin = -111, xmax = -110, ymin = 46, ymax = 47,
                   crs = "EPSG:4326", vals = 1:24)
  nc <- file.path(dir, "gridmet_pr_19910101_20201231.nc")
  if ("netCDF" %in% terra::gdal(drivers = TRUE)$name) {
    suppressWarnings(terra::writeRaster(r, nc, filetype = "netCDF"))
    d <- describe_layer(nc)
    expect_equal(d$type, "raster")
    expect_match(d$size, "3 rows x 4 cols x 2 layers")
  }
  csv <- file.path(dir, "t.csv"); utils::write.csv(data.frame(a = 1:5, b = 2), csv, row.names = FALSE)
  expect_equal(describe_layer(csv)$size, "5 rows x 2 columns")
  expect_equal(describe_layer(csv)$type, "table")
  junk <- file.path(dir, "broken.nc"); writeLines("<html>not a grid</html>", junk)
  expect_equal(describe_layer(junk)$type, "file")
  junk2 <- file.path(dir, "notes.json"); writeLines("{}", junk2)
  expect_equal(describe_layer(junk2)$type, "file")
})
