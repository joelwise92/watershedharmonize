# These tests stop before any download, so they run offline.

test_that("coordinates given as text are refused", {
  expect_error(find_huc12("35.11, -106.30"), "two separate numbers")
})

test_that("latitude and longitude in the wrong order are caught", {
  expect_error(find_huc12(35.11, -106.30), "looks swapped")
})

test_that("out-of-range coordinates are caught", {
  expect_error(find_huc12(lon = -200, lat = 45), "looks swapped")
  expect_error(find_huc12(lon = -110, lat = 95), "looks swapped")
})

test_that("missing values are refused", {
  expect_error(find_huc12(NA_real_, 45), "two separate numbers")
})
