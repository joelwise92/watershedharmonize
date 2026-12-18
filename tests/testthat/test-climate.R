# Offline tests: the THREDDS server is replaced with local files. The
# "NetCDF" downloads are GeoTIFFs with time stamps (the NetCDF writer needs
# the ncdf4 package), so the NetCDF signature check is switched off.

# A watershed of 0.1 x 0.1 degrees in Montana
clim_ws <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(-111.30, 46.80), c(-111.20, 46.80),
                                             c(-111.20, 46.90), c(-111.30, 46.90),
                                             c(-111.30, 46.80)))), crs = 4326)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030705", geometry = sf::st_transform(sq, 5070)), f,
               quiet = TRUE)
  f
}

describe_daily <- function(first = "1979-01-01", n = 17515) {
  start <- as.numeric(as.Date(first) - as.Date("1900-01-01"))
  paste0('<gridDataset><axis name="day" shape="', n, '" type="double" axisType="Time">',
         '<attribute name="units" value="days since 1900-01-01 00:00:00" />',
         '<values start="', start, '" increment="1.0" npts="', n, '" /></axis>',
         '<grid name="precipitation_amount"/></gridDataset>')
}

describe_monthly <- function(months = seq(as.Date("1950-01-01"), as.Date("2025-12-01"), by = "month")) {
  paste0('<gridDataset><axis name="time" shape="', length(months), '" type="double" ',
         'axisType="Time"><attribute name="units" value="days since 1900-01-01 00:00:00"/>',
         '<values>', paste(sprintf("%.1f", as.numeric(months - as.Date("1900-01-01"))),
                           collapse = " "), '</values></axis></gridDataset>')
}

# A 0.05 degree grid around the watershed. West of -111.25 the value is
# `west`, east of it `east`; one corner cell is missing.
fake_grid <- function(dates, west, east) {
  r <- terra::rast(xmin = -111.40, xmax = -111.10, ymin = 46.70, ymax = 47.00,
                   resolution = 0.05, crs = "OGC:CRS84", nlyrs = length(dates))
  x <- terra::crds(r, na.rm = FALSE)[, 1]
  v <- ifelse(x < -111.25, west, east)
  v[1] <- NA
  terra::values(r) <- rep(v, length(dates))
  terra::time(r) <- dates
  r
}

mock_thredds <- function(env, monthly = FALSE, values = list()) function(url, dest, ...) {
  env$urls <- c(env$urls, url)
  if (grepl("dataset.xml", url)) {
    writeLines(if (monthly) describe_monthly() else describe_daily(), dest)
  } else {
    t0 <- as.Date(sub(".*time_start=([0-9-]+)T.*", "\\1", url))
    t1 <- as.Date(sub(".*time_end=([0-9-]+)T.*", "\\1", url))
    dates <- seq(t0, t1, by = if (monthly) "month" else "day")
    grid <- sub(".*[?&]var=([^&]+).*", "\\1", url)
    v <- values[[grid]] %||% c(0, 10)
    terra::writeRaster(fake_grid(dates, v[1], v[2]), dest, filetype = "GTiff", overwrite = TRUE)
  }
  invisible(dest)
}
`%||%` <- function(a, b) if (is.null(a)) b else a

test_that("dates are read from both forms of a THREDDS time axis", {
  r <- watershedharmonize:::climate_time_range(describe_daily())
  expect_equal(r$first, as.Date("1979-01-01"))
  expect_equal(r$last, as.Date("2026-12-14"))
  m <- watershedharmonize:::climate_time_range(describe_monthly())
  expect_equal(m$first, as.Date("1950-01-01"))
  expect_equal(m$last, as.Date("2025-12-01"))
  cd <- watershedharmonize:::climate_date
  expect_equal(cd(2000, FALSE, last = TRUE), as.Date("2000-12-31"))
  expect_equal(cd("2000-03-15", TRUE, last = FALSE), as.Date("2000-03-01"))
  expect_null(cd(NULL, FALSE, FALSE))
})

test_that("variables default to the hydrology set and unknown codes are named", {
  v <- watershedharmonize:::climate_vars("gridmet")
  expect_equal(v$variable, c("pr", "tmmn", "tmmx", "srad", "pet", "vpd"))
  expect_error(watershedharmonize:::climate_vars("terraclimate", c("ppt", "pr")),
               "Unknown terraclimate variable\\(s\\): pr")
})

test_that("get_climate requests a box and dates per variable, checks them, and logs once", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_thredds(env), check_netcdf = function(...) invisible())
  ws <- clim_ws(dir)
  args <- list(ws, "gridmet", variables = c("pr", "tmmn"), start = 2001, end = 2002,
               out_dir = file.path(dir, "c"), meta_dir = file.path(dir, "m"),
               log_path = file.path(dir, "log.csv"))
  out <- do.call(get_climate, args)
  expect_named(out, c("pr", "tmmn"))
  expect_equal(attr(out, "source"), "gridmet")
  expect_match(basename(out[["pr"]]), "^gridmet_pr_20010101_20021231_huc12_100301030705.nc$")
  data_urls <- env$urls[!grepl("dataset.xml", env$urls)]
  expect_length(data_urls, 2)
  expect_match(data_urls[2], "agg_met_tmmn_1979_CurrentYear_CONUS.nc\\?var=daily_minimum_temperature")
  expect_match(data_urls[1], "north=46\\.9[0-9]+&south=46\\.7")
  expect_equal(terra::nlyr(terra::rast(out[["pr"]])), 730)
  log <- read.csv(file.path(dir, "log.csv"))
  expect_equal(log$layer, "climate_gridmet")
  expect_match(log$version, "2001-01-01 to 2002-12-31; server held 1979-01-01 to 2026-12-14")

  # Second call with the same dates: nothing is requested
  env$urls <- character(0)
  expect_message(do.call(get_climate, args), "Using existing gridmet downloads")
  expect_length(env$urls, 0)

  # Dates the server does not hold
  expect_error(get_climate(ws, "gridmet", variables = "pr", start = 1975, end = 1980,
                           out_dir = file.path(dir, "c"), meta_dir = file.path(dir, "m"),
                           log_path = file.path(dir, "log.csv")),
               "gridmet holds 1979-01-01 to 2026-12-14")
})

