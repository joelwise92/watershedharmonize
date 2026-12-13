# A small synthetic watershed and DEM, so these tests need no downloads.
make_test_inputs <- function(dir) {
  # A 1 km square watershed in EPSG:5070, deliberately off the 10 m grid
  sq <- sf::st_polygon(list(rbind(c(-1140003, 2750004), c(-1139003, 2750004),
                                  c(-1139003, 2751004), c(-1140003, 2751004),
                                  c(-1140003, 2750004))))
  ws <- sf::st_sf(huc12 = "999999999999", geometry = sf::st_sfc(sq, crs = 5070))
  ws_file <- file.path(dir, "ws.gpkg")
  sf::st_write(ws, ws_file, quiet = TRUE)

  # A DEM in geographic coordinates (as 3DEP is), covering more than the
  # watershed, with elevation rising to the east
  ext <- sf::st_bbox(sf::st_transform(sf::st_buffer(ws, 500), 4269))
  dem <- terra::rast(xmin = ext[["xmin"]], xmax = ext[["xmax"]],
                     ymin = ext[["ymin"]], ymax = ext[["ymax"]],
                     resolution = 1 / 10800, crs = "EPSG:4269")
  dem <- terra::init(dem, "col") + 2000
  dem_file <- file.path(dir, "dem.tif")
  terra::writeRaster(dem, dem_file)
  list(ws = ws, ws_file = ws_file, dem_file = dem_file)
}

test_that("the common grid is snapped to whole cells", {
  ws <- make_test_inputs(withr::local_tempdir())$ws
  tmpl <- make_template(ws, crs = 5070, resolution_m = 10)
  e <- as.vector(terra::ext(tmpl))
  expect_equal(e %% 10, c(0, 0, 0, 0), ignore_attr = TRUE)
  expect_equal(terra::res(tmpl), c(10, 10))
  # Snapped outward, so the grid contains the whole watershed
  bb <- sf::st_bbox(ws)
  expect_lte(e[["xmin"]], bb[["xmin"]])
  expect_gte(e[["xmax"]], bb[["xmax"]])
})

test_that("harmonize_dem writes a masked DEM on the common grid", {
  dir <- withr::local_tempdir()
  inp <- make_test_inputs(dir)
  out <- harmonize_dem(inp$dem_file, inp$ws_file, crs = 5070, resolution_m = 10,
                       out_dir = file.path(dir, "out"),
                       inc_dir = file.path(dir, "inc"))

  expect_equal(basename(out), "dem_999999999999_10m.tif")
  expect_true(file.exists(file.path(dir, "inc", "dem_999999999999.tif")))

  r <- terra::rast(out)
  expect_equal(names(r), "elevation_m")
  expect_true(terra::same.crs(r, "EPSG:5070"))
  expect_equal(terra::res(r), c(10, 10))
  tmpl <- make_template(inp$ws, 5070, 10)
  expect_true(terra::compareGeom(r, tmpl, stopOnError = FALSE))

  # Exactly the cells inside or touching the watershed's edge have values
  inside <- terra::values(terra::rasterize(terra::vect(inp$ws), tmpl, touches = TRUE),
                          mat = FALSE)
  v <- terra::values(r, mat = FALSE)
  expect_equal(is.na(v), is.na(inside))
  expect_equal(sum(!is.na(v)), 101 * 101)  # 100 x 100 inside, plus the edge

  # Elevations come from the source DEM (2000 plus a column count), not zeros
  expect_true(all(v[!is.na(v)] > 2000))
})
