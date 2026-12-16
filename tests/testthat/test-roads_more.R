# Offline tests: Census and BLM downloads are replaced with local files.

has_zip <- function() Sys.which("zip") != "" || Sys.getenv("R_ZIPCMD") != ""

sq <- function(x0, y0, size, crs = 4269) {
  sf::st_sfc(sf::st_polygon(list(rbind(c(x0, y0), c(x0 + size, y0), c(x0 + size, y0 + size),
                                       c(x0, y0 + size), c(x0, y0)))), crs = crs)
}
line <- function(x1, y1, x2, y2) sf::st_linestring(rbind(c(x1, y1), c(x2, y2)))

zip_shapefile <- function(x, dir, name) {
  d <- file.path(dir, name); dir.create(d)
  sf::st_write(x, file.path(d, paste0(name, ".shp")), quiet = TRUE)
  zf <- normalizePath(file.path(dir, paste0(name, ".zip")), mustWork = FALSE)
  withr::with_dir(d, utils::zip(zf, list.files(), flags = "-q"))
  zf
}

ws_file <- function(dir) {
  f <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq(-111, 46.9, 0.1)), f, quiet = TRUE)
  f
}

test_that("counties touching the watershed are found by FIPS code", {
  skip_if_not(has_zip(), "no zip program")
  dir <- withr::local_tempdir()
  counties <- sf::st_sf(STATEFP = c("30", "30", "30"), COUNTYFP = c("013", "059", "099"),
                        geometry = c(sq(-111.5, 46.5, 0.55), sq(-110.95, 46.5, 0.6), sq(-109, 46, 0.5)))
  zf <- zip_shapefile(counties, dir, "cb_2024_us_county_500k")
  ws <- sf::st_read(ws_file(dir), quiet = TRUE)
  expect_equal(watershedharmonize:::tiger_county_geoids(ws, zf), c("30013", "30059"))
})

test_that("get_roads_tiger joins counties, keeps vehicle roads touching the watershed, and logs", {
  skip_if_not(has_zip(), "no zip program")
  dir <- withr::local_tempdir()
  src <- file.path(dir, "src"); dir.create(src)
  counties <- sf::st_sf(STATEFP = c("30", "30"), COUNTYFP = c("013", "059"),
                        geometry = c(sq(-111.5, 46.5, 0.55), sq(-110.95, 46.5, 0.6)))
  cz <- zip_shapefile(counties, src, "cb_2024_us_county_500k")
  r1 <- sf::st_sf(LINEARID = c("1", "2", "3"), FULLNAME = c("Main St", NA, "Far Rd"),
                  RTTYP = c("M", NA, "C"), MTFCC = c("S1400", "S1820", "S1400"),
                  geometry = sf::st_sfc(line(-110.99, 46.95, -110.95, 46.95),   # in, local road
                                        line(-110.98, 46.92, -110.97, 46.92),   # in, bike path
                                        line(-111.4, 46.6, -111.3, 46.6), crs = 4269))  # outside
  r2 <- sf::st_sf(LINEARID = "4", FULLNAME = "Forest Rd 586", RTTYP = "M", MTFCC = "S1500",
                  geometry = sf::st_sfc(line(-110.93, 46.95, -110.85, 46.95), crs = 4269))
  z1 <- zip_shapefile(r1, src, "tl_2024_30013_roads")
  z2 <- zip_shapefile(r2, src, "tl_2024_30059_roads")
  fetched <- character(0)
  local_mocked_bindings(fetch_file = function(url, dest, attempts = 3, what = "file", ...) {
    fetched <<- c(fetched, basename(url))
    file.copy(file.path(src, basename(url)), dest, overwrite = TRUE)
    if (!file.exists(dest)) stop("not found")
    invisible(dest)
  })
  log <- file.path(dir, "log.csv")
  ws <- ws_file(dir)
  out <- get_roads_tiger(ws, year = 2024, out_dir = file.path(dir, "t"),
                         meta_dir = file.path(dir, "m"), log_path = log)
  r <- sf::st_read(out, quiet = TRUE)
  expect_setequal(r$LINEARID, c("1", "4"))          # bike path and far road dropped
  expect_equal(basename(out), "tiger_roads_2024_huc12_999999999999.gpkg")
  expect_setequal(fetched, c("cb_2024_us_county_500k.zip", "tl_2024_30013_roads.zip",
                             "tl_2024_30059_roads.zip"))
  expect_match(read.csv(log)$version, "TIGER/Line 2024; counties 30013, 30059; 2 segments")

  # Clip and rename with the crosswalk
  clipped <- harmonize_roads(out, ws, out_dir = file.path(dir, "c"), prefix = "roads_tiger")
  expect_equal(basename(clipped), "roads_tiger_999999999999.gpkg")
  final <- sf::st_read(harmonize_attributes(clipped, "roads_tiger", out_dir = file.path(dir, "f")),
                       quiet = TRUE)
  expect_true(all(c("road_id", "road_name", "route_type", "feature_class_code") %in% names(final)))
})

