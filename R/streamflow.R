#' Find USGS stream gauges with daily discharge
#'
#' Finds USGS monitoring locations in or near a watershed that have a daily
#' mean discharge record, using the USGS Water Data APIs through the
#' dataRetrieval package, and saves them as points with their name, drainage
#' area, and period of record. Many HUC12 watersheds have no gauge inside
#' them, so `buffer_m` widens the search; `inside_watershed` says which gauges
#' are inside the watershed itself.
#'
#' The USGS APIs limit requests per hour. A free API key raises the limit:
#' sign up at <https://api.waterdata.usgs.gov/signup/> and add
#' `API_USGS_PAT = "your key"` to your `.Renviron` (see
#' `usethis::edit_r_environ()`); dataRetrieval reads it from there.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param buffer_m Distance around the watershed to search, in meters.
#' @param parameter_code USGS parameter code; `"00060"` is discharge (ft3/s).
#' @param out_dir Folder for the gauge list.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Search again even if the file exists.
#'
#' @return The path of the saved gauges, `usgs_gauges_huc12_<HUC12>.gpkg`
#'   (points in NAD83 geographic coordinates).
#'
#' @seealso [get_streamflow()] for their daily discharge; [harmonize_gauges()].
#' @export
#' @examples
#' \dontrun{
#' gauges <- get_gauges(ws_file, buffer_m = 5000)
#' }
get_gauges <- function(watershed_file, buffer_m = 0, parameter_code = "00060",
                       out_dir = "1_input/streamflow",
                       log_path = "1_input/retrieval_log.csv",
                       refresh = FALSE) {
  need_package("dataRetrieval", "get_gauges()")
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  out_file <- file.path(out_dir, paste0("usgs_gauges_huc12_", huc, ".gpkg"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing gauge list: ", out_file)
    return(out_file)
  }

  area <- sf::st_transform(ws, 5070)
  if (buffer_m > 0) area <- sf::st_buffer(area, buffer_m)
  area <- sf::st_transform(area, 4326)
  bb <- as.numeric(sf::st_bbox(area))

  ts <- usgs_call(dataRetrieval::read_waterdata_ts_meta(
    bbox = bb, parameter_code = parameter_code, statistic_id = "00003"),
    "time series for HUC12", huc)
  daily <- if (nrow(ts) > 0) {
    ts[tolower(as.character(ts$computation_period_identifier)) == "daily" &
         as.character(ts$statistic_id) == "00003", ]
  } else ts

  if (nrow(daily) > 0) {
    daily <- sf::st_transform(sf::st_as_sf(daily), 4326)
    daily <- daily[lengths(sf::st_intersects(daily, sf::st_union(area))) > 0, ]
  }
  if (nrow(daily) > 0) {
    # One record per gauge, the primary series first
    is_primary <- if ("primary" %in% names(daily)) {
      tolower(as.character(daily$primary)) %in% "primary"
    } else rep(FALSE, nrow(daily))
    daily <- daily[order(!is_primary), ]
    daily <- daily[!duplicated(daily$monitoring_location_id), ]
    info <- usgs_call(dataRetrieval::read_waterdata_monitoring_location(
      monitoring_location_id = daily$monitoring_location_id,
      properties = c("monitoring_location_id", "monitoring_location_name", "site_type",
                     "drainage_area", "contributing_drainage_area", "hydrologic_unit_code"),
      skipGeometry = TRUE), "monitoring locations for HUC12", huc)
    info <- as.data.frame(info)
    keep <- c("monitoring_location_id", "time_series_id", "begin", "end")
    gauges <- merge(daily[, keep], info, by = "monitoring_location_id", all.x = TRUE)
    gauges$begin <- as.character(as.Date(gauges$begin))
    gauges$end   <- as.character(as.Date(gauges$end))
    gauges$inside_watershed <- lengths(sf::st_intersects(
      gauges, sf::st_transform(sf::st_geometry(ws), 4326))) > 0
    gauges <- sf::st_sf(sf::st_drop_geometry(gauges)[, gauge_fields_all()],
                        geometry = sf::st_geometry(gauges))
    gauges <- sf::st_transform(gauges, 4269)
  } else {
    gauges <- empty_gauges()
    message("No USGS gauge with daily discharge within ", buffer_m, " m of ", huc_label(huc), " ", huc,
            ". Try a larger buffer_m.")
  }

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  sf::st_write(gauges, out_file, delete_dsn = TRUE, quiet = TRUE)
  log_retrieval(
    layer   = "gauges",
    source  = "USGS Water Data APIs (time-series-metadata and monitoring-locations) via dataRetrieval",
    url     = "https://api.waterdata.usgs.gov/ogcapi/",
    version = paste0("Daily mean ", parameter_code, " series as of retrieval; ", nrow(gauges),
                     " gauges within ", buffer_m, " m; dataRetrieval ",
                     utils::packageVersion("dataRetrieval")),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Download daily discharge for gauges
#'
#' Downloads daily mean discharge for every gauge found by [get_gauges()], in
#' a single request for all of them (as USGS asks, rather than one request
#' per site), and saves it unchanged as a CSV. Values are in ft3/s as USGS
#' publishes them; [harmonize_streamflow()] converts them to m3/s.
#'
#' Provisional values (`approval_status`) may still be revised by USGS; their
#' qualifiers (for example ice-affected or estimated) are kept.
#'
#' @param gauges_file Path from [get_gauges()].
#' @param start,end First and last dates (`"YYYY-MM-DD"`); `NA` for the
#'   beginning or end of the record.
#' @param parameter_code USGS parameter code; `"00060"` is discharge.
#' @param out_dir Folder for the discharge table.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the file exists.
#'
#' @return The path of the saved discharge,
#'   `usgs_daily_discharge_huc12_<HUC12>.csv`, or `NULL` with a message if
#'   there are no gauges.
#'
#' @export
#' @examples
#' \dontrun{
#' q <- get_streamflow(get_gauges(ws_file, buffer_m = 5000), start = "2000-10-01")
#' }
get_streamflow <- function(gauges_file, start = NA, end = NA, parameter_code = "00060",
                           out_dir = "1_input/streamflow",
                           log_path = "1_input/retrieval_log.csv",
                           refresh = FALSE) {
  need_package("dataRetrieval", "get_streamflow()")
  huc <- sub("^usgs_gauges_huc12_([0-9]+)\\.gpkg$", "\\1", basename(gauges_file))
  out_file <- file.path(out_dir, paste0("usgs_daily_discharge_huc12_", huc, ".csv"))
  if (file.exists(out_file) && !refresh) {
    message("Using existing discharge download: ", out_file)
    return(out_file)
  }
  gauges <- sf::st_read(gauges_file, quiet = TRUE)
  if (nrow(gauges) == 0) {
    message("No gauges in ", gauges_file, "; nothing to download.")
    return(invisible(NULL))
  }
  args <- list(monitoring_location_id = gauges$monitoring_location_id,
               parameter_code = parameter_code, statistic_id = "00003", skipGeometry = TRUE)
  if (!(is.na(start) && is.na(end))) args$time <- c(start, end)
  q <- usgs_call(do.call(dataRetrieval::read_waterdata_daily, args),
                 "daily discharge for HUC12", huc)
  q <- as.data.frame(q)
  q <- q[, intersect(c("monitoring_location_id", "time", "value", "unit_of_measure",
                       "approval_status", "qualifier"), names(q)), drop = FALSE]
  q$time <- as.character(q$time)
  if ("qualifier" %in% names(q)) {
    q$qualifier <- vapply(q$qualifier, function(x) paste(unlist(x), collapse = "; "), character(1))
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(q, out_file, row.names = FALSE)
  log_retrieval(
    layer   = "streamflow",
    source  = "USGS Water Data APIs (daily values) via dataRetrieval",
    url     = "https://api.waterdata.usgs.gov/ogcapi/",
    version = paste0("Daily mean ", parameter_code, " for ", length(unique(q$monitoring_location_id)),
                     " gauges, ", if (nrow(q)) paste(range(q$time), collapse = " to ") else "no data",
                     "; dataRetrieval ", utils::packageVersion("dataRetrieval")),
    file    = out_file,
    log_path = log_path
  )
  out_file
}

#' Reproject gauges and rename their attributes
#'
#' Reprojects gauges from [get_gauges()] to the output coordinate system and
#' renames and converts their attributes with the crosswalk (layer
#' `"gauges"`; drainage areas from square miles to km2).
#'
#' @param gauges_file Path from [get_gauges()].
#' @param crs EPSG code of the output coordinate system.
#' @param clip_dir Folder for the reprojected gauges before renaming.
#' @param out_dir Folder for the final gauges.
#'
#' @return The path of the final gauges, `gauges_<HUC12>.gpkg`.
#' @export
harmonize_gauges <- function(gauges_file, crs = 5070, clip_dir = "3_incremental/clipped",
                             out_dir = "4_product/data") {
  huc <- sub("^usgs_gauges_huc12_([0-9]+)\\.gpkg$", "\\1", basename(gauges_file))
  g <- sf::st_transform(sf::st_read(gauges_file, quiet = TRUE), crs)
  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  f <- file.path(clip_dir, paste0("gauges_", huc, ".gpkg"))
  sf::st_write(g, f, delete_dsn = TRUE, quiet = TRUE)
  harmonize_attributes(f, "gauges", out_dir = out_dir)
}

#' Convert daily discharge to m3/s
#'
#' Turns the discharge from [get_streamflow()] into a tidy table: gauge, date,
#' discharge in m3/s, approval status, and qualifiers.
#'
#' @param streamflow_file Path from [get_streamflow()].
#' @param out_dir Folder for the table.
#'
#' @return The path of `streamflow_<HUC12>.csv`.
#' @export
harmonize_streamflow <- function(streamflow_file, out_dir = "4_product/data") {
  huc <- sub("^usgs_daily_discharge_huc12_([0-9]+)\\.csv$", "\\1", basename(streamflow_file))
  q <- utils::read.csv(streamflow_file, colClasses = "character")
  units <- unique(q$unit_of_measure)
  if (length(units) > 0 && !all(units %in% c("ft^3/s", "ft3/s", "cfs"))) {
    stop("Expected discharge in ft3/s; found units: ", paste(units, collapse = ", "), call. = FALSE)
  }
  out <- data.frame(
    gauge_id        = q$monitoring_location_id,
    date            = as.Date(q$time),
    discharge_m3s   = round(as.numeric(q$value) * 0.0283168466, 6),
    approval_status = q$approval_status %||% NA_character_,
    qualifier       = if ("qualifier" %in% names(q)) ifelse(q$qualifier == "", NA, q$qualifier) else NA_character_
  )
  out <- out[order(out$gauge_id, out$date), ]
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  f <- file.path(out_dir, paste0("streamflow_", huc, ".csv"))
  utils::write.csv(out, f, row.names = FALSE)
  f
}

`%||%` <- function(a, b) if (is.null(a)) b else a

gauge_fields_all <- function() {
  c("monitoring_location_id", "monitoring_location_name", "site_type", "drainage_area",
    "contributing_drainage_area", "hydrologic_unit_code", "time_series_id", "begin", "end",
    "inside_watershed")
}

empty_gauges <- function() {
  d <- data.frame(monitoring_location_id = character(0), monitoring_location_name = character(0),
                  site_type = character(0), drainage_area = numeric(0),
                  contributing_drainage_area = numeric(0), hydrologic_unit_code = character(0),
                  time_series_id = character(0), begin = character(0), end = character(0),
                  inside_watershed = logical(0))
  sf::st_sf(d, geometry = sf::st_sfc(crs = 4269))
}

# Stop with a clear message if an optional package is missing.
need_package <- function(pkg, fun) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    stop(fun, " needs the ", pkg, " package: install.packages(\"", pkg, "\")", call. = FALSE)
  }
}

# Run a USGS request, turning rate limits and outages into clear messages.
usgs_call <- function(expr, what, huc) {
  tryCatch(expr, error = function(e) {
    msg <- conditionMessage(e)
    hint <- if (grepl("429|Too Many", msg)) {
      paste("USGS's hourly request limit was reached. Get a free API key at",
            "https://api.waterdata.usgs.gov/signup/ and add API_USGS_PAT to .Renviron,",
            "or wait an hour.")
    } else "The USGS Water Data APIs may be down; wait and try again."
    stop("Could not get ", what, " ", huc, " (", msg, "). ", hint, call. = FALSE)
  })
}
