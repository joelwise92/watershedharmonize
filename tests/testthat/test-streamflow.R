# Offline tests: the USGS Water Data APIs are replaced with made-up replies.

ws_file <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(-111, 46.9), c(-110.9, 46.9), c(-110.9, 47),
                                             c(-111, 47), c(-111, 46.9)))), crs = 4269)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq), f, quiet = TRUE)
  f
}
pt <- function(x, y) sf::st_point(c(x, y))

fake_ts <- function() sf::st_sf(
  monitoring_location_id = c("USGS-1", "USGS-1", "USGS-2", "USGS-3", "USGS-4"),
  time_series_id = c("a", "b", "c", "d", "e"),
  statistic_id = c("00003", "00003", "00003", "00003", "00011"),
  computation_period_identifier = c("Daily", "Daily", "Daily", "Daily", "Points"),
  primary = c(NA, "Primary", "Primary", "Primary", "Primary"),
  begin = as.POSIXct(c("1990-10-01", "1995-10-01", "2001-10-01", "1980-10-01", "2010-01-01"), tz = "UTC"),
  end = as.POSIXct(c("2026-12-01", "2026-12-01", "2026-12-01", "2026-12-01", "2026-12-01"), tz = "UTC"),
  geometry = sf::st_sfc(pt(-110.95, 46.95), pt(-110.95, 46.95),   # USGS-1 inside, two series
                        pt(-110.85, 46.95),                         # USGS-2 ~4 km east
                        pt(-109, 46.95),                            # USGS-3 far away
                        pt(-110.95, 46.96), crs = 4326))            # USGS-4 not daily

test_that("get_gauges keeps daily mean gauges in the search area, one row each", {
  dir <- withr::local_tempdir()
  asked <- NULL
  local_mocked_bindings(
    read_waterdata_ts_meta = function(...) fake_ts(),
    read_waterdata_monitoring_location = function(monitoring_location_id, ...) {
      asked <<- monitoring_location_id
      data.frame(monitoring_location_id = monitoring_location_id,
                 monitoring_location_name = paste("Creek", monitoring_location_id),
                 site_type = "Stream", drainage_area = 10, contributing_drainage_area = NA,
                 hydrologic_unit_code = "100301030801")
    },
    .package = "dataRetrieval")
  out <- get_gauges(ws_file(dir), buffer_m = 10000, out_dir = file.path(dir, "g"),
                    log_path = file.path(dir, "log.csv"))
  g <- sf::st_read(out, quiet = TRUE)
  expect_setequal(g$monitoring_location_id, c("USGS-1", "USGS-2"))
  expect_equal(g$time_series_id[g$monitoring_location_id == "USGS-1"], "b")   # primary series
  expect_equal(g$inside_watershed[order(g$monitoring_location_id)], c(TRUE, FALSE))
  expect_setequal(asked, c("USGS-1", "USGS-2"))                                # one request
  expect_match(read.csv(file.path(dir, "log.csv"))$version, "2 gauges within 10000 m")

  final <- sf::st_read(harmonize_gauges(out, clip_dir = file.path(dir, "c"),
                                        out_dir = file.path(dir, "d")), quiet = TRUE)
  expect_equal(final$drainage_area_km2[1], 25.8998811, tolerance = 1e-6)
  expect_equal(sf::st_crs(final)$epsg, 5070L)
})

test_that("a watershed with no gauge gets an empty list and a hint", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(read_waterdata_ts_meta = function(...) fake_ts()[0, ], .package = "dataRetrieval")
  expect_message(out <- get_gauges(ws_file(dir), out_dir = file.path(dir, "g"),
                                   log_path = file.path(dir, "log.csv")), "larger buffer_m")
  expect_equal(nrow(sf::st_read(out, quiet = TRUE)), 0)
  expect_message(expect_null(get_streamflow(out, out_dir = file.path(dir, "q"))), "nothing to download")
})

test_that("rate limits give an API key hint", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(read_waterdata_ts_meta = function(...) stop("HTTP 429 Too Many Requests"),
                        .package = "dataRetrieval")
  expect_error(get_gauges(ws_file(dir), out_dir = file.path(dir, "g"),
                          log_path = file.path(dir, "log.csv")), "API_USGS_PAT")
})

test_that("discharge for all gauges comes in one request and converts to m3/s", {
  dir <- withr::local_tempdir()
  g <- sf::st_sf(monitoring_location_id = c("USGS-1", "USGS-2"),
                 geometry = sf::st_sfc(pt(-110.95, 46.95), pt(-110.85, 46.95), crs = 4269))
  gf <- file.path(dir, "usgs_gauges_huc12_999999999999.gpkg"); sf::st_write(g, gf, quiet = TRUE)
  calls <- list()
  local_mocked_bindings(read_waterdata_daily = function(...) {
    calls[[length(calls) + 1]] <<- list(...)
    data.frame(monitoring_location_id = c("USGS-1", "USGS-1", "USGS-2"),
               time = as.Date(c("2020-01-02", "2020-01-01", "2020-01-01")),
               value = c("100", "35.3", "0"), unit_of_measure = "ft^3/s",
               approval_status = c("Approved", "Approved", "Provisional"),
               qualifier = I(list(NULL, "ICE", c("e", "ICE"))))
  }, .package = "dataRetrieval")
  out <- get_streamflow(gf, start = "2020-01-01", end = NA, out_dir = file.path(dir, "q"),
                        log_path = file.path(dir, "log.csv"))
  expect_length(calls, 1)
  expect_setequal(calls[[1]]$monitoring_location_id, c("USGS-1", "USGS-2"))
  expect_equal(calls[[1]]$time, c("2020-01-01", NA))

  tidy <- read.csv(harmonize_streamflow(out, out_dir = file.path(dir, "d")))
  expect_equal(basename(harmonize_streamflow(out, out_dir = file.path(dir, "d"))),
               "streamflow_999999999999.csv")
  expect_equal(tidy$date[1:2], c("2020-01-01", "2020-01-02"))          # sorted by date
  expect_equal(tidy$discharge_m3s[tidy$date == "2020-01-02"], 2.831685, tolerance = 1e-6)
  expect_equal(tidy$qualifier[tidy$gauge_id == "USGS-2"], "e; ICE")

  dict <- read.csv(build_data_dictionary(list(streamflow = file.path(dir, "d", "streamflow_999999999999.csv")),
                                         out_file = file.path(dir, "dict.csv")))
  expect_true("discharge_m3s" %in% dict$variable)
  expect_equal(watershedharmonize:::eml_attribute_table(dict, "streamflow", FALSE)$attrs$unit[dict$variable == "discharge_m3s"],
               "cubicMetersPerSecond")
})

test_that("missing dataRetrieval gives install instructions", {
  local_mocked_bindings(requireNamespace = function(...) FALSE, .package = "base")
  expect_error(watershedharmonize:::need_package("dataRetrieval", "get_gauges()"),
               'install.packages\\("dataRetrieval"\\)')
})
