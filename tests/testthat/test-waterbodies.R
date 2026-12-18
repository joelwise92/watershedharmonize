# Offline tests: the NHDPlus HR waterbody layer is replaced with local features.

wb_ws <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 1000), c(0, 1000),
                                             c(0, 0)))), crs = 5070)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030705", geometry = sq), f, quiet = TRUE)
  f
}

# A pond inside the watershed and a reservoir half outside it
fake_waterbodies <- function(...) {
  sq <- function(x0, y0, s) sf::st_polygon(list(rbind(c(x0, y0), c(x0 + s, y0), c(x0 + s, y0 + s),
                                                      c(x0, y0 + s), c(x0, y0))))
  g <- sf::st_sfc(sq(100, 100, 100), sq(900, 400, 200), crs = 5070)
  v <- data.frame(permanent_identifier = c("p1", "p2"), gnis_id = c(NA, "123"),
                  gnis_name = c(NA, "Big Pond"), reachcode = c("1003", "1004"), vpuid = "1003",
                  purpcode = NA_character_, fdate = c(1262304000000, 1577836800000),
                  resolution = 2, areasqkm = c(0.01, 0.04), elevation = NA, ftype = c(390, 436),
                  fcode = c(39004, 43600), visibilityfilter = 0, nhdplusid = c(1, 2),
                  onoffnet = c(0, 1), burn = 0, stringsAsFactors = FALSE)
  sf::st_transform(sf::st_sf(v, geometry = g), 4269)
}

test_that("waterbodies are downloaded, clipped, typed, and renamed", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(arcgis_features = fake_waterbodies,
                        download_metadata = function(...) invisible())
  ws <- wb_ws(dir)
  expect_message(raw <- get_waterbodies(ws, out_dir = file.path(dir, "w"),
                                        meta_dir = file.path(dir, "m"),
                                        log_path = file.path(dir, "log.csv")),
                 "2 waterbodies touch")
  expect_equal(read.csv(file.path(dir, "log.csv"))$layer, "waterbodies")
  out <- harmonize_waterbodies(raw, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  w <- sf::st_read(out, quiet = TRUE)
  expect_equal(w$feature_type_name, c("Lake/Pond", "Reservoir"))
  expect_equal(w$waterbody_area_km2, c(0.01, 0.04))
  expect_equal(w$area_in_watershed_km2, c(0.01, 0.02), tolerance = 1e-6)
  expect_equal(as.character(w$feature_date), c("2010-01-01", "2020-01-01"))
  expect_false(any(c("elevation", "burn") %in% names(w)))
  dict <- read.csv(build_data_dictionary(list(waterbodies = out),
                                         out_file = file.path(dir, "dict.csv")))
  expect_true(all(c("waterbody_name", "feature_type_name", "on_network") %in% dict$variable))
})

test_that("a watershed without waterbodies gives an empty layer", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(arcgis_features = function(...) fake_waterbodies()[0, ],
                        download_metadata = function(...) invisible())
  ws <- wb_ws(dir)
  raw <- suppressMessages(get_waterbodies(ws, out_dir = file.path(dir, "w"),
                                          meta_dir = file.path(dir, "m"),
                                          log_path = file.path(dir, "log.csv")))
  out <- harmonize_waterbodies(raw, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_equal(nrow(sf::st_read(out, quiet = TRUE)), 0)
})