test_that("a short download is caught", {
  dir <- withr::local_tempdir()
  env <- new.env()
  local_mocked_bindings(check_netcdf = function(...) invisible(),
                        fetch_file = function(url, dest, ...) {
                          if (grepl("dataset.xml", url)) writeLines(describe_daily(), dest)
                          else terra::writeRaster(fake_grid(as.Date("2001-01-01") + 0:9, 0, 1),
                                                  dest, filetype = "GTiff")
                          invisible(dest)
                        })
  expect_error(get_climate(clim_ws(dir), "gridmet", variables = "pr", start = 2001, end = 2001,
                           out_dir = file.path(dir, "c"), meta_dir = file.path(dir, "m"),
                           log_path = file.path(dir, "log.csv")),
               "has 10 time steps; expected 365")
})

test_that("an error page instead of NetCDF is reported with the server's message", {
  f <- withr::local_tempfile(fileext = ".nc")
  writeLines("<html><body>Request too large</body></html>", f)
  expect_error(watershedharmonize:::check_netcdf(f, "gridmet pr"), "did not return NetCDF.*too large")
  expect_false(file.exists(f))
})

test_that("harmonize_climate averages by area, converts units, and maps period means", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(
    fetch_file = mock_thredds(env, values = list(precipitation_amount = c(0, 2),
                                                 daily_minimum_temperature = c(283.15, 283.15))),
    check_netcdf = function(...) invisible())
  ws <- clim_ws(dir)
  cl <- get_climate(ws, "gridmet", variables = c("pr", "tmmn"), start = 2001, end = 2002,
                    out_dir = file.path(dir, "c"), meta_dir = file.path(dir, "m"),
                    log_path = file.path(dir, "log.csv"))
  out <- harmonize_climate(cl, ws, period = c(2001, 2002), out_dir = file.path(dir, "d"))
  expect_named(out, c("climate_gridmet", "gridmet_precip_2001_2002", "gridmet_tmin_2001_2002"))

  tab <- read.csv(out[["climate_gridmet"]])
  expect_equal(names(tab), c("date", "precip_mm", "tmin_c"))
  expect_equal(nrow(tab), 730)
  # Half the watershed gets 0 mm and half 2 mm: the area-weighted mean is 1
  expect_equal(tab$precip_mm[1], 1, tolerance = 0.01)
  expect_equal(tab$tmin_c[1], 10, tolerance = 1e-6)

  p <- terra::rast(out[["gridmet_precip_2001_2002"]])
  expect_equal(terra::res(p), c(10, 10))
  rng <- terra::global(p, "range", na.rm = TRUE)
  expect_gte(rng[[1]], 0); expect_lte(rng[[2]], 730)          # mm per year
  t <- terra::rast(out[["gridmet_tmin_2001_2002"]])
  expect_equal(unname(unlist(terra::global(t, "mean", na.rm = TRUE))), 10, tolerance = 1e-4)

  expect_error(harmonize_climate(cl, ws, period = c(2001, 2003), out_dir = file.path(dir, "d")),
               "do not cover all of 2003")

  # Dictionary: only the downloaded variables, and the period maps
  dict <- read.csv(build_data_dictionary(as.list(out), out_file = file.path(dir, "dict.csv")))
  expect_setequal(dict$variable[dict$layer == "climate_gridmet"], c("date", "precip_mm", "tmin_c"))
  expect_equal(dict$units[dict$variable == "gridmet_precip_2001_2002"], "mm/yr")
  expect_match(dict$description[dict$variable == "gridmet_tmin_2001_2002"], "\\(2001-2002\\)$")
})

test_that("TerraClimate gives a monthly table with year and month", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_thredds(env, monthly = TRUE),
                        check_netcdf = function(...) invisible())
  ws <- clim_ws(dir)
  expect_error(get_climate(ws, "terraclimate", variables = "swe", end = 2026,
                           out_dir = file.path(dir, "c"), meta_dir = file.path(dir, "m"),
                           log_path = file.path(dir, "log.csv")),
               "holds 1950-01-01 to 2025-12-01")
  cl <- get_climate(ws, "terraclimate", variables = c("ppt", "swe"), start = 2024, end = 2025,
                    out_dir = file.path(dir, "c"), meta_dir = file.path(dir, "m"),
                    log_path = file.path(dir, "log.csv"))
  expect_match(basename(cl[["ppt"]]), "terraclimate_ppt_202401_202512_huc12_")
  out <- harmonize_climate(cl, ws, out_dir = file.path(dir, "d"))
  tab <- read.csv(out[["climate_terraclimate"]])
  expect_equal(names(tab), c("year", "month", "precip_mm", "swe_mm"))
  expect_equal(nrow(tab), 24)
  expect_equal(tab$month[1:3], 1:3)
  expect_match(basename(out[["climate_terraclimate"]]), "climate_terraclimate_monthly_")
})
