# Offline tests: the NWI wetlands layer is replaced with local features.

wet_ws <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 1000), c(0, 1000),
                                             c(0, 0)))), crs = 5070)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030705", geometry = sq), f, quiet = TRUE)
  f
}

fake_wetlands <- function(...) {
  sq <- function(x0, y0, s) sf::st_polygon(list(rbind(c(x0, y0), c(x0 + s, y0), c(x0 + s, y0 + s),
                                                      c(x0, y0 + s), c(x0, y0))))
  g <- sf::st_sfc(sq(100, 100, 100), sq(900, 400, 200), sq(400, 400, 50), crs = 5070)
  v <- data.frame(ATTRIBUTE = c("PEM1A", "R4SBC", "PSS1/EM1A"),
                  WETLAND_TYPE = c("Freshwater Emergent Wetland", "Riverine",
                                   "Freshwater Forested/Shrub Wetland"),
                  QAQC_CODE = NA_character_, ACRES = c(2.47, 9.88, 0.62), stringsAsFactors = FALSE)
  sf::st_transform(sf::st_sf(v, geometry = g), 4269)
}

test_that("wetlands are downloaded, clipped, decoded, and renamed", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(arcgis_features = fake_wetlands,
                        download_metadata = function(...) invisible())
  ws <- wet_ws(dir)
  expect_message(raw <- get_wetlands(ws, out_dir = file.path(dir, "w"),
                                     meta_dir = file.path(dir, "m"),
                                     log_path = file.path(dir, "log.csv")),
                 "3 NWI wetland polygon\\(s\\) touch")
  out <- harmonize_wetlands(raw, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  w <- sf::st_read(out, quiet = TRUE)
  expect_equal(w$cowardin_code, c("PEM1A", "R4SBC", "PSS1/EM1A"))
  expect_equal(w$system_name, c("Palustrine", "Riverine", "Palustrine"))
  expect_equal(w$class_name, c("Emergent", "Streambed", "Scrub-Shrub"))
  expect_equal(w$water_regime_name, c("Temporarily Flooded", "Seasonally Flooded",
                                      "Temporarily Flooded"))
  expect_equal(w$wetland_area_km2[1], 2.47 * 0.0040468564224)
  expect_equal(w$area_in_watershed_km2, c(0.01, 0.02, 0.0025), tolerance = 1e-6)
  dict <- read.csv(build_data_dictionary(list(wetlands = out), out_file = file.path(dir, "d.csv")))
  expect_true(all(c("cowardin_code", "water_regime_name", "area_in_watershed_km2") %in% dict$variable))
})

test_that("unusual codes get NA parts instead of wrong ones", {
  p <- watershedharmonize:::cowardin_parts(c("Pf", NA, "L1UBH"))
  expect_equal(p$system_name, c(NA, NA, "Lacustrine"))
  expect_equal(p$water_regime_name, c(NA, NA, "Permanently Flooded"))
})
