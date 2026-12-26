#' Download NHDPlus HR waterbodies for a watershed
#'
#' Downloads the NHDPlus High Resolution waterbodies (lakes, ponds,
#' reservoirs, swamps and marshes, ice masses, and playas) that touch a
#' watershed from the USGS NHDPlus HR map service, and saves them unchanged.
#' Waterbodies that cross the boundary are kept whole; [harmonize_waterbodies()]
#' clips them.
#'
#' The layer is queried directly, page by page, rather than through
#' nhdplusTools: the service often times out, and a direct query reports a
#' timeout as an error instead of as an area with no waterbodies.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param attempts Tries per page before giving up.
#' @param wait_s Seconds to wait after the first failed try; the wait grows
#'   with each try.
#' @param out_dir Folder for the download.
#' @param meta_dir Folder for the layer description.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved waterbodies, `nhdplushr_waterbodies_huc12_<HUC12>.gpkg`.
#'
#' @seealso [harmonize_waterbodies()].
#' @export
#' @examples
#' \dontrun{
#' wb_file <- get_waterbodies(ws_file)
#' }
get_waterbodies <- function(watershed_file, attempts = 4, wait_s = 15,
                            out_dir = "1_input/waterbodies",
                            meta_dir = "1_input/source_metadata/waterbodies",
                            log_path = "1_input/retrieval_log.csv", refresh = FALSE) {
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  out_file <- file.path(out_dir, paste0("nhdplushr_waterbodies_huc12_", huc, ".gpkg"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing waterbody download: ", out_file)
    return(out_file)
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  download_metadata(c("nhdplushr_waterbody_layer.json" = paste0(waterbody_url(), "?f=pjson")),
                    meta_dir)
  wb <- arcgis_features(waterbody_url(), ws, waterbody_fields, page_size = 1000,
                        attempts = attempts, wait_s = wait_s, order_field = "OBJECTID",
                        what = "NHDPlus HR waterbodies")
  sf::st_write(wb, out_file, delete_dsn = TRUE, quiet = TRUE)
  message(nrow(wb), " waterbod", if (nrow(wb) == 1) "y" else "ies", " touch ", huc_label(huc), " ", huc)
  log_retrieval(
    layer   = "waterbodies",
    source  = "USGS NHDPlus HR NHDWaterbody layer (map service layer 9), queried directly",
    url     = waterbody_url(),
    version = paste0(nrow(wb), " waterbodies"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Clip waterbodies to the watershed and rename their attributes
#'
#' Reprojects the waterbodies from [get_waterbodies()], clips them to the
#' watershed, adds each one's area inside the watershed and the name of its
#' feature type (see [nhd_waterbody_types_path()]), and renames attributes
#' with the crosswalk. `waterbody_area_km2` still describes the whole
#' waterbody.
#'
#' @param waterbodies_file Path from [get_waterbodies()].
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param clip_dir Folder for the clipped waterbodies before renaming.
#' @param out_dir Folder for the final file.
#'
#' @return The path of the final waterbodies, `waterbodies_<HUC12>.gpkg`.
#' @export
harmonize_waterbodies <- function(waterbodies_file, watershed_file, crs = 5070,
                                  clip_dir = "3_incremental/clipped",
                                  out_dir = "4_product/data") {
  ws   <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc  <- ws$huc12[1]
  ws_g <- sf::st_union(sf::st_make_valid(sf::st_geometry(ws)))
  wb   <- sf::st_transform(sf::st_read(waterbodies_file, quiet = TRUE), crs)
  if (nrow(wb) > 0) {
    wb <- suppressWarnings(sf::st_intersection(sf::st_make_valid(wb), ws_g))
    wb <- suppressWarnings(sf::st_collection_extract(wb, "POLYGON"))
  }
  wb$area_in_watershed_km2 <- round(as.numeric(sf::st_area(wb)) / 1e6, 6)
  types <- utils::read.csv(nhd_waterbody_types_path(), stringsAsFactors = FALSE)
  wb$type_name <- types$type_name[match(wb$ftype, types$ftype)]
  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  clipped <- file.path(clip_dir, paste0("waterbodies_", huc, ".gpkg"))
  sf::st_write(wb, clipped, delete_dsn = TRUE, quiet = TRUE)
  harmonize_attributes(clipped, "waterbodies", out_dir = out_dir)
}

#' Path to the NHD waterbody feature type table
#'
#' NHD waterbody feature types (`ftype`) and their names.
#'
#' @return The path of `nhd_waterbody_types.csv` in the installed package.
#' @export
#' @examples
#' read.csv(nhd_waterbody_types_path())
nhd_waterbody_types_path <- function() {
  system.file("extdata", "nhd_waterbody_types.csv", package = "watershedharmonize",
              mustWork = TRUE)
}

waterbody_url <- function() {
  "https://hydro.nationalmap.gov/arcgis/rest/services/NHDPlus_HR/MapServer/9"
}

# Fields requested from the waterbody layer (fdate comes as milliseconds).
waterbody_fields <- list(
  character = c("permanent_identifier", "gnis_id", "gnis_name", "reachcode", "vpuid",
                "purpcode"),
  numeric   = c("fdate", "resolution", "areasqkm", "elevation", "ftype", "fcode",
                "visibilityfilter", "nhdplusid", "onoffnet", "burn")
)
