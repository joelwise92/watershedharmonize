#' Download USFS National Forest System roads for a watershed
#'
#' Queries the USDA Forest Service Enterprise Data Warehouse (EDW) map service
#' `EDW_RoadBasic_01`, layer 0 ("National Forest System Roads"), for road
#' segments touching a watershed, and saves them unchanged as a GeoPackage in
#' the service's coordinate system (NAD83 geographic, EPSG:4269). Segments
#' that cross the boundary are kept whole; [harmonize_roads()] clips them.
#'
#' Only National Forest System roads are included. County, state, and private
#' roads are not, so a watershed outside national forest land gets an empty
#' (but valid) roads layer with the same columns.
#'
#' The service returns at most 2,000 segments per request, so results are
#' requested in pages. A failed request is retried after a growing pause. EDW
#' road data are updated daily from the national forests' databases, so the
#' retrieval date is the effective version. The layer description, its
#' metadata record, and the national FGDC metadata record are saved as source
#' metadata.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column,
#'   such as the file from [get_watershed()].
#' @param attempts Tries per page before giving up.
#' @param wait_s Seconds to wait after the first failed try; the wait grows
#'   with each try.
#' @param page_size Segments per request (the service's maximum is 2,000).
#' @param out_dir Folder for the downloaded roads.
#' @param meta_dir Folder for the provider's metadata.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved roads, `usfs_nfs_roads_huc12_<HUC12>.gpkg`.
#'
#' @seealso [harmonize_roads()], then [harmonize_attributes()] with
#'   `layer = "roads"`.
#' @export
#' @examples
#' \dontrun{
#' roads_file <- get_roads(ws_file)
#' }
get_roads <- function(watershed_file, attempts = 3, wait_s = 15, page_size = 2000,
                      out_dir = "1_input/roads",
                      meta_dir = "1_input/source_metadata/roads",
                      log_path = "1_input/retrieval_log.csv",
                      refresh = FALSE) {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]
  layer_url <- "https://apps.fs.usda.gov/arcx/rest/services/EDW/EDW_RoadBasic_01/MapServer/0"
  out_file <- file.path(out_dir, paste0("usfs_nfs_roads_huc12_", huc, ".gpkg"))

  if (file.exists(out_file) && !refresh) {
    message("Using existing road download: ", out_file)
    return(out_file)
  }

  service_ok <- tryCatch({
    readLines(paste0(layer_url, "?f=json"), n = 1, warn = FALSE)
    TRUE
  }, error = function(e) FALSE, warning = function(w) FALSE)
  if (!service_ok) {
    stop("The USFS road map service is not responding (", layer_url, "). ",
         "This is a service outage, not a problem with ", huc_label(huc), " ", huc, ". ",
         "Wait and try again.", call. = FALSE)
  }

  bb <- sf::st_bbox(sf::st_transform(boundary, 4269))

  # One page of results: an sf object, or NULL when the page is empty
  query_page <- function(offset) {
    url <- roads_query_url(layer_url, bb, offset, page_size)
    tmp <- tempfile(fileext = ".geojson")
    ok <- FALSE
    for (a in seq_len(attempts)) {
      ok <- tryCatch({
        utils::download.file(url, tmp, mode = "wb", quiet = TRUE)
        !is_service_error(paste(readLines(tmp, n = 5, warn = FALSE), collapse = ""))
      }, error = function(e) FALSE, warning = function(w) FALSE)
      if (ok) break
      if (a < attempts) Sys.sleep(wait_s * a)
    }
    if (!ok) {
      stop("The USFS road service did not return roads for ", huc_label(huc), " ", huc,
           " after ", attempts, " tries. This is most likely a service problem; ",
           "wait and try again.", call. = FALSE)
    }
    read_roads_page(tmp)
  }

  parts <- fetch_pages(query_page, page_size)
  roads <- if (length(parts) == 0) {
    empty_roads()
  } else {
    keep_touching(do.call(rbind, parts), boundary)
  }

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  sf::st_write(roads, out_file, delete_dsn = TRUE, quiet = TRUE)

  # Provider's metadata; a failed download gives a warning rather than stopping
  download_metadata(c(
    "usfs_roads_layer0.json"         = paste0(layer_url, "?f=pjson"),
    "usfs_roads_layer0_metadata.xml" = paste0(layer_url, "/metadata"),
    "S_USA.RoadCore_FS.xml"          = "https://data.fs.usda.gov/geodata/edw/edw_resources/meta/S_USA.RoadCore_FS.xml"
  ), meta_dir)

  log_retrieval(
    layer   = "roads",
    source  = "USFS National Forest System Roads (EDW_RoadBasic_01 map service, layer 0)",
    url     = layer_url,
    version = paste0("EDW road data, updated daily from national forest databases; ",
                     nrow(roads), " segments touching the watershed"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Clip roads to the watershed in the output coordinate system
#'
#' Reprojects road segments (from [get_roads()], [get_roads_tiger()], or
#' [get_roads_blm()]) and clips them to the
#' watershed boundary, ready for [harmonize_attributes()] with
#' `layer = "roads"`. Only the boundary's geometry is used, so no watershed
#' attributes are added. Attributes such as `gis_miles` still describe the
#' whole road segment, not the clipped piece. An empty roads layer stays
#' empty.
#'
#' @param roads_file Path to the roads.
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param crs EPSG code of the output coordinate system.
#' @param out_dir Folder for the clipped roads.
#' @param prefix Start of the output file name: `"roads"` for Forest Service
#'   roads, `"roads_tiger"` for [get_roads_tiger()], `"roads_blm"` for
#'   [get_roads_blm()].
#'
#' @return The path of the clipped roads, `<prefix>_<HUC12>.gpkg`.
#'
#' @export
#' @examples
#' \dontrun{
#' clipped <- harmonize_roads(roads_file, ws_file)
#' final   <- harmonize_attributes(clipped, "roads")
#' }
harmonize_roads <- function(roads_file, watershed_file, crs = 5070,
                            out_dir = "3_incremental/clipped", prefix = "roads") {
  clip_to_watershed(roads_file, watershed_file, crs, out_dir, prefix = prefix)
}

# Fields requested from the road service: every attribute except internal IDs
# and the service's own geometry-length field. Numeric fields are listed
# separately so an empty result still has the right column types.
road_fields <- list(
  numeric   = c("bmp", "emp", "seg_length", "gis_miles"),
  character = c("rte_cn", "id", "name", "symbol_code", "symbol_name", "jurisdiction",
                "system", "route_status", "oper_maint_level", "objective_maint_level",
                "functional_class", "surface_type", "lanes", "primary_maintainer",
                "county", "congressional_district", "admin_org", "service_life",
                "level_of_service", "pfsr_classification", "managing_org", "loc_error",
                "openforuseto")
)

# Query URL for one page of road segments intersecting a bounding box (in
# EPSG:4269), returned as GeoJSON in EPSG:4269.
roads_query_url <- function(layer_url, bb, offset, page_size) {
  params <- c(
    where             = "1=1",
    geometry          = paste(bb[["xmin"]], bb[["ymin"]], bb[["xmax"]], bb[["ymax"]], sep = ","),
    geometryType      = "esriGeometryEnvelope",
    inSR              = "4269",
    spatialRel        = "esriSpatialRelIntersects",
    outFields         = paste(c(road_fields$character, road_fields$numeric), collapse = ","),
    outSR             = "4269",
    orderByFields     = "objectid",
    resultOffset      = as.character(offset),
    resultRecordCount = as.character(page_size),
    f                 = "geojson"
  )
  paste0(layer_url, "/query?",
         paste0(names(params), "=",
                vapply(params, utils::URLencode, character(1), reserved = TRUE),
                collapse = "&"))
}

# The ArcGIS service reports problems as JSON with an "error" member, with a
# normal (200) status, so a download can succeed and still be an error.
is_service_error <- function(text) {
  grepl('^\\s*\\{\\s*"error"', text)
}

# Read one downloaded page: NULL if it has no features, else an sf object in
# NAD83. GeoJSON is always read as WGS84, but the coordinates were requested
# in NAD83 (outSR = 4269), so they are relabeled rather than transformed.
read_roads_page <- function(file) {
  txt <- paste(readLines(file, warn = FALSE), collapse = "")
  if (grepl('"features"\\s*:\\s*\\[\\s*\\]', txt)) return(NULL)
  suppressWarnings(sf::st_set_crs(sf::st_read(file, quiet = TRUE), 4269))
}

# Request pages until one comes back empty or short. get_page(offset) returns
# an sf object or NULL.
fetch_pages <- function(get_page, page_size) {
  parts  <- list()
  offset <- 0
  repeat {
    p <- get_page(offset)
    if (is.null(p)) break
    parts[[length(parts) + 1]] <- p
    if (nrow(p) < page_size) break
    offset <- offset + page_size
  }
  parts
}

# An empty roads layer with every requested column, for watersheds with no
# National Forest System roads, so later steps work the same way.
empty_roads <- function() {
  fields <- c(road_fields$character, road_fields$numeric)
  cols <- lapply(fields, function(f) if (f %in% road_fields$numeric) numeric(0) else character(0))
  names(cols) <- fields
  sf::st_sf(as.data.frame(cols, stringsAsFactors = FALSE), geometry = sf::st_sfc(crs = 4269))
}

# Keep features that touch the watershed itself, not just its bounding box.
# Polygons from large public datasets (such as PAD-US) are often slightly
# invalid, which spherical (s2) geometry refuses, so for polygons the test
# uses a repaired copy in a projected system; the features kept are the
# originals, unchanged. Lines keep the original test.
keep_touching <- function(x, boundary) {
  if (nrow(x) == 0) return(x)
  polys <- any(sf::st_geometry_type(x) %in% c("POLYGON", "MULTIPOLYGON"))
  if (polys) {
    xg <- sf::st_make_valid(sf::st_transform(sf::st_geometry(x), 5070))
    b  <- sf::st_make_valid(sf::st_transform(sf::st_geometry(boundary), 5070))
  } else {
    xg <- sf::st_geometry(x)
    b  <- sf::st_transform(sf::st_geometry(boundary), sf::st_crs(x))
  }
  x[lengths(sf::st_intersects(xg, b)) > 0, ]
}
