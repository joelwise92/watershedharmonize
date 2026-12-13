#' Download the 3DEP 10 m elevation model for a watershed
#'
#' Reads the USGS 3D Elevation Program (3DEP) 1/3 arc-second (about 10 m)
#' seamless DEM for a watershed plus a buffer, directly from the USGS server,
#' and saves it unchanged: no reprojection or resampling, which happens later
#' in [harmonize_dem()].
#'
#' 3DEP serves this DEM as 1 x 1 degree cloud-optimized GeoTIFF tiles named
#' by their northwest corner (for example, `n47w111` covers 46 to 47 N and
#' 111 to 110 W). Only the needed area of each tile is read.
#'
#' Each tile's metadata XML is saved, and its source date range and vertical
#' datum are written to `dem_tiles_<HUC12>.csv` and the retrieval log. The
#' seamless DEM is a mosaic of source projects flown in different years, so a
#' tile's date range spans all of its sources; it does not say when a given
#' cell was surveyed.
#'
#' @param watershed_file Path to the watershed boundary (any format `sf` reads)
#'   with a `huc12` column, such as the file the pipeline downloads from the
#'   Watershed Boundary Dataset.
#' @param buffer_m Buffer around the watershed, in meters, so later terrain
#'   calculations have data past the edge.
#' @param out_dir Folder for the downloaded DEM.
#' @param meta_dir Folder for the tiles' metadata and the tile date table.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#'
#' @return The path of the saved DEM, `usgs_3dep_13_huc12_<HUC12>.tif`.
#'
#' @seealso [harmonize_dem()] to put the DEM on the common grid;
#'   [dem_tile_info()] for the tile metadata.
#' @export
#' @examples
#' \dontrun{
#' dem_file <- get_dem("1_input/watershed/wbd_huc12_100301030801.gpkg")
#' }
get_dem <- function(watershed_file, buffer_m = 1000,
                    out_dir = "1_input/dem",
                    meta_dir = "1_input/source_metadata/dem",
                    log_path = "1_input/retrieval_log.csv") {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]

  # Buffer in meters (EPSG:5070), then convert back to lat/long for the tiles
  aoi <- sf::st_buffer(sf::st_transform(boundary, 5070), buffer_m)
  tile_ids <- dem_tile_ids(sf::st_bbox(sf::st_transform(aoi, 4269)))

  base <- "https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/13/TIFF/current"
  urls <- sprintf("%s/%s/USGS_13_%s.tif", base, tile_ids, tile_ids)

  # Read only the needed area of each tile straight from the server
  pieces <- lapply(urls, function(u) {
    r <- terra::rast(paste0("/vsicurl/", u))
    terra::crop(r, terra::project(terra::vect(aoi), terra::crs(r)))
  })
  dem <- if (length(pieces) == 1) pieces[[1]] else terra::merge(terra::sprc(pieces))
  names(dem) <- "elevation_m"

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("usgs_3dep_13_huc12_", huc, ".tif"))
  terra::writeRaster(dem, out_file, overwrite = TRUE)

  # Save the provider's metadata for each tile. A failed metadata download
  # gives a warning rather than stopping.
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  xml_files <- file.path(meta_dir, paste0("USGS_13_", tile_ids, ".xml"))
  for (i in seq_along(tile_ids)) {
    xml_url <- sub("\\.tif$", ".xml", urls[i])
    tryCatch(
      utils::download.file(xml_url, xml_files[i], mode = "wb", quiet = TRUE),
      error = function(e) warning("Could not download metadata: ", xml_url)
    )
  }

  # Source dates and vertical datum per tile
  info <- do.call(rbind, Map(dem_tile_info, xml_files, tile_ids))
  rownames(info) <- NULL
  utils::write.csv(info, file.path(meta_dir, paste0("dem_tiles_", huc, ".csv")),
                   row.names = FALSE)
  dts    <- sort(stats::na.omit(c(info$source_begin, info$source_end)))
  datums <- unique(stats::na.omit(info$vertical_datum))
  dates_txt <- if (length(dts) > 0) paste(dts[1], "to", dts[length(dts)]) else
    "not found in tile metadata"
  datum_txt <- if (length(datums) > 0) paste(datums, collapse = ", ") else
    "not found in tile metadata"

  log_retrieval(
    layer   = "dem",
    source  = "USGS 3DEP 1/3 arc-second seamless DEM (current), read via GDAL /vsicurl/",
    url     = paste(urls, collapse = "; "),
    version = paste0("3DEP current tiles: ", paste(tile_ids, collapse = ", "),
                     "; source dates ", dates_txt, " (range across all source projects",
                     " in the tiles; see dem_tiles_", huc, ".csv)",
                     "; vertical datum ", datum_txt,
                     "; cropped to watershed + ", buffer_m, " m buffer"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Source dates and vertical datum of a 3DEP tile
#'
#' Reads a 3DEP tile's FGDC metadata XML and returns the range of its source
#' dates and its vertical datum. Anything not found (for example, if USGS
#' changes the XML layout) is returned as `NA` rather than stopping.
#'
#' @param xml_file Path to the tile's metadata XML.
#' @param tile_id Tile name, such as `"n47w111"`.
#'
#' @return A one-row data frame: `tile`, `source_begin` and `source_end`
#'   (as written in the metadata, YYYY or YYYYMMDD), and `vertical_datum`.
#'
#' @export
#' @examples
#' dem_tile_info("no_such_file.xml", "n47w111")   # all NA, no error
dem_tile_info <- function(xml_file, tile_id) {
  info <- data.frame(tile = tile_id, source_begin = NA_character_,
                     source_end = NA_character_, vertical_datum = NA_character_,
                     stringsAsFactors = FALSE)
  if (!file.exists(xml_file)) return(info)
  doc <- tryCatch(xml2::read_xml(xml_file), error = function(e) NULL)
  if (is.null(doc)) return(info)

  # Dates are YYYY or YYYYMMDD; both sort correctly as text
  dates <- xml2::xml_text(xml2::xml_find_all(
    doc, ".//timeperd//begdate | .//timeperd//enddate | .//timeperd//caldate"))
  dates <- sort(dates[grepl("^[0-9]{4}", dates)])
  if (length(dates) > 0) {
    info$source_begin <- dates[1]
    info$source_end   <- dates[length(dates)]
  }
  datum <- xml2::xml_find_first(doc, ".//altsys/altdatum")
  if (!inherits(datum, "xml_missing")) info$vertical_datum <- xml2::xml_text(datum)
  info
}

# Names of the 1 x 1 degree 3DEP tiles a bounding box touches, in geographic
# coordinates (west longitudes negative). A tile is named by its northwest
# corner, so n47w111 covers latitudes 46 to 47 and longitudes -111 to -110.
dem_tile_ids <- function(bb) {
  lats <- seq(ceiling(bb[["ymin"]]), ceiling(bb[["ymax"]]))
  lons <- seq(ceiling(-bb[["xmax"]]), ceiling(-bb[["xmin"]]))
  tiles <- expand.grid(lat = lats, lon = lons)
  sprintf("n%02dw%03d", tiles$lat, tiles$lon)
}
