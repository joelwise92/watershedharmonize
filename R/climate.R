#' Download gridMET or TerraClimate climate for a watershed
#'
#' Downloads daily gridMET or monthly TerraClimate climate for a box around
#' a watershed, one NetCDF file per variable, from the Northwest Knowledge
#' Network THREDDS server (University of Idaho). The server cuts out the box
#' and dates, so only the watershed's cells are transferred. Files are saved
#' unchanged, in the source's grid (about 4 km, longitude/latitude).
#'
#' * **gridMET** (Abatzoglou 2013): daily, conterminous United States, 1979
#'   to about two days ago. Variables include precipitation, minimum and
#'   maximum temperature, humidity, radiation, wind, reference
#'   evapotranspiration, vapor pressure deficit, and fire danger indices.
#' * **TerraClimate** (Abatzoglou et al. 2018): monthly, global, 1950 to the
#'   end of the last processed year. Adds water balance variables: actual
#'   evapotranspiration, climatic water deficit, runoff, soil moisture, and
#'   snow water equivalent.
#'
#' Each variable's description is read from the server first, saved as
#' source metadata, and used to check the dates. Every file is checked to
#' hold the expected number of days or months.
#'
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param source `"gridmet"` or `"terraclimate"`.
#' @param variables Variable codes; see [climate_variables_path()]. `NULL`
#'   (the default) gives the main hydrology variables for the source (the
#'   table's `default` column).
#' @param start,end First and last date, as dates (`"2000-10-01"`) or years
#'   (`2000` means January 1 for `start` and December 31 for `end`). `NULL`
#'   means the first or last date the server holds for every variable asked
#'   for. TerraClimate uses whole months.
#' @param buffer_m Meters added around the watershed before the box is cut,
#'   so every cell touching the watershed is included (cells are about 4 km).
#' @param attempts Tries per request before giving up.
#' @param out_dir Folder for the NetCDF files.
#' @param meta_dir Folder for the server's dataset descriptions.
#' @param log_path Retrieval log to append to; see [log_retrieval()].
#' @param refresh Download again even if the files exist.
#'
#' @return A named vector of paths, one per variable, with attributes
#'   `source`, `start`, and `end`.
#'
#' @references
#' Abatzoglou, J. T. (2013). Development of gridded surface meteorological
#' data for ecological applications and modelling. International Journal of
#' Climatology, 33, 121-131. doi:10.1002/joc.3413
#'
#' Abatzoglou, J. T., Dobrowski, S. Z., Parks, S. A., and Hegewisch, K. C.
#' (2018). TerraClimate, a high-resolution global dataset of monthly climate
#' and climatic water balance from 1958-2015. Scientific Data, 5, 170191.
#' doi:10.1038/sdata.2017.191
#'
#' @seealso [harmonize_climate()].
#' @export
#' @examples
#' \dontrun{
#' gm <- get_climate(ws_file, "gridmet", start = 1991, end = 2020)
#' tc <- get_climate(ws_file, "terraclimate", variables = c("ppt", "swe", "def"))
#' }
get_climate <- function(watershed_file, source = c("gridmet", "terraclimate"),
                        variables = NULL, start = NULL, end = NULL, buffer_m = 5000,
                        attempts = 3, out_dir = "1_input/climate",
                        meta_dir = "1_input/source_metadata/climate",
                        log_path = "1_input/retrieval_log.csv", refresh = FALSE) {
  source <- match.arg(source)
  vars   <- climate_vars(source, variables)
  monthly <- source == "terraclimate"
  ws  <- sf::st_read(watershed_file, quiet = TRUE)
  huc <- ws$huc12[1]
  start <- climate_date(start, monthly, last = FALSE)
  end   <- climate_date(end, monthly, last = TRUE)
  if (!is.null(start) && !is.null(end) && start > end) {
    stop("`start` (", start, ") is after `end` (", end, ").", call. = FALSE)
  }

  if (!is.null(start) && !is.null(end) && !refresh) {
    files <- climate_files(out_dir, source, vars$variable, start, end, huc, monthly)
    if (all(file.exists(files))) {
      message("Using existing ", source, " downloads for ", huc_label(huc), " ", huc)
      return(structure(files, source = source, start = start, end = end))
    }
  }

  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  # Dates each variable holds; the request must fit all of them
  held <- lapply(seq_len(nrow(vars)), function(i) {
    desc <- file.path(meta_dir, paste0(source, "_", vars$variable[i], "_dataset.xml"))
    fetch_file(paste0(climate_server(), "ncss/", vars$dataset[i], "/dataset.xml"), desc,
               attempts, what = paste("the", source, vars$variable[i], "description"))
    climate_time_range(paste(readLines(desc, warn = FALSE), collapse = " "))
  })
  first <- max(do.call(c, lapply(held, `[[`, "first")))
  last  <- min(do.call(c, lapply(held, `[[`, "last")))
  if (is.null(start)) start <- first
  if (is.null(end))   end   <- last
  if (start < first || end > last) {
    stop(source, " holds ", format(first), " to ", format(last), " for ",
         paste(vars$variable, collapse = ", "), "; asked for ", format(start), " to ",
         format(end), ".", call. = FALSE)
  }

  files <- climate_files(out_dir, source, vars$variable, start, end, huc, monthly)
  expected <- if (monthly) length(seq(start, end, by = "month")) else as.integer(end - start) + 1L
  bb <- sf::st_bbox(sf::st_transform(sf::st_buffer(sf::st_transform(ws, 5070), buffer_m), 4326))
  for (i in seq_len(nrow(vars))) {
    if (file.exists(files[i]) && !refresh) next
    url <- paste0(climate_server(), "ncss/", vars$dataset[i],
                  "?var=", vars$grid[i],
                  sprintf("&north=%.4f&south=%.4f&west=%.4f&east=%.4f",
                          bb[["ymax"]], bb[["ymin"]], bb[["xmin"]], bb[["xmax"]]),
                  "&time_start=", format(start), "T00:00:00Z",
                  "&time_end=", format(end), "T00:00:00Z&accept=netcdf")
    what <- paste(source, vars$variable[i])
    fetch_file(url, files[i], attempts, what = what)
    check_netcdf(files[i], what)
    n <- terra::nlyr(terra::rast(files[i]))
    if (n != expected) {
      unlink(files[i])
      stop("The ", what, " download has ", n, " time steps; expected ", expected, ".",
           call. = FALSE)
    }
  }

  log_retrieval(
    layer   = paste0("climate_", source),
    source  = if (monthly) {
      "TerraClimate (Abatzoglou et al. 2018), Northwest Knowledge Network THREDDS server"
    } else "gridMET (Abatzoglou 2013), Northwest Knowledge Network THREDDS server",
    url     = paste0(climate_server(), "ncss/"),
    version = paste0(if (monthly) "monthly" else "daily", "; variables ",
                     paste(vars$variable, collapse = ", "), "; ", format(start), " to ",
                     format(end), "; server held ", format(first), " to ", format(last)),
    file    = paste(files, collapse = "; "),
    log_path = log_path
  )
  structure(files, source = source, start = start, end = end)
}

