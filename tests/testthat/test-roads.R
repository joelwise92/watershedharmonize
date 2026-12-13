# Offline tests: query URL, error detection, paging, empty layers, clipping.

square <- function(xmin, ymin, size, crs = 4269) {
  sf::st_sfc(sf::st_polygon(list(rbind(c(xmin, ymin), c(xmin + size, ymin),
                                       c(xmin + size, ymin + size), c(xmin, ymin + size),
                                       c(xmin, ymin)))), crs = crs)
}

test_that("the query asks for the bounding box, page, and fields in NAD83", {
  bb <- c(xmin = -111.05, ymin = 46.89, xmax = -110.83, ymax = 47.01)
  url <- watershedharmonize:::roads_query_url("https://example.org/MapServer/0", bb,
                                              offset = 2000, page_size = 2000)
  expect_match(url, "^https://example.org/MapServer/0/query\\?")
  expect_match(url, "resultOffset=2000")
  expect_match(url, "resultRecordCount=2000")
  expect_match(url, "inSR=4269")
  expect_match(url, "outSR=4269")
  expect_match(url, utils::URLencode("-111.05,46.89,-110.83,47.01", reserved = TRUE), fixed = TRUE)
  expect_match(url, "gis_miles")
})

test_that("an error reply from the service is recognized", {
  expect_true(watershedharmonize:::is_service_error('{"error":{"code":500,"message":"x"}}'))
  expect_true(watershedharmonize:::is_service_error('  { "error" : {} }'))
  expect_false(watershedharmonize:::is_service_error('{"type":"FeatureCollection","features":[]}'))
})

test_that("pages are requested until one is short or empty", {
  offsets <- c()
  page <- function(n) sf::st_sf(id = seq_len(n), geometry = rep(sf::st_sfc(sf::st_point(c(0, 0))), n))
  get_page <- function(offset) {
    offsets <<- c(offsets, offset)
    if (offset < 4) page(2) else page(1)   # two full pages of 2, then a short one
  }
  parts <- watershedharmonize:::fetch_pages(get_page, page_size = 2)
  expect_equal(offsets, c(0, 2, 4))
  expect_equal(sum(vapply(parts, nrow, integer(1))), 5)

  offsets <- c()
  none <- watershedharmonize:::fetch_pages(function(offset) { offsets <<- c(offsets, offset); NULL }, 2)
  expect_length(none, 0)
  expect_equal(offsets, 0)
})

test_that("an empty GeoJSON page reads as no roads; a full one is labeled NAD83", {
  dir <- withr::local_tempdir()
  empty <- file.path(dir, "empty.geojson")
  writeLines('{"type":"FeatureCollection","features":[]}', empty)
  expect_null(watershedharmonize:::read_roads_page(empty))

  full <- file.path(dir, "full.geojson")
  writeLines('{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"id":"123"},
    "geometry":{"type":"LineString","coordinates":[[-111,46.9],[-110.9,46.95]]}}]}', full)
  r <- watershedharmonize:::read_roads_page(full)
  expect_equal(nrow(r), 1)
  expect_equal(sf::st_crs(r)$epsg, 4269L)
})

test_that("a watershed with no forest roads gets an empty layer with every column", {
  e <- watershedharmonize:::empty_roads()
  expect_equal(nrow(e), 0)
  expect_true(all(c("id", "name", "gis_miles", "openforuseto") %in% names(e)))
  expect_type(e$gis_miles, "double")
  expect_type(e$id, "character")
  expect_equal(sf::st_crs(e)$epsg, 4269L)
})

test_that("only roads touching the watershed itself are kept", {
  ws <- sf::st_sf(huc12 = "999999999999", geometry = square(-111, 46.9, 0.1))
  line <- function(x1, y1, x2, y2) sf::st_linestring(rbind(c(x1, y1), c(x2, y2)))
  roads <- sf::st_sf(id = c("in", "crosses", "out"), geometry = sf::st_sfc(
    line(-110.98, 46.92, -110.95, 46.95), line(-110.95, 46.95, -110.85, 46.95),
    line(-110.5, 46.5, -110.4, 46.5), crs = 4269))
  expect_setequal(watershedharmonize:::keep_touching(roads, ws)$id, c("in", "crosses"))
})

test_that("harmonize_roads clips roads, and an empty layer passes through every step", {
  dir <- withr::local_tempdir()
  ws <- sf::st_sf(huc12 = "999999999999", geometry = square(-111, 46.9, 0.1))
  ws_file <- file.path(dir, "ws.gpkg"); sf::st_write(ws, ws_file, quiet = TRUE)

  roads <- watershedharmonize:::empty_roads()
  roads <- rbind(roads, sf::st_sf(
    as.data.frame(lapply(sf::st_drop_geometry(roads), function(x) if (is.numeric(x)) 1 else "a")),
    geometry = sf::st_sfc(sf::st_linestring(rbind(c(-110.95, 46.95), c(-110.85, 46.95))), crs = 4269)))
  r_file <- file.path(dir, "roads.gpkg"); sf::st_write(roads, r_file, quiet = TRUE)
  out <- harmonize_roads(r_file, ws_file, crs = 5070, out_dir = file.path(dir, "clipped"))
  r <- sf::st_read(out, quiet = TRUE)
  expect_equal(basename(out), "roads_999999999999.gpkg")
  expect_equal(sf::st_crs(r)$epsg, 5070L)
  expect_lt(as.numeric(sf::st_length(r)), as.numeric(sf::st_length(sf::st_transform(roads, 5070))))

  # Empty: clip, then the default crosswalk's roads rows
  e_file <- file.path(dir, "empty.gpkg"); sf::st_write(watershedharmonize:::empty_roads(), e_file, quiet = TRUE)
  e_out <- harmonize_roads(e_file, ws_file, out_dir = file.path(dir, "clipped2"))
  final <- harmonize_attributes(e_out, "roads", out_dir = file.path(dir, "final"))
  f <- sf::st_read(final, quiet = TRUE)
  expect_equal(nrow(f), 0)
  expect_true(all(c("road_id", "road_length_km", "open_for_use_to") %in% names(f)))
})

test_that("the default crosswalk's road fields are all requested from the service", {
  cw <- read.csv(crosswalk_path())
  kept <- cw$source_attribute[cw$layer == "roads" & cw$keep]
  requested <- unlist(watershedharmonize:::road_fields)
  expect_true(all(kept %in% requested))
})

test_that("a failed metadata download warns once and leaves no partial file", {
  before <- getOption("timeout")
  dir <- withr::local_tempdir()
  bad <- paste0("file://", file.path(dir, "does_not_exist.xml"))
  good_src <- file.path(dir, "src.json"); writeLines("{}", good_src)
  expect_warning(
    saved <- watershedharmonize:::download_metadata(
      c("a.json" = paste0("file://", good_src), "b.xml" = bad), file.path(dir, "meta")),
    "Could not download provider metadata b.xml")
  expect_equal(basename(saved), "a.json")
  expect_false(file.exists(file.path(dir, "meta", "b.xml")))
  expect_equal(getOption("timeout"), before)   # time limit is put back
})
