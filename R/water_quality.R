#' Download Water Quality Portal sites and results for a watershed
#'
#' Finds Water Quality Portal (WQP) monitoring locations inside a watershed
#' (or within a distance of it) and downloads their physical and chemical
#' results. The WQP combines samples from USGS, EPA, state agencies, tribes,
#' and volunteer groups.
#'
#' The WQX 3.0 services are used, not the legacy ones: the legacy services
#' stopped receiving USGS data in March 2024. WQX 3.0 is still marked as in
#' development, and it sometimes stops partway with "INCOMPLETE DATA ...
#' PLEASE RETRY". So sites are found with a box search, kept by their
#' location, and their results are requested by site ID a few at a time, each
#' request retried after a growing pause.
#'
#' Results are saved as returned (the `basicPhysChem` profile), one CSV for
#' the watershed. Needs the dataRetrieval package.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param buffer_m Distance from the watershed to search, in meters; 0 (the
#'   default) gives sites inside the watershed.
#' @param characteristics Characteristic names to request (such as
#'   `c("Total suspended solids", "Turbidity")`); `NULL` for all.
#' @param start,end First and last sample date to keep; `NULL` for no limit.
#' @param sites_per_request Sites per results request.
#' @param attempts Tries per request before giving up.
#' @param wait_s Seconds to wait after the first failed try; the wait grows
#'   with each try.
#' @param out_dir Folder for the downloads.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the files exist.
#'
#' @return A named vector of paths: `sites`
#'   (`wqp_sites_huc12_<HUC12>.gpkg`) and, if any site has results,
#'   `results` (`wqp_results_huc12_<HUC12>.csv`).
#'
#' @seealso [harmonize_water_quality()].
#' @export
#' @examples
#' \dontrun{
#' wq <- get_water_quality(ws_file, characteristics = c("Total suspended solids", "Turbidity"))
#' }
get_water_quality <- function(watershed_file, buffer_m = 0, characteristics = NULL,
                              start = NULL, end = NULL, sites_per_request = 20, attempts = 4,
                              wait_s = 10, out_dir = "1_input/water_quality",
                              log_path = "1_input/retrieval_log.csv", refresh = FALSE) {
  need_package("dataRetrieval", "get_water_quality()")
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  sites_file   <- file.path(out_dir, paste0("wqp_sites_huc12_", huc, ".gpkg"))
  results_file <- file.path(out_dir, paste0("wqp_results_huc12_", huc, ".csv"))
  if (file.exists(sites_file) && !refresh) {
    message("Using existing Water Quality Portal downloads for ", huc_label(huc), " ", huc)
    return(wq_result(sites_file, results_file))
  }
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  ws_a <- sf::st_union(sf::st_make_valid(sf::st_geometry(sf::st_transform(ws, 5070))))
  area <- if (buffer_m > 0) sf::st_buffer(ws_a, buffer_m) else ws_a
  bb <- round(as.numeric(sf::st_bbox(sf::st_transform(area, 4326))), 4) + c(-1e-4, -1e-4, 1e-4, 1e-4)
  st <- wqp_retry(function() suppressMessages(
    dataRetrieval::readWQPdata(bBox = bb, service = "StationWQX3")),
    attempts, wait_s, "Water Quality Portal sites")
  sites <- wqp_sites_sf(st)
  if (nrow(sites) > 0) {
    d <- as.numeric(sf::st_distance(sf::st_transform(sites, 5070), ws_a))
    keep <- !is.na(d) & d <= buffer_m
    sites <- sites[keep, ]
    sites$distance_km <- round(d[keep] / 1000, 2)
  } else {
    sites$distance_km <- numeric(0)
  }
  sites$inside_watershed <- sites$distance_km == 0
  sf::st_write(sites, sites_file, delete_dsn = TRUE, quiet = TRUE)

  ids <- sites$Location_Identifier
  res <- NULL
  if (length(ids) > 0) {
    chunks <- split(ids, ceiling(seq_along(ids) / sites_per_request))
    parts <- lapply(chunks, function(x) {
      args <- list(siteid = x, service = "ResultWQX3", dataProfile = "basicPhysChem")
      if (!is.null(characteristics)) args$characteristicName <- characteristics
      wqp_retry(function() suppressMessages(do.call(dataRetrieval::readWQPdata, args)),
                attempts, wait_s, "Water Quality Portal results")
    })
    parts <- parts[vapply(parts, function(p) is.data.frame(p) && nrow(p) > 0, logical(1))]
    if (length(parts) > 0) {
      res <- do.call(rbind, lapply(parts, function(p) { attributes(p)[c("url", "queryTime", "siteInfo", "headerInfo")] <- NULL; p }))
      day <- as.Date(substr(as.character(res$Activity_StartDate), 1, 10))
      if (!is.null(start)) res <- res[!is.na(day) & day >= as.Date(start), ]
      day <- as.Date(substr(as.character(res$Activity_StartDate), 1, 10))
      if (!is.null(end)) res <- res[!is.na(day) & day <= as.Date(end), ]
    }
  }
  if (!is.null(res) && nrow(res) > 0) {
    utils::write.csv(res, results_file, row.names = FALSE)
  } else if (file.exists(results_file)) {
    unlink(results_file)
  }
  n_res <- if (is.null(res)) 0 else nrow(res)
  message(nrow(sites), " Water Quality Portal site(s) ",
          if (buffer_m > 0) paste0("within ", buffer_m / 1000, " km of ") else "in ",
          "", huc_label(huc), " ", huc, ", ", n_res, " result(s)")

  log_retrieval(
    layer   = "water_quality",
    source  = paste("Water Quality Portal (USGS, EPA, and partners), WQX 3.0 Station and",
                    "Result services (basicPhysChem profile) via dataRetrieval::readWQPdata()"),
    url     = "https://www.waterqualitydata.us/wqx3/",
    version = paste0(nrow(sites), " sites within ", buffer_m, " m; ", n_res, " results",
                     if (!is.null(characteristics)) paste0(" for ", paste(characteristics, collapse = ", ")),
                     if (!is.null(start) || !is.null(end)) paste0("; ", start %||% "start", " to ", end %||% "end"),
                     "; dataRetrieval ", utils::packageVersion("dataRetrieval")),
    file    = paste(wq_result(sites_file, results_file), collapse = "; "),
    log_path = log_path
  )
  wq_result(sites_file, results_file)
}