#' Summarize climate for a watershed and map period means
#'
#' Turns the files from [get_climate()] into a table of watershed-average
#' climate, one row per day (gridMET) or month (TerraClimate) and one column
#' per variable, in the units of [climate_variables_path()]. Each source cell
#' counts in proportion to its area inside the watershed; cells without a
#' value on a date are left out of that date's average.
#'
#' With `period`, it also maps each variable's mean over those whole years
#' on the common grid (see [make_template()]): a mean annual total for
#' precipitation, evapotranspiration, runoff, and water deficit, and a plain
#' mean for the rest. The mean is taken on the source grid and then
#' interpolated bilinearly to the common grid, which smooths the about 4 km
#' cells but adds no detail.
#'
#' @param climate_files Paths from [get_climate()], as returned.
#' @param watershed_file Path to the watershed boundary with a `huc12` column.
#' @param period Two years, first and last, for period-mean maps (such as
#'   `c(1991, 2020)`); every day or month of those years must have been
#'   downloaded. `NULL` (the default) makes no maps.
#' @param crs EPSG code of the output coordinate system.
#' @param resolution_m Cell size in meters.
#' @param out_dir Folder for the table and maps.
#'
#' @return A named vector of paths: `climate_<source>` (the table,
#'   `climate_<source>_<daily|monthly>_<HUC12>.csv`), and with `period`, one
#'   map per variable, named like `gridmet_precip_1991_2020`.
#' @export
harmonize_climate <- function(climate_files, watershed_file, period = NULL, crs = 5070,
                              resolution_m = 10, out_dir = "4_product/data") {
  source <- attr(climate_files, "source")
  if (is.null(source) || is.null(names(climate_files))) {
    stop("Pass the result of get_climate(), as returned.", call. = FALSE)
  }
  monthly <- source == "terraclimate"
  vars <- climate_vars(source, names(climate_files))
  ws   <- sf::st_read(watershed_file, quiet = TRUE)
  huc  <- ws$huc12[1]
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  rasters <- lapply(climate_files, terra::rast)
  # Area of each cell inside the watershed, from the first file (all share a grid)
  r1 <- rasters[[1]]
  v  <- terra::vect(sf::st_transform(ws, sf::st_crs(terra::crs(r1))))
  ex <- terra::extract(r1[[1]], v, exact = TRUE, cells = TRUE)
  if (nrow(ex) == 0) stop("No climate cells overlap the watershed.", call. = FALSE)
  w <- ex$fraction * terra::values(terra::cellSize(r1[[1]], unit = "km"))[ex$cell, 1]

  times <- as.Date(terra::time(r1))
  tab <- if (monthly) {
    data.frame(year = as.integer(format(times, "%Y")), month = as.integer(format(times, "%m")))
  } else data.frame(date = times)
  for (i in seq_len(nrow(vars))) {
    r <- rasters[[vars$variable[i]]]
    if (!identical(as.Date(terra::time(r)), times)) {
      stop("The ", vars$variable[i], " file covers different dates from ", vars$variable[1],
           ". Download them together with get_climate().", call. = FALSE)
    }
    m   <- as.matrix(terra::extract(r, ex$cell))
    num <- colSums(m * w, na.rm = TRUE)
    den <- colSums((!is.na(m)) * w)
    val <- ifelse(den > 0, num / den, NA_real_)
    tab[[vars$name[i]]] <- signif(val * vars$multiply[i] + vars$offset[i], 6)
  }
  table_file <- file.path(out_dir, sprintf("climate_%s_%s_%s.csv", source,
                                           if (monthly) "monthly" else "daily", huc))
  utils::write.csv(tab, table_file, row.names = FALSE)
  out <- stats::setNames(table_file, paste0("climate_", source))

  if (!is.null(period)) {
    period <- as.integer(period)
    if (length(period) != 2 || period[1] > period[2]) {
      stop("`period` must be two years, first and last, such as c(1991, 2020).", call. = FALSE)
    }
    yrs <- as.integer(format(times, "%Y"))
    for (y in period[1]:period[2]) {
      need <- if (monthly) 12L else as.integer(as.Date(paste0(y, "-12-31")) -
                                                 as.Date(paste0(y, "-01-01"))) + 1L
      if (sum(yrs == y) != need) {
        stop("The downloads do not cover all of ", y, ", so the ", period[1], "-", period[2],
             " means cannot be made. Download whole years with get_climate().", call. = FALSE)
      }
    }
    keep <- which(yrs >= period[1] & yrs <= period[2])
    n_years <- period[2] - period[1] + 1
    ws_out   <- sf::st_transform(ws, crs)
    template <- make_template(ws_out, crs, resolution_m)
    maps <- vapply(seq_len(nrow(vars)), function(i) {
      r <- rasters[[vars$variable[i]]][[keep]]
      m <- if (vars$annual[i] == "sum") sum(r) / n_years else terra::mean(r)
      m <- m * vars$multiply[i] + vars$offset[i]
      m <- terra::mask(terra::project(m, template, method = "bilinear"), terra::vect(ws_out))
      nm <- sprintf("%s_%s_%d_%d", source, vars$map_name[i], period[1], period[2])
      names(m) <- nm
      f <- file.path(out_dir, paste0(nm, "_", huc, "_", resolution_m, "m.tif"))
      terra::writeRaster(m, f, filetype = "COG", datatype = "FLT4S", NAflag = -9999,
                         overwrite = TRUE)
      f
    }, character(1))
    names(maps) <- sprintf("%s_%s_%d_%d", source, vars$map_name, period[1], period[2])
    out <- c(out, maps)
  }
  out
}

