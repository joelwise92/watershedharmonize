test_that("the pilot's buffered area touches its four 3DEP tiles", {
  # Upper Tenderfoot Creek plus about 1 km, in geographic coordinates
  bb <- c(xmin = -111.058, ymin = 46.882, xmax = -110.820, ymax = 47.015)
  expect_setequal(watershedharmonize:::dem_tile_ids(bb),
                  c("n47w111", "n48w111", "n47w112", "n48w112"))
})

test_that("an area inside one tile needs only that tile", {
  bb <- c(xmin = -110.9, ymin = 46.2, xmax = -110.1, ymax = 46.8)
  expect_equal(watershedharmonize:::dem_tile_ids(bb), "n47w111")
})

test_that("tile metadata gives the source date range and vertical datum", {
  info <- dem_tile_info(test_path("fixtures", "USGS_13_n47w111.xml"), "n47w111")
  expect_equal(info$tile, "n47w111")
  expect_equal(info$source_begin, "19580101")
  expect_equal(info$source_end, "20221007")
  expect_equal(info$vertical_datum, "North American Vertical Datum of 1988")
})

test_that("missing or unreadable metadata gives NA, not an error", {
  info <- dem_tile_info(tempfile(fileext = ".xml"), "n47w111")
  expect_true(all(is.na(info[c("source_begin", "source_end", "vertical_datum")])))

  bad <- withr::local_tempfile(fileext = ".xml")
  writeLines("this is not xml <", bad)
  info <- dem_tile_info(bad, "n47w111")
  expect_true(is.na(info$source_begin))
})
