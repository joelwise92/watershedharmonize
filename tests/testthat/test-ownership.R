# Offline tests: PAD-US replies are replaced with local GeoJSON.

# A strip from x0 to x1 spanning the whole height of a 100 m watershed
rect <- function(x0, x1, crs = 5070) {
  sf::st_sfc(sf::st_polygon(list(rbind(c(x0, -10), c(x1, -10), c(x1, 110), c(x0, 110), c(x0, -10)))),
             crs = crs)
}

sq <- function(x0, y0, size, crs = 5070) {
  sf::st_sfc(sf::st_polygon(list(rbind(c(x0, y0), c(x0 + size, y0), c(x0 + size, y0 + size),
                                       c(x0, y0 + size), c(x0, y0)))), crs = crs)
}

test_that("get_ownership saves PAD-US areas touching the watershed", {
  dir <- withr::local_tempdir()
  ws <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq(-111, 46.9, 0.1, 4269)), ws, quiet = TRUE)
  poly <- function(name, x0) sprintf(
    '{"type":"Feature","properties":{"FeatClass":"Fee","Own_Type":"FED","Own_Name":"USFS","Mang_Type":"FED","Mang_Name":"%s","Unit_Nm":"Test NF","GIS_Acres":100},"geometry":{"type":"Polygon","coordinates":[[[%s,46.92],[%s,46.92],[%s,46.98],[%s,46.98],[%s,46.92]]]}}',
    name, x0, x0 + 0.04, x0 + 0.04, x0, x0)
  local_mocked_bindings(fetch_file = function(url, dest, ...) {
    if (grepl("f=pjson", url)) { writeLines("{}", dest); return(invisible(dest)) }
    writeLines(sprintf('{"type":"FeatureCollection","features":[%s,%s]}',
                       poly("USFS", -110.99), poly("Far", -109)), dest)
    invisible(dest)
  })
  out <- get_ownership(ws, out_dir = file.path(dir, "o"), meta_dir = file.path(dir, "m"),
                       log_path = file.path(dir, "log.csv"))
  a <- sf::st_read(out, quiet = TRUE)
  expect_equal(a$Mang_Name, "USFS")                    # the far area is dropped
  expect_match(read.csv(file.path(dir, "log.csv"))$version, "1 areas touching")
})

test_that("harmonize_ownership fills private ground, rasterizes managers, and builds a legend", {
  dir <- withr::local_tempdir()
  ws <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq(0, 0, 100)), ws, quiet = TRUE)
  # West 40 m Forest Service, east 30 m BLM (partly outside), middle uncovered
  areas <- sf::st_sf(
    FeatClass = "Fee", Category = "Fee", Own_Type = "FED", Own_Name = c("USFS", "BLM"),
    Loc_Own = NA, Mang_Type = "FED", Mang_Name = c("USFS", "BLM"), Loc_Mang = NA, Des_Tp = NA,
    Unit_Nm = c("Test NF", "Test BLM"), Pub_Access = "OA", GAP_Sts = "3", Src_Date = "2024",
    GIS_Acres = c(10, 20),
    geometry = c(rect(-10, 40), rect(70, 120)))
  areas <- sf::st_transform(areas, 4269)
  f <- file.path(dir, "pad.gpkg"); sf::st_write(areas, f, quiet = TRUE)

  out <- harmonize_ownership(f, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_named(out, c("ownership", "ownership_manager", "legend"))

  v <- sf::st_read(out[["ownership"]], quiet = TRUE)
  expect_setequal(v$manager_name, c("USFS", "BLM", "Private or unknown"))
  expect_equal(sum(as.numeric(sf::st_area(v))), 100 * 100, tolerance = 1)   # covers the watershed exactly

  leg <- read.csv(out[["legend"]])
  expect_equal(leg$manager_name, c("Private or unknown", "BLM", "USFS"))
  expect_equal(sum(leg$area_km2), 0.01, tolerance = 1e-6)
  r <- terra::rast(out[["ownership_manager"]])
  at <- function(x, y) unname(terra::values(r)[terra::cellFromXY(r, cbind(x, y)), 1])
  expect_true(terra::is.factor(r))
  expect_equal(terra::cats(r)[[1]]$manager[terra::cats(r)[[1]]$value == 0], "Private or unknown")
  expect_equal(at(15, 50), leg$code[leg$manager_name == "USFS"])
  expect_equal(at(85, 50), leg$code[leg$manager_name == "BLM"])
  expect_equal(at(55, 50), 0)
})