#' Tidy Water Quality Portal sites and results
#'
#' Reprojects the sites from [get_water_quality()] and renames their
#' attributes with the crosswalk, and turns the results into a long table
#' with one row per result: site, organization, date and time, medium,
#' characteristic, sample fraction, value, unit, detection limit, and quality
#' fields. Units are kept as reported (they differ by characteristic and
#' organization); `is_qc_sample` marks quality-control samples such as blanks
#' and replicates. A summary table gives, for each characteristic, fraction,
#' and unit, the number of results and sites, the date range, and the
#' minimum, median, and maximum value.
#'
#' @param wq_files Paths from [get_water_quality()], as returned.
#' @param crs EPSG code of the output coordinate system.
#' @param clip_dir Folder for the reprojected sites before renaming.
#' @param out_dir Folder for the final files.
#'
#' @return A named vector of paths: `wq_sites`, and if there are results,
#'   `water_quality` (`water_quality_<HUC12>.csv`) and `water_quality_summary`
#'   (`water_quality_summary_<HUC12>.csv`).
#' @export
harmonize_water_quality <- function(wq_files, crs = 5070, clip_dir = "3_incremental/clipped",
                                    out_dir = "4_product/data") {
  if (is.null(names(wq_files)) || !"sites" %in% names(wq_files)) {
    stop("Pass the result of get_water_quality(), as returned.", call. = FALSE)
  }
  huc <- sub(".*_huc12_([0-9]{8,12})\\.gpkg$", "\\1", wq_files[["sites"]])
  sites <- sf::st_transform(sf::st_read(wq_files[["sites"]], quiet = TRUE), crs)
  dir.create(clip_dir, recursive = TRUE, showWarnings = FALSE)
  moved <- file.path(clip_dir, paste0("wq_sites_", huc, ".gpkg"))
  sf::st_write(sites, moved, delete_dsn = TRUE, quiet = TRUE)
  out <- c(wq_sites = harmonize_attributes(moved, "wq_sites", out_dir = out_dir))
  if (!"results" %in% names(wq_files)) return(out)

  r <- utils::read.csv(wq_files[["results"]], stringsAsFactors = FALSE, check.names = FALSE,
                       colClasses = "character")
  col <- function(nm) if (nm %in% names(r)) r[[nm]] else rep(NA_character_, nrow(r))
  num <- function(nm) suppressWarnings(as.numeric(col(nm)))
  blank_na <- function(x) { x[!is.na(x) & trimws(x) == ""] <- NA; x }
  tab <- data.frame(
    site_id            = col("Location_Identifier"),
    organization       = col("Org_Identifier"),
    activity_id        = col("Activity_ActivityIdentifier"),
    activity_type      = col("Activity_TypeCode"),
    is_qc_sample       = grepl("Quality Control", col("Activity_TypeCode"), ignore.case = TRUE),
    date               = substr(col("Activity_StartDate"), 1, 10),
    datetime_utc       = col("Activity_StartDateTime"),
    medium             = col("Activity_Media"),
    characteristic     = col("Result_Characteristic"),
    sample_fraction    = col("Result_SampleFraction"),
    value              = num("Result_Measure"),
    value_text         = col("Result_Measure"),
    unit               = col("Result_MeasureUnit"),
    detection_condition = col("Result_ResultDetectionCondition"),
    detection_limit    = num("DetectionLimit_MeasureA"),
    detection_limit_unit = col("DetectionLimit_MeasureUnitA"),
    detection_limit_type = col("DetectionLimit_TypeA"),
    qualifier          = col("Result_MeasureQualifierCode"),
    status             = col("Result_MeasureStatusIdentifier"),
    method             = col("ResultAnalyticalMethod_Name"),
    usgs_pcode         = col("USGSpcode"),
    stringsAsFactors = FALSE)
  for (nm in names(tab)) if (is.character(tab[[nm]])) tab[[nm]] <- blank_na(tab[[nm]])
  # Text that is not a number (such as "ND") stays in value_text only
  tab$value_text[!is.na(tab$value)] <- NA
  tab <- tab[order(tab$site_id, tab$date, tab$characteristic), ]
  f <- file.path(out_dir, paste0("water_quality_", huc, ".csv"))
  utils::write.csv(tab, f, row.names = FALSE)

  s <- tab[!tab$is_qc_sample, ]
  key <- paste(s$characteristic, s$sample_fraction, s$unit, sep = "\r")
  groups <- split(seq_len(nrow(s)), key)
  summ <- do.call(rbind, lapply(groups, function(i) {
    v <- s$value[i]
    data.frame(characteristic = s$characteristic[i[1]], sample_fraction = s$sample_fraction[i[1]],
               unit = s$unit[i[1]], n_results = length(i), n_values = sum(!is.na(v)),
               n_sites = length(unique(s$site_id[i])),
               first_date = min(s$date[i], na.rm = TRUE), last_date = max(s$date[i], na.rm = TRUE),
               min = if (any(!is.na(v))) min(v, na.rm = TRUE) else NA,
               median = if (any(!is.na(v))) stats::median(v, na.rm = TRUE) else NA,
               max = if (any(!is.na(v))) max(v, na.rm = TRUE) else NA,
               stringsAsFactors = FALSE)
  }))
  summ <- summ[order(-summ$n_results, summ$characteristic), ]
  sf_ <- file.path(out_dir, paste0("water_quality_summary_", huc, ".csv"))
  utils::write.csv(summ, sf_, row.names = FALSE)
  c(out, water_quality = f, water_quality_summary = sf_)
}