#' Path to the climate variable table
#'
#' The gridMET and TerraClimate variables [get_climate()] can download:
#' code, server dataset and grid names, source and output units, conversion,
#' output column and map names, whether period maps sum or average, and
#' whether the variable is downloaded by default.
#'
#' @return The path of `climate_variables.csv` in the installed package.
#' @export
#' @examples
#' v <- read.csv(climate_variables_path())
#' v[v$source == "gridmet", c("variable", "name", "units", "default")]
climate_variables_path <- function() {
  system.file("extdata", "climate_variables.csv", package = "watershedharmonize",
              mustWork = TRUE)
}

climate_server <- function() "http://thredds.northwestknowledge.net:8080/thredds/"

# Rows of the variable table for a source, in the order asked for.
climate_vars <- function(source, variables = NULL) {
  tab <- utils::read.csv(climate_variables_path(), stringsAsFactors = FALSE, na.strings = "")
  tab <- tab[tab$source == source, ]
  tab$source_units[is.na(tab$source_units)] <- ""
  tab$units[is.na(tab$units)] <- ""
  if (is.null(variables)) return(tab[tab$default, ])
  unknown <- setdiff(variables, tab$variable)
  if (length(unknown) > 0) {
    stop("Unknown ", source, " variable(s): ", paste(unknown, collapse = ", "), ". Choose from ",
         paste(tab$variable, collapse = ", "), ".", call. = FALSE)
  }
  tab[match(unique(variables), tab$variable), ]
}