test_that("an older county file is used when this year's is not published yet", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(fetch_file = function(url, dest, ...) {
    if (grepl("GENZ2024", url)) stop("404")
    writeLines("zip", dest); invisible(dest)
  })
  f <- watershedharmonize:::tiger_counties_file(2024, dir, attempts = 1)
  expect_equal(basename(f), "cb_2023_us_county_500k.zip")
})

test_that("get_roads_blm pages through each layer and keeps roads touching the watershed", {
  dir <- withr::local_tempdir()
  feature <- function(id, x1, x2) sprintf(
    '{"type":"Feature","properties":{"GlobalID":"{%s}","ROUTE_PRMRY_NM":"Route %s","PLAN_ASSET_CLASS":"RD","GIS_MILES":1.5},"geometry":{"type":"LineString","coordinates":[[%s,46.95],[%s,46.95]]}}',
    id, id, x1, x2)
  fc <- function(...) sprintf('{"type":"FeatureCollection","features":[%s]}', paste(c(...), collapse = ","))
  # Layer 0: two full pages of 2 (one road outside the watershed), then empty.
  # Layer 1: one short page.
  replies <- list(
    "/0/" = list(fc(feature("A", -110.99, -110.95), feature("B", -110.5, -110.4)),
                 fc(feature("C", -110.93, -110.85), feature("D", -110.92, -110.9)),
                 fc()),
    "/1/" = list(fc(feature("E", -110.97, -110.96))))
  seen <- c("/0/" = 0, "/1/" = 0)
  local_mocked_bindings(fetch_file = function(url, dest, ...) {
    if (grepl("f=pjson", url)) { writeLines("{}", dest); return(invisible(dest)) }   # metadata
    key <- if (grepl("/0/query", url)) "/0/" else "/1/"
    seen[[key]] <<- seen[[key]] + 1
    expect_match(url, sprintf("resultOffset=%d", (seen[[key]] - 1) * 2))
    writeLines(replies[[key]][[seen[[key]]]], dest); invisible(dest)
  })
  out <- get_roads_blm(ws_file(dir), page_size = 2, out_dir = file.path(dir, "b"),
                       meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv"))
  r <- sf::st_read(out, quiet = TRUE)
  expect_setequal(r$ROUTE_PRMRY_NM, c("Route A", "Route C", "Route D", "Route E"))
  expect_equal(r$blm_layer[r$ROUTE_PRMRY_NM == "Route E"], "1")
  expect_equal(sf::st_crs(r)$epsg, 4269L)
  expect_equal(unname(seen), c(3, 1))
  expect_true(all(file.exists(file.path(dir, "m", paste0("blm_gtlf_public_display_layer", 0:1, ".json")))))
})

test_that("a watershed without BLM routes gets an empty layer that harmonizes cleanly", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(fetch_file = function(url, dest, ...) {
    writeLines('{"type":"FeatureCollection","features":[]}', dest); invisible(dest)
  })
  ws <- ws_file(dir)
  out <- get_roads_blm(ws, out_dir = file.path(dir, "b"), meta_dir = file.path(dir, "m"),
                       log_path = file.path(dir, "log.csv"))
  clipped <- harmonize_roads(out, ws, out_dir = file.path(dir, "c"), prefix = "roads_blm")
  final <- sf::st_read(harmonize_attributes(clipped, "roads_blm", out_dir = file.path(dir, "f")),
                       quiet = TRUE)
  expect_equal(nrow(final), 0)
  expect_true(all(c("road_name", "asset_class", "public_access", "road_length_km") %in% names(final)))
})

test_that("an error reply from the BLM service is retried, then reported", {
  dir <- withr::local_tempdir()
  local_mocked_bindings(fetch_file = function(url, dest, ...) {
    writeLines('{"error":{"code":500,"message":"down"}}', dest); invisible(dest)
  })
  expect_error(get_roads_blm(ws_file(dir), attempts = 2, wait_s = 0, out_dir = file.path(dir, "b"),
                             meta_dir = file.path(dir, "m"), log_path = file.path(dir, "log.csv")),
               "did not return BLM roads \\(layer 0\\)")
})
