# A 1 km square watershed; a perennial stream down the middle (x = 500) and an
# intermittent tributary from it to the east edge (y = 700).
road_fixture <- function(dir) {
  ln <- function(...) sf::st_linestring(rbind(...))
  ws <- file.path(dir, "watershed_999999999999.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999",
                         geometry = sf::st_sfc(sf::st_polygon(list(rbind(
                           c(0, 0), c(1000, 0), c(1000, 1000), c(0, 1000), c(0, 0)))), crs = 5070)),
               ws, quiet = TRUE)
  st <- file.path(dir, "streams_999999999999.gpkg")
  sf::st_write(sf::st_sf(nhdplus_id = c(1, 2), stream_name = c("Main Creek", NA),
                         stream_order = c(2L, 1L), feature_code = c(46006L, 46003L),
                         drainage_area_km2 = c(1, 0.2),
                         geometry = sf::st_sfc(ln(c(500, 1000), c(500, 0)),
                                               ln(c(1000, 700), c(500, 700)), crs = 5070)),
               st, quiet = TRUE)
  # Forest Service: an east-west road in two pieces that meet on the stream,
  # a north-south road across the tributary, and a road outside the watershed
  fs <- file.path(dir, "roads_999999999999.gpkg")
  sf::st_write(sf::st_sf(road_id = c("1A", "1B", "2", "9"), road_name = c("Ridge Rd", "Ridge Rd", NA, "Far Rd"),
                         geometry = sf::st_sfc(ln(c(0, 300), c(500, 300)), ln(c(500, 300), c(1000, 300)),
                                               ln(c(800, 0), c(800, 1000)), ln(c(2000, 0), c(2000, 1000)),
                                               crs = 5070)),
               fs, quiet = TRUE)
  # Census: a road that runs along the stream for 100 m
  tg <- file.path(dir, "roads_tiger_999999999999.gpkg")
  sf::st_write(sf::st_sf(road_id = "T1", road_name = "Creek Rd",
                         geometry = sf::st_sfc(ln(c(500, 800), c(500, 900), c(0, 900)), crs = 5070)),
               tg, quiet = TRUE)
  list(ws = ws, st = st, fs = fs, tg = tg)
}

test_that("crossings are found once each, with road and stream attributes", {
  dir <- withr::local_tempdir()
  f <- road_fixture(dir)
  expect_message(out <- road_stream_crossings(c(f$fs, f$tg), f$st, out_file = file.path(dir, "x.gpkg")),
                 "3 road-stream crossing\\(s\\) \\(roads: 2, roads_tiger: 1\\)")
  x <- sf::st_read(out, quiet = TRUE)
  expect_equal(nrow(x), 3)
  expect_equal(x$crossing_id, 1:3)
  main <- x[x$road_source == "roads" & x$x == 500, ]
  expect_equal(main$y, 300)                              # shared vertex counted once
  expect_equal(main$road_name, "Ridge Rd")
  expect_equal(main$stream_name, "Main Creek")
  expect_equal(main$stream_flow, "perennial")
  expect_equal(main$crossing_type, "cross")
  trib <- x[x$road_source == "roads" & x$x == 800, ]
  expect_equal(trib$y, 700)
  expect_equal(trib$stream_flow, "intermittent")
  expect_equal(trib$road_id, "2")
  ovl <- x[x$road_source == "roads_tiger", ]
  expect_equal(ovl$crossing_type, "overlap")
  expect_equal(c(ovl$x, ovl$y), c(500, 850))            # midpoint of the shared 100 m
})

test_that("names given to the road files become the road source", {
  dir <- withr::local_tempdir()
  f <- road_fixture(dir)
  out <- suppressMessages(road_stream_crossings(c(fs = f$fs), f$st, out_file = file.path(dir, "x.gpkg")))
  expect_equal(unique(sf::st_read(out, quiet = TRUE)$road_source), "fs")
})

