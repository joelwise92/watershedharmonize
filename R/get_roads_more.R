#' Download Census TIGER/Line roads for a watershed
#'
#' Downloads the Census Bureau's TIGER/Line "All Roads" files for every county
#' the watershed touches, keeps the road segments that touch the watershed,
#' and saves them unchanged (in NAD83, EPSG:4269, as published). TIGER/Line
#' covers public roads of every jurisdiction (interstates to county and local
#' roads) and many private roads and four-wheel-drive trails, so it fills in
#' what [get_roads()] (National Forest System roads only) leaves out. It is
#' weaker on unpaved backcountry roads, and many forest roads appear in both
#' sources, so the two are kept as separate layers rather than merged.
#'
#' Counties are found with the Census cartographic boundary file for the same
#' year (or the closest earlier year available), which is saved once in
#' `out_dir` and reused.
#'
#' **Road classes.** `MTFCC` is the Census feature class code. By default only
#' vehicle roads are kept: S1100 primary road, S1200 secondary road, S1400
#' local road, S1500 vehicular trail (4WD), S1630 ramp, S1640 service drive,
#' S1730 alley, S1740 private road for service vehicles, and S1780 parking lot
#' road. Walkways (S1710), stairways (S1720), winter trails (S1810), bike paths
#' (S1820), bridle paths (S1830), and Census internal-use lines (S1750) are
#' left out unless listed in `mtfcc`.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param year TIGER/Line release year.
#' @param mtfcc Census feature class codes to keep; `NULL` keeps all.
#' @param attempts Tries per file before giving up.
#' @param out_dir Folder for the roads and the cached county files.
#' @param meta_dir Folder for source metadata.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved roads, `tiger_roads_<year>_huc12_<HUC12>.gpkg`.
#'
#' @seealso [harmonize_roads()] with `prefix = "roads_tiger"`, then
#'   [harmonize_attributes()] with `layer = "roads_tiger"`.
#' @export
#' @examples
#' \dontrun{
#' tiger <- get_roads_tiger(ws_file)
#' tiger_final <- harmonize_attributes(harmonize_roads(tiger, ws_file, prefix = "roads_tiger"),
#'                                     "roads_tiger")
#' }
get_roads_tiger <- function(watershed_file, year = 2024,
                            mtfcc = c("S1100", "S1200", "S1400", "S1500", "S1630", "S1640",
                                      "S1730", "S1740", "S1780"),
                            attempts = 3,
                            out_dir = "1_input/roads_tiger",
                            meta_dir = "1_input/source_metadata/roads_tiger",
                            log_path = "1_input/retrieval_log.csv",
                            refresh = FALSE) {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]
  out_file <- file.path(out_dir, paste0("tiger_roads_", year, "_huc12_", huc, ".gpkg"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing TIGER/Line road download: ", out_file)
    return(out_file)
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  ws <- sf::st_transform(boundary, 4269)

  counties_zip <- tiger_counties_file(year, out_dir, attempts)
  geoids <- tiger_county_geoids(ws, counties_zip)
  if (length(geoids) == 0) {
    stop("No Census county intersects ", huc_label(huc), " ", huc, ".", call. = FALSE)
  }

  base <- sprintf("https://www2.census.gov/geo/tiger/TIGER%d/ROADS", year)
  zips <- vapply(geoids, function(g) {
    dest <- file.path(out_dir, sprintf("tl_%d_%s_roads.zip", year, g))
    if (!file.exists(dest) || refresh) {
      fetch_file(sprintf("%s/tl_%d_%s_roads.zip", base, year, g), dest, attempts,
                 what = paste0("TIGER/Line ", year, " roads for county ", g))
    }
    dest
  }, character(1))

  roads <- do.call(rbind, lapply(zips, read_tiger_roads, ws = ws, mtfcc = mtfcc))
  sf::st_write(roads, out_file, delete_dsn = TRUE, quiet = TRUE)

  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  writeLines(c(
    paste("TIGER/Line release:", year),
    paste("Counties (state + county FIPS):", paste(geoids, collapse = ", ")),
    paste("Feature classes kept (MTFCC):", if (is.null(mtfcc)) "all" else paste(mtfcc, collapse = ", ")),
    paste("Files:", paste(basename(zips), collapse = ", ")),
    "Technical documentation: https://www.census.gov/programs-surveys/geography/technical-documentation/complete-technical-documentation/tiger-geo-line.html"
  ), file.path(meta_dir, paste0("tiger_roads_request_", huc, ".txt")))

  log_retrieval(
    layer   = "roads_tiger",
    source  = "U.S. Census Bureau TIGER/Line All Roads, county files",
    url     = paste(sprintf("%s/tl_%d_%s_roads.zip", base, year, geoids), collapse = "; "),
    version = paste0("TIGER/Line ", year, "; counties ", paste(geoids, collapse = ", "), "; ",
                     nrow(roads), " segments touching the watershed"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Download BLM roads for a watershed
#'
#' Queries the Bureau of Land Management's national Ground Transportation
#' Linear Features (GTLF) Public Display map service for BLM roads that touch
#' the watershed, and saves them unchanged (NAD83, EPSG:4269). By default it
#' reads layer 0 (roads managed for public motorized use) and layer 1 (roads
#' managed for limited public motorized use); each road keeps a `blm_layer`
#' column saying which. Trail layers (2-7) can be added through `layers`.
#'
#' The service shows routes that BLM manages or designates for public use, so
#' it does not include every route BLM has inventoried. Like [get_roads()],
#' results are requested in pages with retries, and a watershed with no BLM
#' roads gets an empty layer with every column. Several attributes are BLM
#' codes (asset class, surface type); each layer's description, including the
#' code lists, is saved as source metadata.
#'
#' @inheritParams get_roads
#' @param layers Layer numbers of the Public Display service to read.
#'
#' @return The path of the saved roads, `blm_gtlf_huc12_<HUC12>.gpkg`.
#'
#' @seealso [harmonize_roads()] with `prefix = "roads_blm"`, then
#'   [harmonize_attributes()] with `layer = "roads_blm"`.
#' @export
#' @examples
#' \dontrun{
#' blm <- get_roads_blm(ws_file)
#' blm_final <- harmonize_attributes(harmonize_roads(blm, ws_file, prefix = "roads_blm"),
#'                                   "roads_blm")
#' }
get_roads_blm <- function(watershed_file, layers = c(0, 1), attempts = 3, wait_s = 15,
                          page_size = 2000,
                          out_dir = "1_input/roads_blm",
                          meta_dir = "1_input/source_metadata/roads_blm",
                          log_path = "1_input/retrieval_log.csv",
                          refresh = FALSE) {
  boundary <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- boundary$huc12[1]
  service <- "https://gis.blm.gov/arcgis/rest/services/transportation/BLM_Natl_GTLF_Public_Display/MapServer"
  out_file <- file.path(out_dir, paste0("blm_gtlf_huc12_", huc, ".gpkg"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing BLM road download: ", out_file)
    return(out_file)
  }

  parts <- lapply(layers, function(i) {
    f <- arcgis_features(paste0(service, "/", i), boundary, blm_fields, page_size = page_size,
                         attempts = attempts, wait_s = wait_s, order_field = "OBJECTID",
                         what = paste0("BLM roads (layer ", i, ") for ", huc_label(huc), " ", huc))
    f$blm_layer <- rep(as.character(i), nrow(f))
    f
  })
  # Combine only layers with roads; binding empty layers warns about their extent
  has_roads <- vapply(parts, nrow, integer(1)) > 0
  routes <- if (any(has_roads)) do.call(rbind, parts[has_roads]) else parts[[1]]
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  sf::st_write(routes, out_file, delete_dsn = TRUE, quiet = TRUE)

  meta <- stats::setNames(paste0(service, "/", layers, "?f=pjson"),
                          paste0("blm_gtlf_public_display_layer", layers, ".json"))
  download_metadata(meta, meta_dir)

  log_retrieval(
    layer   = "roads_blm",
    source  = paste0("BLM National Ground Transportation Linear Features Public Display ",
                     "(map service layers ", paste(layers, collapse = ", "), ")"),
    url     = paste(paste0(service, "/", layers), collapse = "; "),
    version = paste0("GTLF Public Display service as of retrieval; ", nrow(routes),
                     " roads touching the watershed"),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

# Fields requested from the BLM GTLF Public Display service (names as the
# live service returns them, checked December 2026).
blm_fields <- list(
  numeric   = c("GIS_MILES"),
  character = c("GlobalID", "ROUTE_PRMRY_NM", "PLAN_ASSET_CLASS", "PLAN_MODE_TRNSPRT",
                "PLAN_OHV_ROUTE_DSGNTN", "PLAN_ROUTE_DSGNTN_AUTH", "OBSRVE_SRFCE_TYPE",
                "OBSRVE_ROUTE_USE_CLASS", "ADMIN_ST")
)

# All features of an ArcGIS map service layer touching a boundary, in pages,
# as an sf object in NAD83; an empty layer with the requested columns if none.
arcgis_features <- function(layer_url, boundary, fields, page_size = 2000, attempts = 3,
                            wait_s = 15, order_field = "OBJECTID", what = "features") {
  bb <- sf::st_bbox(sf::st_transform(boundary, 4269))
  get_page <- function(offset) {
    url <- arcgis_query_url(layer_url, bb, offset, page_size,
                            c(fields$character, fields$numeric), order_field)
    tmp <- tempfile(fileext = ".geojson")
    ok <- FALSE
    for (a in seq_len(attempts)) {
      ok <- tryCatch({
        fetch_file(url, tmp, attempts = 1, what = what)
        !is_service_error(paste(readLines(tmp, n = 5, warn = FALSE), collapse = ""))
      }, error = function(e) FALSE)
      if (ok) break
      if (a < attempts) Sys.sleep(wait_s * a)
    }
    if (!ok) {
      stop("The service did not return ", what, " after ", attempts, " tries (", layer_url,
           "). This is most likely a service problem; wait and try again.", call. = FALSE)
    }
    read_roads_page(tmp)
  }
  parts <- fetch_pages(get_page, page_size)
  if (length(parts) == 0) return(empty_layer(fields))
  keep_touching(do.call(rbind, parts), boundary)
}

# Query URL for one page of features intersecting a bounding box (EPSG:4269).
arcgis_query_url <- function(layer_url, bb, offset, page_size, out_fields, order_field) {
  params <- c(
    where             = "1=1",
    geometry          = paste(bb[["xmin"]], bb[["ymin"]], bb[["xmax"]], bb[["ymax"]], sep = ","),
    geometryType      = "esriGeometryEnvelope",
    inSR              = "4269",
    spatialRel        = "esriSpatialRelIntersects",
    outFields         = paste(out_fields, collapse = ","),
    outSR             = "4269",
    orderByFields     = order_field,
    resultOffset      = as.character(offset),
    resultRecordCount = as.character(page_size),
    f                 = "geojson"
  )
  paste0(layer_url, "/query?",
         paste0(names(params), "=",
                vapply(params, utils::URLencode, character(1), reserved = TRUE),
                collapse = "&"))
}

# An empty layer with typed columns, in NAD83.
empty_layer <- function(fields) {
  all <- c(fields$character, fields$numeric)
  cols <- lapply(all, function(f) if (f %in% fields$numeric) numeric(0) else character(0))
  names(cols) <- all
  sf::st_sf(as.data.frame(cols, stringsAsFactors = FALSE), geometry = sf::st_sfc(crs = 4269))
}

# Download one file with retries; a partial file is removed on failure.
fetch_file <- function(url, dest, attempts = 3, what = "file", wait_s = 10) {
  old <- options(timeout = max(600, getOption("timeout")))
  on.exit(options(old), add = TRUE)
  for (a in seq_len(attempts)) {
    ok <- tryCatch({
      download_atomic(url, dest)
      TRUE
    }, error = function(e) FALSE, warning = function(w) FALSE)
    if (ok) return(invisible(dest))
    if (file.exists(dest)) unlink(dest)
    if (a < attempts) Sys.sleep(wait_s * a)
  }
  stop("Could not download ", what, " from ", url, " after ", attempts, " tries. ",
       "The server may be busy or down; wait and try again.", call. = FALSE)
}

# Download to a temporary file beside `dest`, then rename it into place, so
# that another R process (a parallel build) never reads a half-written file.
# If another process finished the same file first, its copy is kept.
download_atomic <- function(url, dest) {
  tmp <- paste0(dest, ".part", Sys.getpid())
  on.exit(if (file.exists(tmp)) unlink(tmp), add = TRUE)
  utils::download.file(url, tmp, mode = "wb", quiet = TRUE)
  if (!file.rename(tmp, dest) && !file.exists(dest)) {
    stop("Could not move the download into place: ", dest, call. = FALSE)
  }
  invisible(dest)
}

# The Census cartographic county boundaries for a year, or the closest
# earlier year published (they lag the TIGER/Line release), cached in out_dir.
tiger_counties_file <- function(year, out_dir, attempts = 3) {
  for (y in year - 0:3) {
    dest <- file.path(out_dir, sprintf("cb_%d_us_county_500k.zip", y))
    if (file.exists(dest)) return(dest)
    got <- tryCatch({
      fetch_file(sprintf("https://www2.census.gov/geo/tiger/GENZ%d/shp/cb_%d_us_county_500k.zip", y, y),
                 dest, attempts = if (y == year) attempts else 1,
                 what = paste("Census county boundaries", y))
      TRUE
    }, error = function(e) FALSE)
    if (got) return(dest)
  }
  stop("Could not download Census county boundaries for ", year, " or the three years before.",
       call. = FALSE)
}

# State + county FIPS codes of the counties a watershed touches.
tiger_county_geoids <- function(ws, counties_zip) {
  shp <- grep("\\.shp$", utils::unzip(counties_zip, list = TRUE)$Name, value = TRUE)[1]
  counties <- sf::st_read(paste0("/vsizip/", normalizePath(counties_zip, winslash = "/"), "/", shp),
                          quiet = TRUE)
  counties <- sf::st_transform(counties, sf::st_crs(ws))
  hit <- lengths(sf::st_intersects(counties, sf::st_union(ws))) > 0
  sort(unique(paste0(counties$STATEFP[hit], counties$COUNTYFP[hit])))
}

# Road segments from one county's TIGER/Line zip that touch the watershed.
read_tiger_roads <- function(zip_file, ws, mtfcc = NULL) {
  shp <- grep("\\.shp$", utils::unzip(zip_file, list = TRUE)$Name, value = TRUE)[1]
  r <- sf::st_read(paste0("/vsizip/", normalizePath(zip_file, winslash = "/"), "/", shp), quiet = TRUE)
  r <- sf::st_transform(r, sf::st_crs(ws))
  if (!is.null(mtfcc)) r <- r[r$MTFCC %in% mtfcc, ]
  r <- keep_touching(r, ws)
  r[, intersect(c("LINEARID", "FULLNAME", "RTTYP", "MTFCC"), names(r))]
}
