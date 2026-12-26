#' Download SNOTEL stations and daily data near a watershed
#'
#' Finds NRCS SNOTEL stations within a distance of a watershed and downloads
#' their daily snow and weather records from the NRCS Air and Water Database
#' (AWDB) REST API. SNOTEL stations are automated mountain sites measuring
#' snow water equivalent, snow depth, precipitation, and air temperature,
#' many since the late 1970s or 1980s.
#'
#' The API has no spatial search, so the list of every SNOTEL station is
#' downloaded (and saved as source metadata) and filtered here. Each
#' station's record is then requested in one call and saved unchanged as
#' JSON. Values are in the stored US units (inches, degrees F) until
#' [harmonize_snotel()] converts them.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param buffer_m Distance from the watershed to search, in meters. SNOTEL
#'   stations are sparse, so the default is 30 km; use 0 for stations inside
#'   the watershed only.
#' @param elements AWDB element codes; see [snotel_elements_path()].
#' @param start,end First and last date. `NULL` means each station's first
#'   day and today.
#' @param active_only Keep only stations still reporting.
#' @param attempts Tries per request before giving up.
#' @param out_dir Folder for the downloads.
#' @param meta_dir Folder for the station list.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the files exist.
#'
#' @return A named vector of paths: `stations` (`snotel_stations_huc12_<HUC12>.gpkg`)
#'   and, for each station, `data_<id>_<state>` (the JSON reply).
#'
#' @seealso [harmonize_snotel()], and [get_gauges()] for stream gauges.
#' @export
#' @examples
#' \dontrun{
#' sn <- get_snotel(ws_file, buffer_m = 30000, start = "1991-10-01")
#' }
get_snotel <- function(watershed_file, buffer_m = 30000,
                       elements = c("WTEQ", "SNWD", "PREC", "PRCP", "TAVG", "TMAX", "TMIN"),
                       start = NULL, end = NULL, active_only = FALSE, attempts = 3,
                       out_dir = "1_input/snotel", meta_dir = "1_input/source_metadata/snotel",
                       log_path = "1_input/retrieval_log.csv", refresh = FALSE) {
  snotel_elements(elements)
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  stations_file <- file.path(out_dir, paste0("snotel_stations_huc12_", huc, ".gpkg"))
  data_file <- function(trip) {
    file.path(out_dir, paste0("snotel_", gsub(":", "_", sub(":SNTL$", "", trip)),
                              "_huc12_", huc, ".json"))
  }
  if (file.exists(stations_file) && !refresh) {
    trips <- sf::st_read(stations_file, quiet = TRUE)$stationTriplet
    if (all(file.exists(data_file(trips)))) {
      message("Using existing SNOTEL downloads for ", huc_label(huc), " ", huc)
      return(snotel_result(stations_file, trips, data_file))
    }
  }

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  list_file <- file.path(meta_dir, "snotel_station_list.json")
  fetch_file(paste0(awdb_api(), "stations?stationTriplets=*:*:SNTL&returnStationElements=false",
                    "&activeOnly=", tolower(active_only)),
             list_file, attempts, what = "the SNOTEL station list")
  st <- jsonlite::fromJSON(list_file)
  pts <- sf::st_as_sf(st, coords = c("longitude", "latitude"), crs = 4326, remove = FALSE)
  ws_a <- sf::st_union(sf::st_make_valid(sf::st_geometry(sf::st_transform(ws, 5070))))
  dist <- as.numeric(sf::st_distance(sf::st_transform(pts, 5070), ws_a))
  keep <- !is.na(dist) & dist <= buffer_m
  pts <- pts[keep, ]
  pts$distance_km <- round(dist[keep] / 1000, 2)
  pts$inside_watershed <- pts$distance_km == 0
  pts <- pts[order(pts$distance_km), ]
  pts$associatedHucs <- NULL   # a list column; huc holds the station's own HUC
  sf::st_write(pts, stations_file, delete_dsn = TRUE, quiet = TRUE)
  message(nrow(pts), " SNOTEL station(s) within ", buffer_m / 1000, " km of ", huc_label(huc), " ", huc,
          if (nrow(pts) > 0) paste0(": ", paste(pts$name, collapse = ", ")))

  end_date <- if (is.null(end)) Sys.Date() else as.Date(end)
  for (i in seq_len(nrow(pts))) {
    f <- data_file(pts$stationTriplet[i])
    if (file.exists(f) && !refresh) next
    begin <- if (is.null(start)) as.Date(substr(pts$beginDate[i], 1, 10)) else as.Date(start)
    url <- paste0(awdb_api(), "data?stationTriplets=", pts$stationTriplet[i],
                  "&elements=", paste(elements, collapse = ","), "&duration=DAILY",
                  "&beginDate=", format(begin), "&endDate=", format(end_date))
    fetch_file(url, f, attempts, what = paste("SNOTEL data for", pts$name[i]))
    if (!startsWith(trimws(readChar(f, 50)), "[")) {
      txt <- readChar(f, 300)
      unlink(f)
      stop("The AWDB API did not return data for ", pts$name[i], ". It said: ", txt, call. = FALSE)
    }
  }

  out <- snotel_result(stations_file, pts$stationTriplet, data_file)
  log_retrieval(
    layer   = "snotel",
    source  = "NRCS SNOTEL, Air and Water Database (AWDB) REST API",
    url     = awdb_api(),
    version = paste0(nrow(pts), " station(s) within ", buffer_m, " m",
                     if (nrow(pts) > 0) paste0(" (", paste(pts$stationTriplet, collapse = ", "), ")"),
                     "; daily ", paste(elements, collapse = ", "), "; ",
                     if (is.null(start)) "each station's first day" else format(as.Date(start)),
                     " to ", format(end_date)),
    file    = paste(out, collapse = "; "),
    log_path = log_path
  )
  out
}

