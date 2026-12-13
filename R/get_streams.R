#' Download NHDPlus HR stream flowlines for a watershed
#'
#' Queries the USGS NHDPlus High Resolution (NHDPlus HR) web service for the
#' network flowlines that touch a watershed and saves them unchanged as a
#' GeoPackage, with all of the service's attributes. Flowlines that cross the
#' boundary are kept whole; [harmonize_streams()] clips them.
#'
#' The service can time out on large requests or when it is unstable, and it
#' reports a timeout the same way as an area with no streams. So the
#' watershed's bounding box is split into tiles (2 x 2 by default), each tile
#' is queried separately and retried after a growing pause, and the tiles are
#' then combined: flowlines crossing tile edges are de-duplicated, and only
#' flowlines touching the watershed are kept. That gives the same result as
#' one whole-watershed query.
#'
#' If this watershed's streams were already downloaded, that file is reused,
#' as in [get_watershed()].
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column,
#'   such as the file from [get_watershed()].
#' @param tiles Number of tiles along each side of the bounding box.
#' @param attempts Tries per tile before giving up.
#' @param wait_s Seconds to wait after the first failed try; the wait grows
#'   with each try (`wait_s`, `2 * wait_s`, ...).
#' @param out_dir Folder for the downloaded flowlines.
#' @param meta_dir Folder for the web service's description (source metadata).
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved flowlines, `nhdplushr_flowlines_huc12_<HUC12>.gpkg`.
#'
#' @seealso [harmonize_streams()], then [harmonize_attributes()] with
#'   `layer = "streams"`.
#' @export
#' @examples
#' \dontrun{
#' ws_file      <- get_watershed("100301030801")
#' streams_file <- get_streams(ws_file)
#' }
get_streams <- function(watershed_file, tiles = 2, attempts = 4, wait_s = 15,
                        out_dir = "1_input/streams",
                        meta_dir = "1_input/source_metadata/streams",
                        log_path = "1_input/retrieval_log.csv",
                        refresh = FALSE) {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]
  service_url <- "https://hydro.nationalmap.gov/arcgis/rest/services/NHDPlus_HR/MapServer"
  out_file <- file.path(out_dir, paste0("nhdplushr_flowlines_huc12_", huc, ".gpkg"))

  if (file.exists(out_file) && !refresh) {
    message("Using existing stream download: ", out_file)
    return(out_file)
  }

  # Is the service up at all?
  service_ok <- tryCatch({
    readLines(paste0(service_url, "?f=json"), n = 1, warn = FALSE)
    TRUE
  }, error = function(e) FALSE, warning = function(w) FALSE)
  if (!service_ok) {
    stop("The USGS NHDPlus HR web service is not responding (", service_url, "). ",
         "This is a service outage, not a problem with HUC12 ", huc, ". ",
         "Wait and try again.", call. = FALSE)
  }

  cells <- watershed_tiles(boundary, tiles)

  # A failed request can either return nothing or raise an error inside
  # nhdplusTools (such as "subscript out of bounds"); both count as a failed try
  parts <- lapply(seq_along(cells), function(i) {
    with_retries(function() {
      suppressWarnings(
        nhdplusTools::get_nhdphr(AOI = cells[i], type = "networknhdflowline"))
    }, attempts = attempts, wait_s = wait_s)
  })

  failed <- which(vapply(parts, is.null, logical(1)))
  if (length(failed) > 0) {
    stop("NHDPlus HR did not return flowlines for ", length(failed), " of ",
         length(cells), " tiles of HUC12 ", huc, " after ", attempts, " attempts each. ",
         "The service is most likely timing out (it reports timeouts the same way ",
         "as an area with no streams). Wait and try again.", call. = FALSE)
  }

  flowlines <- combine_flowlines(parts, boundary)

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  sf::st_write(flowlines, out_file, delete_dsn = TRUE, quiet = TRUE)

  # Save the web service's description as source metadata. A failed
  # download gives a warning rather than stopping.
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  tryCatch(
    utils::download.file(paste0(service_url, "?f=pjson"),
                         file.path(meta_dir, "nhdplushr_mapserver.json"),
                         mode = "wb", quiet = TRUE),
    error = function(e) warning("Could not download metadata: ", service_url)
  )

  log_retrieval(
    layer   = "streams",
    source  = "USGS NHDPlus HR network flowlines via nhdplusTools::get_nhdphr(), queried in tiles",
    url     = service_url,
    version = paste0(nrow(flowlines), " flowlines from ", length(cells), " tiles; nhdplusTools ",
                     utils::packageVersion("nhdplusTools")),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Clip stream flowlines to the watershed in the output coordinate system
#'
#' Reprojects flowlines (from [get_streams()]) and clips them to the watershed
#' boundary, ready for [harmonize_attributes()] with `layer = "streams"`.
#' Only the boundary's geometry is used, so no watershed attributes are added.
#'
#' Attributes are not recalculated after clipping: `lengthkm`, the smoothed
#' elevations, and the drainage area still describe the whole original
#' flowline, so a clipped outlet flowline can report a minimum elevation below
#' the lowest point in the watershed.
#'
#' @param streams_file Path to the flowlines.
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param out_dir Folder for the clipped flowlines.
#'
#' @return The path of the clipped flowlines, `streams_<HUC12>.gpkg`.
#'
#' @export
#' @examples
#' \dontrun{
#' clipped <- harmonize_streams(streams_file, ws_file)
#' final   <- harmonize_attributes(clipped, "streams")
#' }
harmonize_streams <- function(streams_file, watershed_file, crs = 5070,
                              out_dir = "3_incremental/clipped") {
  clip_to_watershed(streams_file, watershed_file, crs, out_dir, prefix = "streams")
}

# Reproject a vector layer and clip it to the watershed, using only the
# boundary's geometry so no watershed attributes are added. Shared by streams
# and roads. Writes <prefix>_<HUC12>.gpkg to out_dir and returns its path.
clip_to_watershed <- function(in_file, watershed_file, crs, out_dir, prefix) {
  ws  <- sf::st_transform(sf::st_read(watershed_file, quiet = TRUE), crs)
  huc <- ws$huc12[1]
  v   <- sf::st_transform(sf::st_read(in_file, quiet = TRUE), crs)
  clipped <- suppressWarnings(sf::st_intersection(v, sf::st_geometry(ws)))

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, paste0(prefix, "_", huc, ".gpkg"))
  sf::st_write(clipped, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}

# The cells of an n x n grid over the boundary's bounding box that touch the
# boundary itself, so cells over empty corners are not queried.
watershed_tiles <- function(boundary, tiles = 2) {
  cells <- sf::st_make_grid(boundary, n = c(tiles, tiles))
  cells[lengths(sf::st_intersects(cells, boundary)) > 0]
}

# Call fetch() up to `attempts` times, waiting wait_s, 2 * wait_s, ... between
# tries. A result counts as success if it has at least one row; an error or an
# empty result counts as a failed try. Returns the result, or NULL if every
# try failed.
with_retries <- function(fetch, attempts = 4, wait_s = 15) {
  for (a in seq_len(attempts)) {
    p <- tryCatch(fetch(), error = function(e) NULL)
    if (!is.null(p) && NROW(p) > 0) return(p)
    if (a < attempts) Sys.sleep(wait_s * a)
  }
  NULL
}

# Combine tile results: remove flowlines returned by more than one tile (those
# crossing tile edges) and keep only flowlines that touch the watershed.
combine_flowlines <- function(parts, boundary) {
  flowlines <- do.call(rbind, parts)
  flowlines <- flowlines[!duplicated(flowlines$nhdplusid), ]
  # Base subsetting rather than sf::st_filter(), which needs dplyr installed
  b <- sf::st_transform(boundary, sf::st_crs(flowlines))
  flowlines[lengths(sf::st_intersects(flowlines, b)) > 0, ]
}
