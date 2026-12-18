# Offline tests: dataRetrieval::readWQPdata() is replaced with local tables.

# A box in EPSG:5070 around 111.2-111.3 W, 46.8-46.9 N (built in 5070 so no datum
# shift is needed in the test)
wq_ws <- function(dir) {
  f <- file.path(dir, "ws.gpkg")
  if (file.exists(f)) return(f)
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(-1166000, 2738500), c(-1158000, 2738500),
                                             c(-1158000, 2750700), c(-1166000, 2750700),
                                             c(-1166000, 2738500)))), crs = 5070)
  sf::st_write(sf::st_sf(huc12 = "100301030705", geometry = sq), f, quiet = TRUE)
  f
}

fake_sites <- function() data.frame(
  Org_Identifier = c("MDEQ_WQ_WQX", "USGS", "MDEQ_WQ_WQX"),
  Org_FormalName = c("Montana DEQ", "USGS Montana", "Montana DEQ"), ProviderName = "STORET",
  Location_Identifier = c("MDEQ_WQ_WQX-A", "USGS-06077200", "MDEQ_WQ_WQX-FAR"),
  Location_Name = c("Creek at mouth", "River below creek", "Far away"),
  Location_Type = "River/Stream", Location_StatePostalCode = "MT", Location_CountyName = "Meagher",
  Location_HUCTwelveDigitCode = NA, Location_LatitudeStandardized = c(46.85, 46.87, 46.95),
  Location_LongitudeStandardized = c(-111.25, -111.22, -111.25),
  Location_HorzCoordStandardizedDatum = "NAD83", Location_DrainageAreaMeasure = c(NA, 820, NA),
  Location_DrainageAreaMeasureUnit = c(NA, "sq mi", NA), stringsAsFactors = FALSE)

fake_results <- function(ids) {
  r <- data.frame(
    Org_Identifier = "MDEQ_WQ_WQX", Location_Identifier = rep(ids, each = 3),
    Activity_ActivityIdentifier = paste0("act", seq_len(3 * length(ids))),
    Activity_TypeCode = rep(c("Sample-Routine", "Sample-Routine", "Quality Control Sample-Field Blank"),
                            length(ids)),
    Activity_StartDate = rep(c("2010-06-01", "2020-07-15", "2020-07-15"), length(ids)),
    Activity_StartDateTime = NA, Activity_Media = "Water",
    Result_Characteristic = "Total suspended solids", Result_SampleFraction = "Suspended",
    Result_Measure = rep(c("12", "30", "ND"), length(ids)), Result_MeasureUnit = "mg/L",
    Result_ResultDetectionCondition = rep(c(NA, NA, "Not Detected"), length(ids)),
    DetectionLimit_MeasureA = rep(c(NA, NA, "1"), length(ids)),
    DetectionLimit_MeasureUnitA = rep(c(NA, NA, "mg/L"), length(ids)),
    DetectionLimit_TypeA = NA, Result_MeasureQualifierCode = NA,
    Result_MeasureStatusIdentifier = "Accepted", ResultAnalyticalMethod_Name = "TSS",
    USGSpcode = NA, stringsAsFactors = FALSE)
  attr(r, "url") <- "x"
  r
}

test_that("sites are kept by location and results are requested by site ID", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$calls <- list()
  local_mocked_bindings(.package = "dataRetrieval", readWQPdata = function(...) {
    a <- list(...); env$calls[[length(env$calls) + 1]] <- a
    if (a$service == "StationWQX3") fake_sites() else fake_results(a$siteid)
  })
  ws <- wq_ws(dir)
  expect_message(out <- get_water_quality(ws, sites_per_request = 1, out_dir = file.path(dir, "w"),
                                          log_path = file.path(dir, "log.csv")),
                 "2 Water Quality Portal site\\(s\\) in HUC12 100301030705, 6 result\\(s\\)")
  expect_named(out, c("sites", "results"))
  expect_equal(env$calls[[1]]$service, "StationWQX3")
  res_calls <- env$calls[-1]
  expect_length(res_calls, 2)                                   # one site per request
  expect_equal(res_calls[[1]]$service, "ResultWQX3")
  expect_equal(res_calls[[1]]$dataProfile, "basicPhysChem")
  expect_match(read.csv(file.path(dir, "log.csv"))$source, "WQX 3.0")

  local_mocked_bindings(.package = "dataRetrieval", readWQPdata = function(...) stop("no"))
  expect_message(get_water_quality(ws, out_dir = file.path(dir, "w"),
                                   log_path = file.path(dir, "log.csv")),
                 "Using existing Water Quality Portal downloads")
})

test_that("an incomplete reply is retried, then reported", {
  dir <- withr::local_tempdir()
  env <- new.env(); env$n <- 0
  local_mocked_bindings(.package = "dataRetrieval", readWQPdata = function(...) {
    a <- list(...)
    if (a$service == "StationWQX3") return(fake_sites())
    env$n <- env$n + 1
    if (env$n < 2) stop("ERROR: INCOMPLETE DATA - PLEASE RETRY THE REQUEST.")
    fake_results(a$siteid)
  })
  out <- suppressMessages(get_water_quality(wq_ws(dir), attempts = 3, wait_s = 0,
                                            out_dir = file.path(dir, "w"),
                                            log_path = file.path(dir, "log.csv")))
  expect_true("results" %in% names(out))
  local_mocked_bindings(.package = "dataRetrieval", readWQPdata = function(...) {
    if (list(...)$service == "StationWQX3") fake_sites() else stop("INCOMPLETE DATA")
  })
  expect_error(get_water_quality(wq_ws(dir), attempts = 2, wait_s = 0, refresh = TRUE,
                                 out_dir = file.path(dir, "w2"), log_path = file.path(dir, "log.csv")),
               "after 2 tries.*INCOMPLETE DATA")
})

test_that("results are tidied, QC samples flagged, and summarized", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(.package = "dataRetrieval", readWQPdata = function(...) {
    a <- list(...)
    if (a$service == "StationWQX3") fake_sites() else fake_results(a$siteid)
  })
  raw <- suppressMessages(get_water_quality(wq_ws(dir), start = "2015-01-01",
                                            out_dir = file.path(dir, "w"),
                                            log_path = file.path(dir, "log.csv")))
  out <- harmonize_water_quality(raw, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_named(out, c("wq_sites", "water_quality", "water_quality_summary"))
  s <- sf::st_read(out[["wq_sites"]], quiet = TRUE)
  expect_equal(s$site_id, c("MDEQ_WQ_WQX-A", "USGS-06077200"))
  expect_true(sf::st_crs(s) == sf::st_crs(5070))
  w <- read.csv(out[["water_quality"]])
  expect_equal(nrow(w), 4)                                      # 2010 samples dropped by start
  expect_equal(sum(w$is_qc_sample), 2)
  expect_equal(w$value[!w$is_qc_sample], c(30, 30))
  expect_equal(unique(w$value_text[w$is_qc_sample]), "ND")
  sm <- read.csv(out[["water_quality_summary"]])
  expect_equal(sm$n_results, 2)                                 # QC samples left out
  expect_equal(sm$n_sites, 2)
  expect_equal(sm$median, 30)
  dict <- read.csv(build_data_dictionary(as.list(out), out_file = file.path(dir, "dict.csv")))
  expect_true(all(c("site_id", "characteristic", "is_qc_sample", "n_sites") %in% dict$variable))
})
