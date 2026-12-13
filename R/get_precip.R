#' Download NOAA Atlas 14 rainfall frequency grids for a watershed
#'
#' Gets NOAA Atlas 14 precipitation frequency grids (partial duration series)
#' for the storms you choose, in three steps:
#'
#' 1. Downloads NOAA's point table of rainfall intensities at the watershed's
#'    center. It names the Atlas 14 volume and version that cover the
#'    watershed, and its values are a check on the gridded results. It is
#'    saved as `pfds_point_intensity_<HUC12>.txt` in `meta_dir`.
#' 2. Looks up that volume's download folder in the table at
#'    [atlas14_volumes_path()], unless `volume` names a folder.
#' 3. Downloads one grid per duration as NOAA's original zip file, unchanged.
#'
#' Files that already exist are reused, so a watershed whose files are all
#' present needs no web access. NOAA's server is retried after pauses if it
#' does not respond. Atlas 14 does not cover every state (for example, Oregon
#' and Washington); those watersheds stop with a message saying so.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column,
#'   such as the file from [get_watershed()].
#' @param ari_years Return period (average recurrence interval) in years, as
#'   used in NOAA's file names: 1, 2, 5, 10, 25, 50, 100, 200, 500, or 1000.
#' @param durations Storm durations as in NOAA's file names: a number and a
#'   unit letter (`m` minutes, `h` hours, `d` days), such as `"30m"`, `"60m"`,
#'   `"06h"`, or `"24h"`.
#' @param volume `"auto"` to look up the volume from the point table, or a
#'   NOAA download folder code such as `"inw"`.
#' @param volumes_file Table of Atlas 14 volumes and their download folders.
#' @param attempts Tries for the point table before giving up.
#' @param wait_s Seconds to wait after the first failed try; the wait grows
#'   with each try.
#' @param out_dir Folder for the grid zips.
#' @param meta_dir Folder for the point table.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the files exist.
#'
#' @return A named vector of zip file paths, one per duration, named like
#'   `precip_2yr_30m`.
#'
#' @seealso [harmonize_precip()] to turn the grids into intensity rasters.
#' @export
#' @examples
#' \dontrun{
#' precip_files <- get_precip(ws_file)                              # 2-year, 30 min, 1 h, 6 h
#' storm_100yr  <- get_precip(ws_file, ari_years = 100, durations = "24h")
#' }
get_precip <- function(watershed_file, ari_years = 2, durations = c("30m", "60m", "06h"),
                       volume = "auto", volumes_file = atlas14_volumes_path(),
                       attempts = 3, wait_s = 20,
                       out_dir = "1_input/precip",
                       meta_dir = "1_input/source_metadata/precip",
                       log_path = "1_input/retrieval_log.csv",
                       refresh = FALSE) {
  ari_years <- as.character(ari_years)
  if (length(ari_years) != 1 || !grepl("^[0-9]+$", ari_years)) {
    stop("`ari_years` must be one whole number of years, such as 2 or 100.", call. = FALSE)
  }
  for (d in durations) duration_hours(d)   # stops on a badly written duration

  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  pf_file <- file.path(meta_dir, paste0("pfds_point_intensity_", huc, ".txt"))

  # Point table at the watershed center: reuse if saved, otherwise fetch
  fetched <- FALSE
  if (file.exists(pf_file) && !refresh) {
    pf <- readLines(pf_file, warn = FALSE)
  } else {
    ctr <- sf::st_coordinates(suppressWarnings(sf::st_centroid(sf::st_transform(ws, 4326))))
    pf <- read_with_retry(atlas14_point_url(ctr[2], ctr[1]), attempts, wait_s)
    fetched <- TRUE
  }

  version <- atlas14_version(pf)
  if (is.na(version)) {
    stop("NOAA Atlas 14 has no coverage at HUC12 ", huc,
         " (for example, Oregon and Washington are not covered).", call. = FALSE)
  }
  if (fetched) writeLines(pf, pf_file)

  vol  <- if (identical(volume, "auto")) atlas14_folder(version, volumes_file) else volume
  base <- paste0("https://hdsc.nws.noaa.gov/pub/hdsc/data/", vol)

  # Grid zips can be large, so allow more time than R's 60-second default
  old <- options(timeout = max(600, getOption("timeout")))
  on.exit(options(old), add = TRUE)

  downloaded <- FALSE
  files <- vapply(durations, function(d) {
    name <- sprintf("%s%syr%sa.zip", vol, ari_years, d)
    dest <- file.path(out_dir, name)
    if (!file.exists(dest) || refresh) {
      ok <- tryCatch({
        utils::download.file(paste0(base, "/", name), dest, mode = "wb", quiet = TRUE)
        TRUE
      }, error = function(e) FALSE, warning = function(w) FALSE)
      if (!ok) {
        if (file.exists(dest)) unlink(dest)
        stop("Could not download ", base, "/", name, ". Check that NOAA publishes a ",
             ari_years, "-year ", d, " grid for this volume; if it does, NOAA's server ",
             "may be down, so wait and try again.", call. = FALSE)
      }
      downloaded <<- TRUE
    }
    dest
  }, character(1))
  names(files) <- paste0("precip_", ari_years, "yr_", durations)

  # Log only when something was actually downloaded
  if (fetched || downloaded) {
    log_retrieval(
      layer   = "precip",
      source  = "NOAA Atlas 14 precipitation frequency grids, partial duration series (PFDS)",
      url     = paste(paste0(base, "/", basename(files)), collapse = "; "),
      version = paste0(version, " (folder ", vol, "); ", ari_years, "-year ARI; durations ",
                       paste(durations, collapse = ", ")),
      file    = paste(c(files, pf_file), collapse = "; "),
      log_path = log_path
    )
  } else {
    message("Using existing precipitation downloads for HUC12 ", huc)
  }
  files
}