wq_result <- function(sites_file, results_file) {
  if (file.exists(results_file)) c(sites = sites_file, results = results_file)
  else c(sites = sites_file)
}

# Retry a WQP request; WQX 3.0 sometimes stops partway with "INCOMPLETE DATA".
wqp_retry <- function(fn, attempts, wait_s, what) {
  last <- NULL
  for (i in seq_len(attempts)) {
    out <- tryCatch(fn(), error = function(e) e)
    if (!inherits(out, "error")) return(out)
    last <- conditionMessage(out)
    if (i < attempts) Sys.sleep(wait_s * i)
  }
  stop("Could not get ", what, " after ", attempts, " tries (", substr(last, 1, 200), "). ",
       "The Water Quality Portal's WQX 3.0 services are still in development and sometimes ",
       "time out; wait and try again.", call. = FALSE)
}

# Sites as points, from the standardized coordinates (NAD83 unless stated).
wqp_sites_sf <- function(st) {
  keep <- c("Org_Identifier", "Org_FormalName", "ProviderName", "Location_Identifier",
            "Location_Name", "Location_Type", "Location_StatePostalCode", "Location_CountyName",
            "Location_HUCTwelveDigitCode", "Location_DrainageAreaMeasure",
            "Location_DrainageAreaMeasureUnit")
  if (is.null(st) || !is.data.frame(st) || nrow(st) == 0) {
    empty <- as.data.frame(stats::setNames(rep(list(character(0)), length(keep)), keep))
    return(sf::st_sf(empty, geometry = sf::st_sfc(crs = 4269)))
  }
  for (k in setdiff(keep, names(st))) st[[k]] <- NA
  lon <- suppressWarnings(as.numeric(st$Location_LongitudeStandardized))
  lat <- suppressWarnings(as.numeric(st$Location_LatitudeStandardized))
  ok  <- !is.na(lon) & !is.na(lat)
  st <- st[ok, ]
  d <- toupper(as.character(st$Location_HorzCoordStandardizedDatum %||% rep("NAD83", nrow(st))))
  crs <- ifelse(grepl("WGS84", d), 4326, 4269)
  pts <- lapply(unique(crs), function(cc) {
    i <- crs == cc
    x <- as.data.frame(lapply(st[i, keep, drop = FALSE], as.character), stringsAsFactors = FALSE)
    sf::st_transform(sf::st_as_sf(cbind(x, lon = lon[ok][i], lat = lat[ok][i]),
                                  coords = c("lon", "lat"), crs = cc), 4269)
  })
  out <- do.call(rbind, pts)
  out$Location_DrainageAreaMeasure <- suppressWarnings(as.numeric(out$Location_DrainageAreaMeasure))
  out
}