test_that("no crossings still writes an empty layer", {
  dir <- withr::local_tempdir()
  f <- road_fixture(dir)
  far <- file.path(dir, "far.gpkg")
  sf::st_write(sf::st_sf(road_id = "9", geometry = sf::st_sfc(
    sf::st_linestring(rbind(c(2000, 0), c(2000, 900))), crs = 5070)), far, quiet = TRUE)
  expect_message(out <- road_stream_crossings(far, f$st, out_file = file.path(dir, "x.gpkg")),
                 "^0 road-stream")
  expect_equal(nrow(sf::st_read(out, quiet = TRUE)), 0)
})

test_that("road density is reported for the watershed and stream buffers", {
  dir <- withr::local_tempdir()
  f <- road_fixture(dir)
  out <- road_density(c(fs = f$fs, census = f$tg), f$ws, f$st, buffers_m = c(100, 30),
                      out_file = file.path(dir, "d.csv"))
  d <- utils::read.csv(out)
  expect_equal(nrow(d), 6)
  expect_equal(unique(d$huc12), 999999999999)
  w <- d[d$road_source == "fs" & d$zone == "watershed", ]
  expect_equal(w$zone_area_km2, 1)
  expect_equal(w$road_length_km, 2)                     # the road outside is not counted
  expect_equal(w$road_density_km_km2, 2)
  expect_equal(w$stream_length_km, 1.5)
  expect_equal(w$n_crossings, 2)
  expect_equal(w$crossings_per_stream_km, 1.333)
  b <- d[d$road_source == "fs" & d$zone == "stream buffer" & d$buffer_m == 30, ]
  expect_equal(b$road_length_km, 0.12, tolerance = 1e-3)           # 60 m across each band
  expect_equal(b$zone_area_km2, 0.0882, tolerance = 0.01)
  expect_equal(b$road_density_km_km2, 0.12 / 0.0882, tolerance = 0.01)
  expect_equal(d$buffer_m[d$road_source == "fs"], c(NA, 30, 100))  # sorted
  cen <- d[d$road_source == "census" & d$zone == "watershed", ]
  expect_equal(cen$road_length_km, 0.6)                 # 100 m along the stream + 500 m west
  expect_equal(cen$n_crossings, 1)
})

test_that("a road layer with no roads still gets rows and a crossing count of 0", {
  dir <- withr::local_tempdir()
  f <- road_fixture(dir)
  none <- file.path(dir, "roads_blm_999999999999.gpkg")
  sf::st_write(sf::st_sf(route_id = character(0), geometry = sf::st_sfc(crs = 5070)) |>
                 sf::st_cast("LINESTRING"), none, quiet = TRUE)
  expect_no_warning(expect_message(
    road_stream_crossings(c(f$tg, none), f$st, out_file = file.path(dir, "x.gpkg")),
    "roads_tiger: 1, roads_blm: 0"))
  expect_no_warning(road_density(none, f$ws, f$st, out_file = file.path(dir, "e.csv")))
  d <- utils::read.csv(road_density(c(f$tg, none), f$ws, f$st, buffers_m = 30,
                                    out_file = file.path(dir, "d.csv")),
                       colClasses = c(huc12 = "character"))
  blm <- d[d$road_source == "roads_blm", ]
  expect_equal(nrow(blm), 2)
  expect_equal(blm$road_length_km, c(0, 0))
  expect_equal(blm$n_crossings[1], 0)
  expect_equal(d$huc12[1], "999999999999")
})

test_that("road density without streams gives the watershed rows only", {
  dir <- withr::local_tempdir()
  f <- road_fixture(dir)
  d <- utils::read.csv(road_density(f$fs, f$ws, out_file = file.path(dir, "d.csv")))
  expect_equal(nrow(d), 1)
  expect_equal(d$road_source, "roads")
  expect_true(is.na(d$n_crossings))
})
