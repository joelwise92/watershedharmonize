#' Put Atlas 14 rainfall grids on the common grid as intensity
#'
#' For each grid zip from [get_precip()]:
#'
#' 1. reads the ASCII grid straight from the zip (the zip is not changed);
#' 2. gives it NAD83 geographic coordinates if the file has none;
#' 3. crops it to the watershed plus a 2 km buffer, so no cells are missing
#'    at the edge;
#' 4. converts depth in thousandths of an inch over the storm to intensity in
#'    mm/hr;
#' 5. resamples it (bilinear) onto the common grid (see [make_template()]) and
#'    masks it to the watershed.
#'
#' The conversion factor comes from the crosswalk row for the layer (such as
#' `precip_2yr_30m`) when there is one, so it is recorded in one place;
#' otherwise it is 0.0254 divided by the duration in hours. The source grids
#' have 800 m cells, so the 10 m output is smooth rather than detailed.
#'
#' @param precip_files Grid zip paths from [get_precip()].
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crosswalk_file Crosswalk table; see [crosswalk_path()].
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#' @param out_dir Folder for the rasters.
#'
#' @return A named vector of raster paths, `<layer>_<HUC12>_<resolution>m.tif`,
#'   named by layer.
#'
#' @export
#' @examples
#' \dontrun{
#' precip_rasters <- harmonize_precip(get_precip(ws_file), ws_file)
#' }
harmonize_precip <- function(precip_files, watershed_file, crosswalk_file = crosswalk_path(),
                             crs = 5070, resolution_m = 10, out_dir = "4_product/data") {
  ws       <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc      <- ws$huc12[1]
  template <- make_template(ws, crs, resolution_m)
  aoi      <- terra::vect(sf::st_buffer(ws, 2000))
  cw       <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  files <- vapply(unname(precip_files), function(f) {
    layer  <- precip_layer_name(basename(f))
    factor <- precip_factor(layer, cw)

    asc <- grep("\\.asc$", utils::unzip(f, list = TRUE)$Name, value = TRUE)[1]
    if (is.na(asc)) stop("No .asc grid inside ", f, call. = FALSE)
    r <- terra::rast(paste0("/vsizip/", normalizePath(f, winslash = "/"), "/", asc))
    if (terra::crs(r) == "") terra::crs(r) <- "EPSG:4269"

    r <- terra::crop(r, terra::project(aoi, terra::crs(r)))
    r <- r * factor
    r <- terra::project(r, template, method = "bilinear")
    r <- terra::mask(r, terra::vect(ws))
    names(r) <- layer

    out <- file.path(out_dir, paste0(layer, "_", huc, "_", resolution_m, "m.tif"))
    terra::writeRaster(r, out, filetype = "COG", datatype = "FLT4S",
                       NAflag = -9999, overwrite = TRUE)
    out
  }, character(1))
  names(files) <- vapply(unname(precip_files), function(f) precip_layer_name(basename(f)),
                         character(1))
  files
}

# Layer name from a NOAA file name: inw2yr30ma.zip -> precip_2yr_30m
precip_layer_name <- function(zip_name) {
  pattern <- "^[a-z]+([0-9]+yr)([0-9]+[mhd])a\\.zip$"
  if (!grepl(pattern, zip_name)) {
    stop("\"", zip_name, "\" is not a NOAA Atlas 14 grid file name ",
         "(such as inw2yr30ma.zip).", call. = FALSE)
  }
  sub(pattern, "precip_\\1_\\2", zip_name)
}

# Depth (0.001 in) to intensity (mm/hr): from the crosswalk if it has a kept
# row for the layer, otherwise 0.0254 / duration in hours.
precip_factor <- function(layer, cw) {
  row <- cw[cw$layer == layer & toupper(cw$keep) == "TRUE", ]
  if (nrow(row) > 1) stop("More than one crosswalk row for ", layer, call. = FALSE)
  if (nrow(row) == 1 && !is.na(row$multiply_by)) return(as.numeric(row$multiply_by))
  0.0254 / duration_hours(sub("^precip_[0-9]+yr_", "", layer))
}
