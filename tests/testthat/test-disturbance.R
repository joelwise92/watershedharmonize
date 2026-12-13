# Offline tests: LANDFIRE's attribute tables and rasters are made up locally.

has_zip <- function() Sys.which("zip") != "" || Sys.getenv("R_ZIPCMD") != ""

zip_files <- function(zf, files) {
  zf <- normalizePath(zf, mustWork = FALSE)
  withr::with_dir(dirname(files[1]), utils::zip(zf, basename(files), flags = "-q"))
  zf
}

# Attribute tables for 2000 and 2001, plus an older 2000 table that should be ignored.
fake_tables_zip <- function(dir) {
  d <- file.path(dir, "tables"); dir.create(d)
  write.csv(data.frame(VALUE = c(0, 1, 2), DIST_TYPE = c("No Disturbance", "Wildfire", "Clearcut"),
                       SEVERITY = c("", "High", "Low")),
            file.path(d, "LF2001_Dist00_20200101.csv"), row.names = FALSE)
  write.csv(data.frame(VALUE = 1, DIST_TYPE = "Wildfire", SEVERITY = "Low"),
            file.path(d, "LF2001_Dist00_20190101.csv"), row.names = FALSE)
  write.csv(data.frame(VALUE = c(1, 5), DIST_TYPE = c("Insects", "Volcano"),
                       SEVERITY = c("Moderate", "No Severity")),
            file.path(d, "LF2001_Dist01_20200101.csv"), row.names = FALSE)
  zip_files(file.path(dir, "landfire_DistCSV_AllYears.zip"), list.files(d, full.names = TRUE))
}

# One year's raster: 30 m cells over 0-120 m.
fake_year_zip <- function(dir, product, vals) {
  r <- terra::rast(xmin = 0, xmax = 120, ymin = 0, ymax = 120, resolution = 30,
                   crs = "EPSG:5070", vals = vals)
  names(r) <- paste0(product, "_CONUS")
  d <- file.path(dir, product); dir.create(d)
  tif <- file.path(d, paste0(product, ".tif"))
  terra::writeRaster(r, tif)
  zip_files(file.path(d, paste0(product, ".zip")), tif)
}

ws_file <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(100, 0), c(100, 100), c(0, 100), c(0, 0)))),
                   crs = 5070)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq), f, quiet = TRUE)
  f
}

test_that("severity labels are ranked, whatever wording a year uses", {
  r <- watershedharmonize:::severity_rank
  expect_equal(r(c("High", "Medium", "Moderate-High", "Low-Medium", "Unburned/Low",
                   "No Severity", "Increased Green", "", NA)),
               c(3L, 2L, 2L, 1L, 1L, 0L, 0L, 0L, 0L))
})

test_that("each year gets its product name and its newest attribute table", {
  skip_if_not(has_zip(), "no zip program")
  p <- watershedharmonize:::dist_products(fake_tables_zip(withr::local_tempdir()),
                                          landfire_dist_products_path())
  expect_equal(p$product[p$year == 2008], "LF2008_Dist08")
  y2000 <- p[p$year == 2000, ]
  expect_equal(y2000$csv, "LF2001_Dist00_20200101.csv")
  expect_true(is.na(p$csv[p$year == 2010]))   # no table in the fake zip
})

test_that("the lookup tables are installed and cover the default years", {
  prods <- read.csv(landfire_dist_products_path())
  expect_true(all(1999:2025 %in% prods$year))
  groups <- read.csv(dist_type_groups_path())
  expect_true(all(groups$group %in% c("harvest", "fire", "insect", "other")))
  expect_equal(groups$group[groups$dist_type == "Prescribed Fire"], "fire")
})

