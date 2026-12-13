#' Download a HUC12 watershed boundary
#'
#' Downloads one 12-digit hydrologic unit (HUC12) boundary from the USGS
#' Watershed Boundary Dataset (WBD) and saves it unchanged as a GeoPackage.
#' Every other layer starts from this file.
#'
#' If the boundary was already downloaded, that file is reused. Raw files are
#' never edited, so an existing file is as valid as a new download, and
#' reusing it means the rest of a project can run while the USGS service is
#' down. The original download stays in the retrieval log. To download again,
#' delete the file or set `refresh = TRUE`.
#'
#' @param huc12 The 12-digit HUC12 code, as text (keep leading zeros), such as
#'   `"100301030801"`. Use [find_huc12()] to look one up from a point.
#' @param out_dir Folder for the downloaded boundary.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved boundary, `wbd_huc12_<HUC12>.gpkg`, with the
#'   WBD's own attributes (including `huc12`, `name`, `states`, `areasqkm`,
#'   `tohuc`, and `loaddate`).
#'
#' @seealso [harmonize_watershed()] to reproject it; [find_huc12()].
#' @export
#' @examples
#' \dontrun{
#' ws_file <- get_watershed("100301030801")   # Upper Tenderfoot Creek, MT
#' }
get_watershed <- function(huc12, out_dir = "1_input/watershed",
                          log_path = "1_input/retrieval_log.csv",
                          refresh = FALSE) {
  if (!is.character(huc12) || length(huc12) != 1 || !grepl("^[0-9]{12}$", huc12)) {
    stop("huc12 must be one 12-digit code given as text, such as \"100301030801\". ",
         "Numbers lose leading zeros, so keep the quotes.", call. = FALSE)
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("wbd_huc12_", huc12, ".gpkg"))

  if (file.exists(out_file) && !refresh) {
    message("Using existing watershed download: ", out_file)
    return(out_file)
  }

  # nhdplusTools returns nothing (with warnings) when the USGS service times
  # out, which looks the same as a HUC12 code that doesn't exist
  boundary <- tryCatch(
    suppressWarnings(nhdplusTools::get_huc(id = huc12, type = "huc12")),
    error = function(e) NULL)
  if (is.null(boundary) || nrow(boundary) == 0) {
    stop("No HUC12 boundary returned for ", huc12, ". If this code is correct ",
         "and has worked before, the USGS Watershed Boundary Dataset service is ",
         "most likely down or timing out: wait and try again. If the code is ",
         "new, check it with find_huc12().", call. = FALSE)
  }

  sf::st_write(boundary, out_file, delete_dsn = TRUE, quiet = TRUE)

  log_retrieval(
    layer   = "watershed_boundary",
    source  = "USGS Watershed Boundary Dataset via nhdplusTools::get_huc()",
    url     = "https://www.usgs.gov/national-hydrography/watershed-boundary-dataset",
    version = paste0("WBD record load date ", format(max(boundary$loaddate), "%Y-%m-%d"),
                     "; nhdplusTools ", utils::packageVersion("nhdplusTools")),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Reproject a watershed boundary to the output coordinate system
#'
#' Reads a downloaded boundary (from [get_watershed()]) and writes it in the
#' output coordinate system, ready for [harmonize_attributes()]. Attributes
#' are unchanged at this step.
#'
#' @param watershed_file Path to the boundary.
#' @param crs EPSG code of the output coordinate system.
#' @param out_dir Folder for the reprojected boundary.
#'
#' @return The path of the reprojected boundary, `watershed_<HUC12>.gpkg`.
#'
#' @export
#' @examples
#' \dontrun{
#' ws_clip  <- harmonize_watershed("1_input/watershed/wbd_huc12_100301030801.gpkg")
#' ws_final <- harmonize_attributes(ws_clip, "watershed_boundary")
#' }
harmonize_watershed <- function(watershed_file, crs = 5070,
                                out_dir = "3_incremental/clipped") {
  ws  <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc <- ws$huc12[1]
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("watershed_", huc, ".gpkg"))
  sf::st_write(ws, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}