#' Path to the table of NOAA Atlas 14 volumes
#'
#' The table lists each Atlas 14 volume, its project area, and the folder
#' NOAA serves its grids from, with a city where the volume was checked.
#' [get_precip()] uses it to find the download folder for a watershed. To add
#' or correct a volume, copy the file, edit it, and pass your copy as
#' `volumes_file`.
#'
#' @return The path of `atlas14_volumes.csv` in the installed package.
#' @export
#' @examples
#' read.csv(atlas14_volumes_path())
atlas14_volumes_path <- function() {
  system.file("extdata", "atlas14_volumes.csv", package = "watershedharmonize", mustWork = TRUE)
}

# NOAA's point table (intensity, metric, partial duration) at a location.
atlas14_point_url <- function(lat, lon) {
  paste0("https://hdsc.nws.noaa.gov/cgi-bin/hdsc/new/fe_text_mean.csv?lat=",
         round(lat, 5), "&lon=", round(lon, 5),
         "&data=intensity&units=metric&series=pds")
}

# The "NOAA Atlas 14 Volume N Version V" line of a point table, or NA.
atlas14_version <- function(pf) {
  trimws(grep("NOAA Atlas 14", pf, value = TRUE)[1])
}

# Download folder for the volume named in a version line.
atlas14_folder <- function(version, volumes_file) {
  vol_num <- as.integer(sub(".*Volume ([0-9]+).*", "\\1", version))
  volumes <- utils::read.csv(volumes_file, stringsAsFactors = FALSE)
  folder  <- volumes$folder[volumes$volume == vol_num]
  if (length(folder) != 1) {
    stop("Atlas 14 Volume ", vol_num, " is not in ", volumes_file,
         ". Add its download folder after checking it on the NOAA site.", call. = FALSE)
  }
  folder
}

# Read a URL, retrying after pauses if the server does not respond.
read_with_retry <- function(url, attempts = 3, wait_s = 20) {
  for (a in seq_len(attempts)) {
    result <- tryCatch(readLines(url, warn = FALSE), error = function(e) e,
                       warning = function(w) w)
    if (is.character(result)) return(result)
    if (a < attempts) Sys.sleep(wait_s * a)
  }
  stop("NOAA's precipitation frequency service is not responding (",
       conditionMessage(result), "). This is a NOAA outage, not a problem with the ",
       "watershed. Wait and try again.", call. = FALSE)
}

# Hours in a NOAA duration code such as "30m", "06h", or "02d".
duration_hours <- function(d) {
  if (!grepl("^[0-9]+[mhd]$", d)) {
    stop("Duration \"", d, "\" is not in NOAA's form: a number and m, h, or d ",
         "(such as \"30m\", \"06h\", \"24h\").", call. = FALSE)
  }
  n <- as.numeric(sub("[mhd]$", "", d))
  switch(substring(d, nchar(d)), m = n / 60, h = n, d = n * 24)
}
