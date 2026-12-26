# Offline tests: the SGMC services are replaced with local polygons.

geo_ws <- function(dir) {
  sq <- sf::st_sfc(sf::st_polygon(list(rbind(c(0, 0), c(1000, 0), c(1000, 1000), c(0, 1000),
                                             c(0, 0)))), crs = 5070)
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "100301030705", geometry = sq), f, quiet = TRUE)
  f
}

# Lodgepole in two pieces covering the west 60%, gravel the east 40%
# Each copy answers with its own field names: ScienceBase in upper case
fake_sgmc <- function() function(url, boundary, fields, ...) {
  upper <- grepl("services.arcgis.com", url)
  r <- function(x0, x1) sf::st_polygon(list(rbind(c(x0, -100), c(x1, -100), c(x1, 1100),
                                                  c(x0, 1100), c(x0, -100))))
  g <- sf::st_sfc(r(-200, 300), r(300, 600), r(600, 1200), crs = 5070)
  v <- as.data.frame(stats::setNames(rep(list(rep("", 3)), length(fields$character)),
                                     fields$character), stringsAsFactors = FALSE)
  set <- function(nm, val) { col <- if (upper) toupper(nm) else nm
                             if (col %in% names(v)) v[[col]] <<- val }
  set("unit_link", c("MTMl;0", "MTMl;0", "MTQgr;0"))
  set("unit_name", c("Lodgepole Formation", "Lodgepole Formation", "Gravel"))
  set("age_min", c("Visean", "Visean", "Holocene"))
  set("age_max", c("Tournaisian", "Tournaisian", "Calabrian"))
  set("state", "MT")
  if (upper) v$GENERALIZED_LITH <- c("Sedimentary, carbonate", "Sedimentary, carbonate",
                                     "Unconsolidated, undifferentiated")
  else v$generalize <- c("Sedimentary, carbonate", "Sedimentary, carbonate",
                         "Unconsolidated, undifferentiated")
  sf::st_transform(sf::st_sf(v, geometry = g), 4269)
}

test_that("units are clipped, merged per unit, and renamed", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(arcgis_features = fake_sgmc(),
                        download_metadata = function(...) invisible())
  ws <- geo_ws(dir)
  expect_message(raw <- get_geology(ws, out_dir = file.path(dir, "g"),
                                    meta_dir = file.path(dir, "m"),
                                    log_path = file.path(dir, "log.csv")),
                 "3 SGMC polygon\\(s\\), 2 unit\\(s\\)")
  out <- harmonize_geology(raw, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  g <- sf::st_read(out, quiet = TRUE)
  expect_equal(g$unit_name, c("Lodgepole Formation", "Gravel"))
  expect_equal(g$percent_of_watershed, c(60, 40))
  expect_equal(g$area_in_watershed_km2, c(0.6, 0.4))
  expect_equal(g$age_youngest[1], "Visean")
  expect_equal(g$age_oldest[1], "Tournaisian")
  expect_true(is.na(g$major_lith_2[1]))                 # blank became NA
  expect_match(read.csv(file.path(dir, "log.csv"))$source, "ScienceBase")
})

test_that("the USGS energy program copy is used when ScienceBase fails", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(
    arcgis_features = function(url, ...) {
      if (grepl("services.arcgis.com", url)) stop("Service not found")
      fake_sgmc()(url, ...)
    },
    download_metadata = function(...) invisible())
  ws <- geo_ws(dir)
  expect_message(raw <- get_geology(ws, out_dir = file.path(dir, "g"),
                                    meta_dir = file.path(dir, "m"),
                                    log_path = file.path(dir, "log.csv")),
                 "trying the USGS energy program copy")
  out <- harmonize_geology(raw, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  g <- sf::st_read(out, quiet = TRUE)
  expect_equal(g$generalized_lithology, c("Sedimentary, carbonate", "Unconsolidated, undifferentiated"))
  expect_match(read.csv(file.path(dir, "log.csv"))$source, "energy program")
})