test_that("a watershed with no PAD-US land is all private or unknown", {
  dir <- withr::local_tempdir()
  ws <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq(0, 0, 100)), ws, quiet = TRUE)
  f <- file.path(dir, "pad.gpkg"); sf::st_write(watershedharmonize:::empty_layer(watershedharmonize:::padus_fields), f, quiet = TRUE)
  out <- harmonize_ownership(f, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_equal(sf::st_read(out[["ownership"]], quiet = TRUE)$manager_name, "Private or unknown")
  expect_equal(unique(as.vector(terra::values(terra::rast(out[["ownership_manager"]]), na.rm = TRUE))), 0)
})

test_that("ownership flows into the data dictionary with EML-ready types", {
  dir <- withr::local_tempdir()
  ws <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq(0, 0, 100)), ws, quiet = TRUE)
  areas <- sf::st_transform(sf::st_sf(
    FeatClass = "Fee", Category = "Fee", Own_Type = "FED", Own_Name = "USFS", Loc_Own = NA,
    Mang_Type = "FED", Mang_Name = "USFS", Loc_Mang = NA, Des_Tp = "NF", Unit_Nm = "Test NF",
    Pub_Access = "OA", GAP_Sts = "3", Src_Date = "2024", GIS_Acres = 10,
    geometry = rect(-10, 50)), 4269)
  f <- file.path(dir, "pad.gpkg"); sf::st_write(areas, f, quiet = TRUE)
  out <- harmonize_ownership(f, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  files <- watershedharmonize:::dictionary_files(list(ownership = out))
  expect_named(files, c("ownership", "ownership_manager"))
  dict <- read.csv(build_data_dictionary(files, out_file = file.path(dir, "dict.csv")))
  expect_true(all(c("manager_name", "owner_type", "public_access", "ownership_manager_code") %in% dict$variable))
  expect_equal(watershedharmonize:::eml_attribute_table(dict, "ownership_manager", TRUE)$cls, "character")
})

test_that("an invalid PAD-US polygon (duplicate vertices, self-crossing) does not stop the download", {
  dir <- withr::local_tempdir()
  ws <- file.path(dir, "ws.gpkg")
  sf::st_write(sf::st_sf(huc12 = "999999999999", geometry = sq(-111, 46.9, 0.1, 4269)), ws, quiet = TRUE)
  # A bow-tie ring with a repeated vertex: invalid on the sphere and in the plane
  bowtie <- '{"type":"Feature","properties":{"FeatClass":"Fee","Mang_Name":"USFS","GIS_Acres":1},"geometry":{"type":"Polygon","coordinates":[[[-110.99,46.92],[-110.95,46.98],[-110.95,46.98],[-110.95,46.92],[-110.99,46.98],[-110.99,46.92]]]}}'
  local_mocked_bindings(fetch_file = function(url, dest, ...) {
    if (grepl("f=pjson", url)) { writeLines("{}", dest); return(invisible(dest)) }
    writeLines(sprintf('{"type":"FeatureCollection","features":[%s]}', bowtie), dest); invisible(dest)
  })
  out <- get_ownership(ws, out_dir = file.path(dir, "o"), meta_dir = file.path(dir, "m"),
                       log_path = file.path(dir, "log.csv"))
  expect_equal(nrow(sf::st_read(out, quiet = TRUE)), 1)
  h <- harmonize_ownership(out, ws, clip_dir = file.path(dir, "c"), out_dir = file.path(dir, "d"))
  expect_true(all(file.exists(h)))
})
