gdal_md <- function(f, ...) {
  txt <- sf::gdal_utils(if (grepl("gpkg$", f)) "vectorinfo" else "info", f, options = as.character(c(...)),
                        quiet = TRUE)
  strsplit(txt, "\n")[[1]]
}

test_that("rasters get a description, units, source, and stay COGs with their values", {
  dir <- withr::local_tempdir()
  r <- terra::rast(xmin = 0, xmax = 100, ymin = 0, ymax = 100, resolution = 10, crs = "EPSG:5070")
  terra::values(r) <- c(NA, 2:100)
  f <- file.path(dir, "slope_999999999999_10m.tif")
  terra::writeRaster(r, f, filetype = "COG", datatype = "FLT4S", NAflag = -9999)
  cat_file <- file.path(dir, "cat.csv")
  utils::write.csv(data.frame(layer = "terrain", source = "Derived", source_url = NA,
                              version = NA, retrieved = "2026-12-01",
                              processing = "Filled,\nthen   sloped", functions = "terrain_layers()",
                              harmonized_file = paste("a.tif;", f)), cat_file, row.names = FALSE)
  out <- embed_metadata(list(slope = f), catalog_file = cat_file, code_version = "abc123")
  expect_equal(out, f)
  md <- gdal_md(f)
  expect_true(any(grepl("TIFFTAG_IMAGEDESCRIPTION=slope_m_per_m (m/m): Slope", md, fixed = TRUE)))
  expect_true(any(grepl("units=m/m", md, fixed = TRUE)))
  expect_true(any(grepl("software=watershedharmonize .*; abc123", md)))
  expect_true(any(grepl("processing=Filled, then sloped", md, fixed = TRUE)))   # one line
  expect_true(any(grepl("retrieved=2026-12-01", md, fixed = TRUE)))
  expect_false(any(grepl("source_url=", md, fixed = TRUE)))                    # NA left out
  expect_true(any(grepl("LAYOUT=COG", md, fixed = TRUE)))
  expect_true(any(grepl("NoData Value=-9999", md, fixed = TRUE)))
  expect_true(any(grepl("STATISTICS_MEAN=51", md, fixed = TRUE)))             # 2..100, real stats
  expect_false(any(grepl("Mean=-9999", md, fixed = TRUE)))
  v <- terra::values(terra::rast(f))[, 1]
  expect_true(is.na(v[1]))
  expect_equal(v[2:100], 2:100)
})

test_that("GeoPackages get a layer description and one item per column", {
  dir <- withr::local_tempdir()
  g <- file.path(dir, "dams_999999999999.gpkg")
  sf::st_write(sf::st_sf(dam_name = "A", dam_height_m = 3,
                         geometry = sf::st_sfc(sf::st_point(c(1, 1)), crs = 5070)), g, quiet = TRUE)
  embed_metadata(list(dams = g))
  md <- gdal_md(g, "-so", "-al")
  expect_true(any(grepl("variable_dam_height_m=m; Dam height", md, fixed = TRUE)))
  expect_true(any(grepl("DESCRIPTION=dams: nid_id", md, fixed = TRUE)))
  d <- sf::st_read(g, quiet = TRUE)
  expect_equal(d$dam_name, "A")
  expect_equal(d$dam_height_m, 3)
})

test_that("CSV tables and missing files are skipped, and unnamed input is refused", {
  dir <- withr::local_tempdir()
  csv <- file.path(dir, "t.csv"); utils::write.csv(data.frame(a = 1), csv, row.names = FALSE)
  expect_length(embed_metadata(list(streamflow = csv, dem = file.path(dir, "none.tif"))), 0)
  expect_error(embed_metadata(list("x.tif")), "named by crosswalk layer")
})
