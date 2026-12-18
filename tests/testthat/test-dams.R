# Offline tests: the NID map service is replaced with local points.

dam_ws <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 1000), c(0, 1000),
                                             c(0, 0)))), crs = 5070)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030705", geometry = sq), f, quiet = TRUE)
  f
}

fake_dams <- function(...) {
  pts <- sf::st_sfc(sf::st_point(c(500, 500)), sf::st_point(c(3000, 500)),
                    sf::st_point(c(20000, 500)), crs = 5070)
  ch <- function(x) rep(x, 3)
  v <- data.frame(NIDID = c("MT001", "MT002", "MT003"), FEDERAL_ID = ch("F"),
                  NAME = c("Inside Dam", "Near Dam", "Far Dam"), OTHER_NAMES = NA_character_,
                  PRIMARY_OWNER_TYPE = ch("Private"), OWNER_TYPES = ch("Private"), STATE = "MT",
                  COUNTYSTATE = "Meagher, MT", RIVER_OR_STREAM = "Creek",
                  PRIMARY_PURPOSE = "Irrigation", PURPOSES = "Irrigation",
                  PRIMARY_DAM_TYPE = "Earth", DAM_TYPES = "Earth", YEARS_MODIFIED = NA_character_,
                  SPILLWAY_TYPE = "Uncontrolled", HAZARD_POTENTIAL = "Low",
                  CONDITION_ASSESSMENT = "Not Rated", OPERATIONAL_STATUS = "Active",
                  DATA_UPDATED = 1704067200000, DAM_HEIGHT = 10, HYDRAULIC_HEIGHT = 8,
                  STRUCTURAL_HEIGHT = 10, NID_HEIGHT = 10, DAM_LENGTH = 100,
                  YEAR_COMPLETED = 1960, NID_STORAGE = 50, MAX_STORAGE = 50, NORMAL_STORAGE = 30,
                  SURFACE_AREA = 5, DRAINAGE_AREA = 2, MAX_DISCHARGE = 100,
                  stringsAsFactors = FALSE)
  sf::st_transform(sf::st_sf(v, geometry = pts), 4269)
}

test_that("dams are filtered by distance and converted to metric", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(arcgis_features = fake_dams,
                        download_metadata = function(...) invisible())
  ws <- dam_ws(dir)
  expect_message(raw <- get_dams(ws, out_dir = file.path(dir, "a"), meta_dir = file.path(dir, "m"),
                                 log_path = file.path(dir, "log.csv")),
                 "1 dam\\(s\\) in HUC12")
  expect_equal(sf::st_read(raw, quiet = TRUE)$NAME, "Inside Dam")
  near <- get_dams(ws, buffer_m = 5000, out_dir = file.path(dir, "b"),
                   meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv"))
  d <- sf::st_read(near, quiet = TRUE)
  expect_equal(d$NAME, c("Inside Dam", "Near Dam"))
  expect_equal(d$distance_km, c(0, 2))
  expect_match(read.csv(file.path(dir, "log.csv"))$version[1], "owner names not requested")

  out <- harmonize_dams(near, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  h <- sf::st_read(out, quiet = TRUE)
  expect_equal(h$dam_height_m[1], 3.048)
  expect_equal(h$nid_storage_m3[1], 50 * 1233.48183754752)
  expect_equal(h$drainage_area_km2[1], 2 * 2.589988110336)
  expect_equal(h$max_discharge_m3s[1], 100 * 0.028316846592)
  expect_equal(as.character(h$data_updated[1]), "2024-01-01")
  expect_equal(h$inside_watershed, c(TRUE, FALSE))
  expect_false(any(grepl("OWNER_NAME|owner_name", names(h))))
})

test_that("a watershed without dams gives an empty layer", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(arcgis_features = function(...) fake_dams()[0, ],
                        download_metadata = function(...) invisible())
  raw <- suppressMessages(get_dams(dam_ws(dir), out_dir = file.path(dir, "a"),
                                   meta_dir = file.path(dir, "m"),
                                   log_path = file.path(dir, "log.csv")))
  out <- harmonize_dams(raw, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_equal(nrow(sf::st_read(out, quiet = TRUE)), 0)
})
