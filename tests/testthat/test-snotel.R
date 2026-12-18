# Offline tests: the AWDB REST API is replaced with local JSON.

snotel_ws <- function(dir) {
  # About 5 x 5 km near Tenderfoot Creek
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(-110.90, 46.90), c(-110.84, 46.90),
                                             c(-110.84, 46.94), c(-110.90, 46.94),
                                             c(-110.90, 46.90)))), crs = 4326)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030801", geometry = sf::st_transform(sq, 5070)), f,
               quiet = TRUE)
  f
}

station_list <- function() jsonlite::toJSON(data.frame(
  stationTriplet = c("1008:MT:SNTL", "1009:MT:SNTL", "999:WY:SNTL"),
  stationId = c("1008", "1009", "999"), stateCode = c("MT", "MT", "WY"), networkCode = "SNTL",
  name = c("Onion Park", "Stringer Creek", "Far Away"), dcoCode = "MT",
  countyName = c("Meagher", "Meagher", "Park"), huc = c("100301030801", "100301030802", "1"),
  elevation = c(7420, 6550, 9000), latitude = c(46.92, 46.80, 44.0),
  longitude = c(-110.87, -110.70, -110.0), dataTimeZone = -8, shefId = "X", operator = "NRCS",
  beginDate = c("1992-10-01 00:00", "1992-10-01 00:00", "1980-10-01 00:00"),
  endDate = "2100-01-01 00:00", pedonCode = NA, stringsAsFactors = FALSE), na = "null")

station_data <- function(trip, dates) {
  # One {stationElement, values} object per element, as the API returns
  part <- function(code, unit, v) list(
    stationElement = list(elementCode = code, ordinal = 1L, durationName = "DAILY",
                          dataPrecision = 1L, storedUnitCode = unit, originalUnitCode = unit),
    values = data.frame(date = format(dates), value = v[seq_along(dates)]))
  jsonlite::toJSON(list(list(stationTriplet = trip,
                             data = list(part("WTEQ", "in", c(10, NA, 12)),
                                         part("TAVG", "degF", c(32, 50, 14))))),
                   auto_unbox = TRUE, dataframe = "rows", na = "null")
}

mock_awdb <- function(env) function(url, dest, ...) {
  env$urls <- c(env$urls, url)
  if (grepl("stations\\?", url)) {
    writeLines(station_list(), dest)
  } else {
    trip <- sub(".*stationTriplets=([^&]+)&.*", "\\1", url)
    writeLines(station_data(trip, as.Date("2025-01-01") + 0:2), dest)
  }
  invisible(dest)
}

test_that("the reply shape is read into a metric table", {
  el <- read.csv(snotel_elements_path(), stringsAsFactors = FALSE)
  tab <- watershedharmonize:::snotel_table(
    jsonlite::fromJSON(station_data("1:MT:SNTL", as.Date("2025-01-01") + 0:2)), el)
  expect_equal(names(tab), c("station_triplet", "date", "swe_mm", "tavg_c"))
  expect_equal(tab$swe_mm, c(254, NA, 304.8))
  expect_equal(tab$tavg_c, c(0, 10, -10), tolerance = 1e-6)
})

test_that("get_snotel keeps stations within the distance and downloads each record", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_awdb(env))
  ws <- snotel_ws(dir)
  args <- list(ws, buffer_m = 30000, out_dir = file.path(dir, "s"),
               meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv"))
  expect_message(out <- do.call(get_snotel, args), "2 SNOTEL station\\(s\\) within 30 km")
  expect_named(out, c("stations", "data_1008_MT", "data_1009_MT"))
  st <- sf::st_read(out[["stations"]], quiet = TRUE)
  expect_equal(st$name, c("Onion Park", "Stringer Creek"))
  expect_true(st$inside_watershed[1])
  data_urls <- env$urls[grepl("/data\\?", env$urls)]
  expect_match(data_urls[1], "stationTriplets=1008:MT:SNTL&elements=WTEQ,SNWD,PREC,PRCP,TAVG")
  expect_match(data_urls[1], "beginDate=1992-10-01")
  expect_equal(read.csv(file.path(dir, "log.csv"))$layer, "snotel")

  env$urls <- character(0)
  expect_message(do.call(get_snotel, args), "Using existing SNOTEL downloads")
  expect_length(env$urls, 0)

  expect_error(get_snotel(ws, elements = "SWE"), "Unknown SNOTEL element\\(s\\): SWE")
})

test_that("an error reply instead of data is reported", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(fetch_file = function(url, dest, ...) {
    if (grepl("stations\\?", url)) writeLines(station_list(), dest)
    else writeLines('{"status":400,"message":"Invalid element"}', dest)
    invisible(dest)
  })
  expect_error(get_snotel(snotel_ws(dir), out_dir = file.path(dir, "s"),
                          meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv")),
               "did not return data for Onion Park.*Invalid element")
})

test_that("harmonize_snotel converts stations and combines the records", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_awdb(env))
  raw <- suppressMessages(get_snotel(snotel_ws(dir), out_dir = file.path(dir, "s"),
                                     meta_dir = file.path(dir, "m"),
                                     log_path = file.path(dir, "log.csv")))
  out <- harmonize_snotel(raw, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_named(out, c("snotel_stations", "snotel"))
  st <- sf::st_read(out[["snotel_stations"]], quiet = TRUE)
  expect_equal(st$elevation_m[1], 7420 * 0.3048)
  expect_equal(as.character(st$record_start[1]), "1992-10-01")
  expect_true(sf::st_crs(st) == sf::st_crs(5070))
  tab <- read.csv(out[["snotel"]])
  expect_equal(names(tab), c("station_triplet", "date", "swe_mm", "tavg_c"))
  expect_equal(nrow(tab), 6)
  dict <- read.csv(build_data_dictionary(as.list(out), out_file = file.path(dir, "dict.csv")))
  expect_setequal(dict$variable[dict$layer == "snotel"],
                  c("station_triplet", "date", "swe_mm", "tavg_c"))
  expect_true("elevation_m" %in% dict$variable)
})

test_that("buffer_m = 0 keeps only stations inside the watershed", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$urls <- character(0)
  local_mocked_bindings(fetch_file = mock_awdb(env))
  raw <- suppressMessages(get_snotel(snotel_ws(dir), buffer_m = 0, out_dir = file.path(dir, "s"),
                                     meta_dir = file.path(dir, "m"),
                                     log_path = file.path(dir, "log.csv")))
  # Onion Park is inside this test watershed; with 0 m only it remains
  expect_named(raw, c("stations", "data_1008_MT"))
})