#' Reproject SNOTEL stations and tabulate their daily data in metric units
#'
#' Reprojects the stations from [get_snotel()] and renames their attributes
#' with the crosswalk (elevation from feet to meters), and combines every
#' station's daily record into one table, one row per station and day, one
#' column per element, converted to metric units as listed in
#' [snotel_elements_path()].
#'
#' @param snotel_files Paths from [get_snotel()], as returned.
#' @param crs EPSG code of the output coordinate system.
#' @param clip_dir Folder for the reprojected stations before renaming.
#' @param out_dir Folder for the final files.
#'
#' @return A named vector of paths: `snotel_stations` and, if any station
#'   has data, `snotel` (`snotel_daily_<HUC12>.csv`).
#' @export
harmonize_snotel <- function(snotel_files, crs = 5070, clip_dir = "3_incremental/clipped",
                             out_dir = "4_product/data") {
  if (is.null(names(snotel_files)) || !"stations" %in% names(snotel_files)) {
    stop("Pass the result of get_snotel(), as returned.", call. = FALSE)
  }
  st <- sf::st_transform(sf::st_read(snotel_files[["stations"]], quiet = TRUE), crs)
  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  moved <- file.path(clip_dir, basename(snotel_files[["stations"]]))
  sf::st_write(st, moved, delete_dsn = TRUE, quiet = TRUE)
  out <- c(snotel_stations = harmonize_attributes(moved, "snotel_stations", out_dir = out_dir))

  data_files <- snotel_files[startsWith(names(snotel_files), "data_")]
  if (length(data_files) == 0) return(out)
  el <- utils::read.csv(snotel_elements_path(), stringsAsFactors = FALSE)
  tabs <- lapply(data_files, function(f) snotel_table(jsonlite::fromJSON(f), el))
  tab <- do.call(rbind, tabs[vapply(tabs, nrow, 1L) > 0])
  if (is.null(tab)) return(out)
  # Same columns, in table order, for every station
  cols <- el$name[el$name %in% names(tab)]
  tab <- tab[order(tab$station_triplet, tab$date), c("station_triplet", "date", cols)]
  huc <- sub(".*_huc12_([0-9]{8,12})\\.gpkg$", "\\1", snotel_files[["stations"]])
  f <- file.path(out_dir, paste0("snotel_daily_", huc, ".csv"))
  utils::write.csv(tab, f, row.names = FALSE)
  c(out, snotel = f)
}

#' Path to the SNOTEL element table
#'
#' The AWDB elements [get_snotel()] can download, with their stored units,
#' output column names and units, and the conversion applied by
#' [harmonize_snotel()].
#'
#' @return The path of `snotel_elements.csv` in the installed package.
#' @export
#' @examples
#' read.csv(snotel_elements_path())[, c("element", "name", "units")]
snotel_elements_path <- function() {
  system.file("extdata", "snotel_elements.csv", package = "watershedharmonize", mustWork = TRUE)
}

awdb_api <- function() "https://wcc.sc.egov.usda.gov/awdbRestApi/services/v1/"

snotel_elements <- function(elements) {
  el <- utils::read.csv(snotel_elements_path(), stringsAsFactors = FALSE)
  unknown <- setdiff(elements, el$element)
  if (length(unknown) > 0) {
    stop("Unknown SNOTEL element(s): ", paste(unknown, collapse = ", "), ". Choose from ",
         paste(el$element, collapse = ", "), ".", call. = FALSE)
  }
  el[match(elements, el$element), ]
}

snotel_result <- function(stations_file, trips, data_file) {
  if (length(trips) == 0) return(c(stations = stations_file))
  c(stations = stations_file,
    stats::setNames(data_file(trips), paste0("data_", gsub(":", "_", sub(":SNTL$", "", trips)))))
}

# One station's AWDB reply as a wide table in metric units.
snotel_table <- function(reply, el) {
  if (length(reply) == 0 || nrow(reply) == 0) return(data.frame())
  trip <- reply$stationTriplet[1]
  parts <- reply$data[[1]]
  if (is.null(parts) || length(parts) == 0) return(data.frame())
  codes <- parts$stationElement$elementCode
  units <- parts$stationElement$storedUnitCode
  tab <- NULL
  for (i in seq_along(codes)) {
    row <- el[el$element == codes[i], ]
    v <- parts$values[[i]]
    if (nrow(row) == 0 || is.null(v) || nrow(v) == 0) next
    if (!all(c("date", "value") %in% names(v))) {
      stop("Unexpected AWDB data format for ", trip, " ", codes[i], ": columns ",
           paste(names(v), collapse = ", "), call. = FALSE)
    }
    if (!identical(units[i], row$source_units)) {
      stop("AWDB returned ", codes[i], " for ", trip, " in ", units[i], ", not ",
           row$source_units, ".", call. = FALSE)
    }
    d <- data.frame(date = as.Date(substr(v$date, 1, 10)))
    d[[row$name]] <- round(as.numeric(v$value) * row$multiply + row$offset, 3)
    tab <- if (is.null(tab)) d else merge(tab, d, by = "date", all = TRUE)
  }
  if (is.null(tab)) return(data.frame())
  cbind(station_triplet = trip, tab, stringsAsFactors = FALSE)
}
