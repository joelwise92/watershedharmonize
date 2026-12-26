#' Download National Inventory of Dams records for a watershed
#'
#' Downloads dams from the U.S. Army Corps of Engineers National Inventory of
#' Dams (NID) public map service that lie inside a watershed or within a
#' distance of it, and saves them unchanged. The NID lists dams that are
#' high or significant hazard, or at least 25 feet tall and storing 15
#' acre-feet, or at least 6 feet tall and storing 50 acre-feet; smaller dams
#' are mostly missing.
#'
#' Only owner types are requested, not owner names: many dams are owned by
#' private individuals.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param buffer_m Distance from the watershed to search, in meters; 0 (the
#'   default) gives dams inside the watershed.
#' @param attempts Tries per page before giving up.
#' @param out_dir Folder for the download.
#' @param meta_dir Folder for the layer description.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved dams, `nid_dams_huc12_<HUC12>.gpkg`.
#'
#' @seealso [harmonize_dams()].
#' @export
#' @examples
#' \dontrun{
#' dams_file <- get_dams(ws_file, buffer_m = 10000)
#' }
get_dams <- function(watershed_file, buffer_m = 0, attempts = 3, out_dir = "1_input/dams",
                     meta_dir = "1_input/source_metadata/dams",
                     log_path = "1_input/retrieval_log.csv", refresh = FALSE) {
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  out_file <- file.path(out_dir, paste0("nid_dams_huc12_", huc, ".gpkg"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing dam download: ", out_file)
    return(out_file)
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  download_metadata(c("nid_layer.json" = paste0(nid_url(), "?f=pjson")), meta_dir)
  ws_a <- sf::st_union(sf::st_make_valid(sf::st_geometry(sf::st_transform(ws, 5070))))
  area <- sf::st_sf(geometry = if (buffer_m > 0) sf::st_buffer(ws_a, buffer_m) else ws_a)
  dams <- arcgis_features(nid_url(), area, nid_fields, order_field = "OBJECTID",
                          attempts = attempts, what = "National Inventory of Dams records")
  if (nrow(dams) > 0) {
    d <- as.numeric(sf::st_distance(sf::st_transform(dams, 5070), ws_a))
    dams <- dams[d <= buffer_m, ]
    dams$distance_km <- round(d[d <= buffer_m] / 1000, 2)
    dams <- dams[order(dams$distance_km), ]
  } else {
    dams$distance_km <- numeric(0)
  }
  dams$inside_watershed <- dams$distance_km == 0
  sf::st_write(dams, out_file, delete_dsn = TRUE, quiet = TRUE)
  message(nrow(dams), " dam(s) ", if (buffer_m > 0) paste0("within ", buffer_m / 1000, " km of ")
          else "in ", "", huc_label(huc), " ", huc)
  log_retrieval(
    layer   = "dams",
    source  = "U.S. Army Corps of Engineers National Inventory of Dams public map service",
    url     = nid_url(),
    version = paste0(nrow(dams), " dams within ", buffer_m, " m; owner names not requested"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Reproject dams and convert their attributes to metric units
#'
#' Reprojects the dams from [get_dams()] and renames and converts their
#' attributes with the crosswalk: heights and lengths from feet to meters,
#' storage from acre-feet to cubic meters, surface area from acres and
#' drainage area from square miles to square kilometers, and maximum
#' discharge from cubic feet per second to cubic meters per second.
#'
#' @param dams_file Path from [get_dams()].
#' @param crs EPSG code of the output coordinate system.
#' @param clip_dir Folder for the reprojected dams before renaming.
#' @param out_dir Folder for the final file.
#'
#' @return The path of the final dams, `dams_<HUC12>.gpkg`.
#' @export
harmonize_dams <- function(dams_file, crs = 5070, clip_dir = "3_incremental/clipped",
                           out_dir = "4_product/data") {
  dams <- sf::st_transform(sf::st_read(dams_file, quiet = TRUE), crs)
  huc  <- sub(".*_huc12_([0-9]{8,12})\\.gpkg$", "\\1", dams_file)
  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  moved <- file.path(clip_dir, paste0("dams_", huc, ".gpkg"))
  sf::st_write(dams, moved, delete_dsn = TRUE, quiet = TRUE)
  harmonize_attributes(moved, "dams", out_dir = out_dir)
}

nid_url <- function() {
  paste0("https://geospatial.sec.usace.army.mil/dls/rest/services/NID/",
         "National_Inventory_of_Dams_Public_Service/MapServer/0")
}

# Fields requested. Owner names and people's names are left out on purpose.
nid_fields <- list(
  character = c("NIDID", "FEDERAL_ID", "NAME", "OTHER_NAMES", "PRIMARY_OWNER_TYPE",
                "OWNER_TYPES", "STATE", "COUNTYSTATE", "RIVER_OR_STREAM", "PRIMARY_PURPOSE",
                "PURPOSES", "PRIMARY_DAM_TYPE", "DAM_TYPES", "YEARS_MODIFIED", "SPILLWAY_TYPE",
                "HAZARD_POTENTIAL", "CONDITION_ASSESSMENT", "OPERATIONAL_STATUS"),
  numeric   = c("DATA_UPDATED", "DAM_HEIGHT", "HYDRAULIC_HEIGHT", "STRUCTURAL_HEIGHT",
                "NID_HEIGHT", "DAM_LENGTH", "YEAR_COMPLETED", "NID_STORAGE", "MAX_STORAGE",
                "NORMAL_STORAGE", "SURFACE_AREA", "DRAINAGE_AREA", "MAX_DISCHARGE")
)
