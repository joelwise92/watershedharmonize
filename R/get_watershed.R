#' Download a watershed boundary (HUC12, or a whole HUC10 or HUC8)
#'
#' Downloads one hydrologic unit boundary from the USGS Watershed Boundary
#' Dataset (WBD) and saves it as a GeoPackage. Every other layer starts from
#' this file. Usually this is a HUC12; a 10- or 8-digit code gives the whole
#' HUC10 or HUC8 as one watershed, so that flow routing and connectivity run
#' through the entire unit instead of stopping at HUC12 boundaries.
#'
#' The WBD attributes are kept unchanged. For a HUC10 or HUC8 a `huc12` column
#' holding the unit's own code is added, because every layer function names
#' its files from that column.
#'
#' If the boundary was already downloaded, that file is reused. Raw files are
#' never edited, so an existing file is as valid as a new download, and
#' reusing it means the rest of a project can run while the USGS service is
#' down. The original download stays in the retrieval log. To download again,
#' delete the file or set `refresh = TRUE`.
#'
#' @param huc12 The hydrologic unit code, as text (keep leading zeros): 12
#'   digits for a HUC12 (such as `"100301030801"`), or 10 or 8 digits for a
#'   whole HUC10 or HUC8. Use [find_huc12()] to look a HUC12 up from a point;
#'   its first 10 or 8 digits are the HUC10 and HUC8 that contain it.
#' @param out_dir Folder for the downloaded boundary.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved boundary, `wbd_huc12_<code>.gpkg` (or
#'   `wbd_huc10_`, `wbd_huc08_`), with the WBD's own attributes (including the
#'   code, `name`, `states`, `areasqkm`, and `loaddate`).
#'
#' @seealso [harmonize_watershed()] to reproject it; [find_huc12()].
#' @export
#' @examples
#' \dontrun{
#' ws_file <- get_watershed("100301030801")   # Upper Tenderfoot Creek, MT
#' basin   <- get_watershed("1003010308")     # all of Tenderfoot Creek (HUC10)
#' }
get_watershed <- function(huc12, out_dir = "1_input/watershed",
                          log_path = "1_input/retrieval_log.csv",
                          refresh = FALSE) {
  if (!is.character(huc12) || length(huc12) != 1 || !grepl("^([0-9]{8}|[0-9]{10}|[0-9]{12})$", huc12)) {
    stop("huc12 must be one 12-, 10-, or 8-digit code given as text, such as ",
         "\"100301030801\". Numbers lose leading zeros, so keep the quotes.", call. = FALSE)
  }
  level <- huc_level(huc12)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("wbd_", level, "_", huc12, ".gpkg"))

  if (file.exists(out_file) && !refresh) {
    message("Using existing watershed download: ", out_file)
    return(out_file)
  }

  # nhdplusTools returns nothing (with warnings) when the USGS service times
  # out, which looks the same as a HUC12 code that doesn't exist
  boundary <- tryCatch(
    suppressWarnings(nhdplusTools::get_huc(id = huc12, type = level)),
    error = function(e) NULL)
  if (is.null(boundary) || nrow(boundary) == 0) {
    stop("No ", huc_label(huc12), " boundary returned for ", huc12, ". If this code is correct ",
         "and has worked before, the USGS Watershed Boundary Dataset service is ",
         "most likely down or timing out: wait and try again. If the code is ",
         "new, check it with find_huc12().", call. = FALSE)
  }

  if (level != "huc12") {
    # Every layer function names its files from the huc12 column
    g <- sf::st_union(sf::st_make_valid(sf::st_geometry(boundary)))
    boundary <- sf::st_sf(sf::st_drop_geometry(boundary)[1, , drop = FALSE], geometry = g)
    boundary$huc12 <- huc12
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
#' are unchanged at this step, except that HUC10 and HUC8 boundaries, which
#' the WBD gives no downstream code, get an empty `tohuc`.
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
  # Only the WBD's HUC12 layer has tohuc (the next unit downstream); give
  # HUC10 and HUC8 boundaries an empty one so every boundary has the same columns
  if (!"tohuc" %in% names(ws)) ws$tohuc <- NA_character_
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0("watershed_", huc, ".gpkg"))
  sf::st_write(ws, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}

# WBD level of a hydrologic unit code: huc12, huc10, or huc08.
huc_level <- function(code) switch(as.character(nchar(code)), `12` = "huc12", `10` = "huc10",
                                   `8` = "huc08", stop("Not a 12-, 10-, or 8-digit code: ", code,
                                                       call. = FALSE))

# "HUC12", "HUC10", or "HUC8", for messages and titles.
huc_label <- function(code) {
  n <- nchar(code)
  if (n %in% c(8, 10)) paste0("HUC", n) else "HUC12"
}
