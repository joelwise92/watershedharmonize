#' Build the common grid for a watershed
#'
#' Makes the empty raster ("template") that every layer is aligned to: the
#' watershed's bounding box in the output coordinate system, snapped outward
#' to whole multiples of the cell size. Snapping means grids for different
#' watersheds line up cell for cell with each other.
#'
#' @param ws The watershed boundary as an `sf` object, already in the output
#'   coordinate system.
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#'
#' @return A `SpatRaster` with no values.
#'
#' @export
#' @examples
#' ws <- sf::st_sf(geometry = sf::st_sfc(
#'   sf::st_polygon(list(rbind(c(3, 3), c(47, 3), c(47, 38), c(3, 38), c(3, 3)))),
#'   crs = 5070))
#' make_template(ws, crs = 5070, resolution_m = 10)   # extent 0 to 50, 0 to 40
make_template <- function(ws, crs = 5070, resolution_m = 10) {
  res <- resolution_m
  bb  <- sf::st_bbox(ws)
  terra::rast(
    xmin = floor(bb[["xmin"]] / res) * res,
    xmax = ceiling(bb[["xmax"]] / res) * res,
    ymin = floor(bb[["ymin"]] / res) * res,
    ymax = ceiling(bb[["ymax"]] / res) * res,
    resolution = res,
    crs = paste0("EPSG:", crs)
  )
}

#' Put a DEM on the common grid
#'
#' Reprojects the DEM onto the watershed's common grid (see
#' [make_template()]) with bilinear resampling, which suits continuous data
#' like elevation, then masks it to the watershed. Cells that touch the
#' watershed's edge keep their values (the `terra::mask()` default), so the
#' masked DEM reaches slightly past the boundary rather than cutting it short. The unmasked reprojection
#' is kept as an intermediate file. The result is a cloud-optimized GeoTIFF
#' with -9999 as the NoData value. Elevations keep the source's vertical
#' datum; no pits or flats are filled.
#'
#' @param dem_file Path to the DEM, such as the file from [get_dem()].
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#' @param out_dir Folder for the final DEM.
#' @param inc_dir Folder for the intermediate (unmasked) DEM.
#'
#' @return The path of the final DEM, `dem_<HUC12>_<resolution>m.tif`.
#'
#' @export
#' @examples
#' \dontrun{
#' harmonize_dem("1_input/dem/usgs_3dep_13_huc12_100301030801.tif",
#'               "1_input/watershed/wbd_huc12_100301030801.gpkg")
#' }
harmonize_dem <- function(dem_file, watershed_file, crs = 5070, resolution_m = 10,
                          out_dir = "4_product/data",
                          inc_dir = "3_incremental/reprojected") {
  ws       <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc      <- ws$huc12[1]
  template <- make_template(ws, crs, resolution_m)

  dem      <- terra::rast(dem_file)
  dem_proj <- terra::project(dem, template, method = "bilinear")

  dir.create(inc_dir, recursive = TRUE, showWarnings = FALSE)
  terra::writeRaster(dem_proj, file.path(inc_dir, paste0("dem_", huc, ".tif")),
                     overwrite = TRUE)

  dem_final <- terra::mask(dem_proj, terra::vect(ws))
  names(dem_final) <- "elevation_m"

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("dem_", huc, "_", resolution_m, "m.tif"))
  terra::writeRaster(dem_final, out_file, filetype = "COG", datatype = "FLT4S",
                     NAflag = -9999, overwrite = TRUE)
  out_file
}