# A date from a date or a year; monthly sources use the first of the month.
climate_date <- function(x, monthly, last) {
  if (is.null(x)) return(NULL)
  d <- if (is.numeric(x) || grepl("^[0-9]{4}$", x)) {
    as.Date(paste0(x, if (last) "-12-31" else "-01-01"))
  } else as.Date(x)
  if (monthly) d <- as.Date(format(d, "%Y-%m-01"))
  d
}

climate_files <- function(out_dir, source, variables, start, end, huc, monthly) {
  fmt <- if (monthly) "%Y%m" else "%Y%m%d"
  stats::setNames(file.path(out_dir, sprintf("%s_%s_%s_%s_huc12_%s.nc", source, variables,
                                             format(start, fmt), format(end, fmt), huc)),
                  variables)
}

# First and last date of a THREDDS dataset description's time axis.
climate_time_range <- function(xml) {
  axis <- regmatches(xml, regexpr("<axis [^>]*axisType=\"Time\".*?</axis>", xml, perl = TRUE))
  if (length(axis) == 0) stop("The dataset description has no time axis.", call. = FALSE)
  units <- sub(".*name=\"units\" value=\"([^\"]+)\".*", "\\1", axis)
  if (!grepl("^days since", units)) {
    stop("Unexpected time units in the dataset description: ", units, call. = FALSE)
  }
  origin <- as.Date(sub("^days since ([0-9-]+).*", "\\1", units))
  vals <- regmatches(axis, regexpr("<values[^>]*>[^<]*</values>|<values[^>]*/>", axis))
  attr_num <- function(a) {
    m <- regmatches(vals, regexpr(paste0(a, "=\"[^\"]+\""), vals))
    if (length(m) == 0) NA_real_ else as.numeric(sub('.*="([^"]+)"', "\\1", m))
  }
  start <- attr_num("start")
  days <- if (!is.na(start)) {
    start + attr_num("increment") * (c(1, attr_num("npts")) - 1)
  } else {
    x <- as.numeric(strsplit(trimws(gsub("<[^>]+>", "", vals)), "\\s+")[[1]])
    range(x)
  }
  list(first = origin + floor(days[1]), last = origin + floor(days[2]))
}

# Stop with the server's own message if a "NetCDF" file is really an error page.
check_netcdf <- function(file, what) {
  head <- readBin(file, "raw", 4)
  ok <- identical(head[1:3], charToRaw("CDF")) ||
    identical(head, as.raw(c(0x89, 0x48, 0x44, 0x46)))
  if (!ok) {
    txt <- paste(readLines(file, warn = FALSE, n = 20), collapse = " ")
    unlink(file)
    stop("The server did not return NetCDF for ", what, ". It said: ",
         substr(trimws(gsub("\\s+", " ", gsub("<[^>]+>", " ", txt))), 1, 300), call. = FALSE)
  }
  invisible(file)
}
