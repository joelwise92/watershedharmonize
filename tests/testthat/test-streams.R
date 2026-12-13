# Offline tests: tiling, retries, combining tiles, and clipping.

square <- function(xmin, ymin, size, crs = 5070) {
  sf::st_sfc(sf::st_polygon(list(rbind(c(xmin, ymin), c(xmin + size, ymin),
                                       c(xmin + size, ymin + size), c(xmin, ymin + size),
                                       c(xmin, ymin)))), crs = crs)
}

test_that("tiles cover the watershed and skip corners it doesn't touch", {
  # An L-shaped watershed whose bounding box is 0 to 200 each way; nothing
  # reaches the top-right quadrant (100 to 200 in both directions)
  l_shape <- sf::st_union(c(square(0, 0, 95), square(110, 0, 90), square(0, 110, 90)))
  ws <- sf::st_sf(huc12 = "999999999999", geometry = l_shape)
  cells <- watershedharmonize:::watershed_tiles(ws, tiles = 2)
  expect_length(cells, 3)
  expect_length(watershedharmonize:::watershed_tiles(ws, tiles = 1), 1)
})

test_that("a failed try is retried, and success is returned", {
  calls <- 0
  fetch <- function() {
    calls <<- calls + 1
    if (calls == 1) stop("subscript out of bounds")   # an error inside nhdplusTools
    if (calls == 2) return(data.frame())               # an empty result (timeout)
    data.frame(nhdplusid = 1)
  }
  out <- watershedharmonize:::with_retries(fetch, attempts = 4, wait_s = 0)
  expect_equal(calls, 3)
  expect_equal(out$nhdplusid, 1)
})

test_that("every try failing returns NULL after the set number of attempts", {
  calls <- 0
  fetch <- function() { calls <<- calls + 1; NULL }
  expect_null(watershedharmonize:::with_retries(fetch, attempts = 3, wait_s = 0))
  expect_equal(calls, 3)
})

test_that("combining tiles removes duplicates and flowlines outside the watershed", {
  ws <- sf::st_sf(huc12 = "999999999999", geometry = square(0, 0, 100))
  line <- function(x1, y1, x2, y2) sf::st_linestring(rbind(c(x1, y1), c(x2, y2)))
  tile1 <- sf::st_sf(nhdplusid = c(1, 2),
                     geometry = sf::st_sfc(line(10, 10, 60, 10), line(40, 50, 140, 50), crs = 5070))
  tile2 <- sf::st_sf(nhdplusid = c(2, 3),   # 2 crosses the tile edge, so it's in both
                     geometry = sf::st_sfc(line(40, 50, 140, 50), line(300, 300, 400, 300), crs = 5070))
  out <- watershedharmonize:::combine_flowlines(list(tile1, tile2), ws)
  expect_setequal(out$nhdplusid, c(1, 2))   # 3 is outside the watershed
})

test_that("harmonize_streams clips to the watershed without adding its attributes", {
  dir <- withr::local_tempdir()
  ws <- sf::st_sf(huc12 = "999999999999", name = "Test", geometry = square(0, 0, 100))
  ws_file <- file.path(dir, "ws.gpkg"); sf::st_write(ws, ws_file, quiet = TRUE)
  streams <- sf::st_sf(nhdplusid = 1, lengthkm = 0.2,
                       geometry = sf::st_sfc(sf::st_linestring(rbind(c(50, 50), c(250, 50))),
                                             crs = 5070))
  s_file <- file.path(dir, "s.gpkg"); sf::st_write(streams, s_file, quiet = TRUE)

  out <- harmonize_streams(s_file, ws_file, crs = 5070, out_dir = file.path(dir, "clipped"))
  expect_equal(basename(out), "streams_999999999999.gpkg")
  r <- sf::st_read(out, quiet = TRUE)
  expect_equal(as.numeric(sf::st_length(r)), 50)          # clipped at x = 100
  expect_equal(r$lengthkm, 0.2)                            # not recalculated, as documented
  expect_false(any(c("huc12", "name") %in% names(r)))     # no watershed attributes added
})

test_that("an existing stream download is reused", {
  dir <- withr::local_tempdir()
  ws_file <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = square(0, 0, 100)), ws_file, quiet = TRUE)
  existing <- file.path(dir, "nhdplushr_flowlines_huc12_999999999999.gpkg")
  file.create(existing)
  expect_message(out <- get_streams(ws_file, out_dir = dir), "existing stream download")
  expect_equal(out, existing)
})