test_that("get_disturbance requests batches, reuses them, and stops on missing years", {
  skip_if_not(has_zip(), "no zip program")
  dir <- withr::local_tempdir()
  out <- file.path(dir, "dist"); dir.create(out)
  file.copy(fake_tables_zip(dir), file.path(out, "landfire_DistCSV_AllYears.zip"))
  z00 <- fake_year_zip(dir, "LF2001_Dist00", 1)
  z01 <- fake_year_zip(dir, "LF2001_Dist01", 1)

  requested <- list()
  local_mocked_bindings(
    getAOI = function(...) c(-111, 46.9, -110.9, 47),
    landfireAPIv2 = function(products, aoi, email, projection, path) {
      requested[[length(requested) + 1]] <<- products
      file.copy(if (products[1] == "LF2001_Dist00") z00 else z01, path)
      list(path = path)
    },
    .package = "rlandfire")

  args <- list(watershed_file = ws_file(dir), start_year = 2000, end_year = 2001,
               email = "me@example.edu", batch_size = 1, out_dir = out,
               meta_dir = file.path(dir, "meta"), log_path = file.path(dir, "log.csv"))
  files <- do.call(get_disturbance, args)
  expect_equal(basename(files), c("landfire_dist_2000_2000_huc12_999999999999.zip",
                                  "landfire_dist_2001_2001_huc12_999999999999.zip",
                                  "landfire_DistCSV_AllYears.zip"))
  expect_equal(requested, list("LF2001_Dist00", "LF2001_Dist01"))
  expect_false(any(grepl("me@example.edu", readLines(file.path(dir, "log.csv")))))

  # Everything exists now: no requests, and no email needed
  args$email <- ""
  expect_message(do.call(get_disturbance, args), "Using existing LANDFIRE disturbance")
  expect_length(requested, 2)

  # 2002 has no attribute table in the fake zip
  args$end_year <- 2002
  expect_error(do.call(get_disturbance, args), "year\\(s\\) 2002")
})

test_that("harmonize_disturbance summarizes the history per cell", {
  skip_if_not(has_zip(), "no zip program")
  dir <- withr::local_tempdir()
  tables <- fake_tables_zip(dir)
  # Cells are filled row by row from the top (4 x 4).
  # 2000: left half wildfire (1), right half clearcut (2).
  # 2001: top row insects (1); one cell in the second row an unknown type (5).
  v00 <- rep(c(1, 1, 2, 2), 4)
  v01 <- c(1, 1, 1, 1,  0, 5, 0, 0,  0, 0, 0, 0,  0, 0, 0, 0)
  zips <- c(fake_year_zip(dir, "LF2001_Dist01", v01), fake_year_zip(dir, "LF2001_Dist00", v00))

  expect_warning(
    out <- harmonize_disturbance(c(zips, tables), ws_file(dir), out_dir = file.path(dir, "out")),
    "Volcano")
  expect_named(out, c("dist_last_harvest_year", "dist_last_fire_year", "dist_last_insect_year",
                      "dist_count", "dist_last_severity", "codes"))
  at <- function(layer, x, y) terra::extract(terra::rast(out[[layer]]), cbind(x, y))[[1]]

  # Top left: fire 2000 (high), then insects 2001 (moderate)
  expect_equal(at("dist_last_fire_year", 15, 95), 2000)
  expect_equal(at("dist_last_insect_year", 15, 95), 2001)
  expect_equal(at("dist_count", 15, 95), 2)
  expect_equal(at("dist_last_severity", 15, 95), 2)
  # Bottom right: clearcut 2000 (low) only
  expect_equal(at("dist_last_harvest_year", 95, 15), 2000)
  expect_true(is.na(at("dist_last_fire_year", 95, 15)))
  expect_equal(at("dist_count", 95, 15), 1)
  expect_equal(at("dist_last_severity", 95, 15), 1)
  # Second row, second column: fire 2000, then an unknown type with no severity
  expect_equal(at("dist_count", 45, 75), 2)
  expect_equal(at("dist_last_severity", 45, 75), 0)

  r <- terra::rast(out[["dist_count"]])
  expect_equal(terra::res(r), c(10, 10))
  codes <- read.csv(out[["codes"]])
  expect_equal(codes$group[codes$dist_type == "Volcano"], "other")
  expect_false(codes$in_groups_file[codes$dist_type == "Volcano"])
})
