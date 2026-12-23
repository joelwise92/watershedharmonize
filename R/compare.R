#' Compare watersheds side by side
#'
#' Gathers the summary tables already made for each watershed into one table
#' with a row per watershed, ready to sort, plot, or model. It reads, for
#' every HUC code it finds in `data_dir`:
#'
#' * `watershed_metrics_<HUC>.csv` from [watershed_metrics()]: every column
#'   (area, relief, hypsometric integral, slope, drainage density, ...).
#' * `road_density_<HUC>.csv` from [road_density()]: for each road layer,
#'   density over the watershed and in each stream buffer, the number of
#'   road-stream crossings, and crossings per km of stream.
#' * `zonal_summary_<HUC>.csv` from [zonal_summary()]: the watershed mean of
#'   each continuous raster, the percent of the watershed in each class of
#'   each categorical raster, and the percent of the watershed in each zone
#'   (such as each land manager type).
#'
#' A watershed missing one of the tables gets `NA` in those columns. A class
#' or zone found in other watersheds but not this one gets 0 percent; a road
#' layer not run for this watershed gets `NA`. Column names are built
#' from the variable, class, and road layer names, made lowercase with
#' underscores: `road_density_km_km2_roads_tiger`,
#' `land_cover_2024_pct_evergreen_forest`, `twi_mean`,
#' `pct_area_manager_type_fed`.
#'
#' @param data_dir Folder holding the tables, usually `4_product/data`.
#' @param huc12 Optional codes to include; by default every code with at least
#'   one of the tables.
#' @param buffers If `TRUE`, also add continuous means and class percents for
#'   each stream buffer in the zonal summaries (columns ending
#'   `_within_<distance>m`).
#' @param out_file Path of the CSV to write.
#'
#' @return The path of `out_file`. Read it with
#'   `read.csv(file, colClasses = c(huc12 = "character"))` to keep codes that
#'   start with 0.
#' @export
#' @examples
#' \dontrun{
#' # After watershed_metrics(), road_density(), and zonal_summary() for each HUC12
#' f <- compare_watersheds("4_product/data")
#' x <- read.csv(f, colClasses = c(huc12 = "character"))
#' x[order(-x$road_density_km_km2_roads_tiger), c("huc12", "name", "area_km2")]
#' }
compare_watersheds <- function(data_dir = "4_product/data", huc12 = NULL, buffers = FALSE,
                               out_file = "4_product/watershed_comparison.csv") {
  code <- "([0-9]{12}|[0-9]{10}|[0-9]{8})"
  find <- function(stem) {
    f <- list.files(data_dir, paste0("^", stem, "_", code, "\\.csv$"), full.names = TRUE)
    stats::setNames(f, sub(paste0("^", stem, "_", code, "\\.csv$"), "\\1", basename(f)))
  }
  tabs <- list(metrics = find("watershed_metrics"), roads = find("road_density"),
               zonal = find("zonal_summary"))
  hucs <- if (!is.null(huc12)) as.character(huc12) else
    sort(unique(unlist(lapply(tabs, names))))
  if (length(hucs) == 0) {
    stop("No watershed_metrics_<HUC>.csv, road_density_<HUC>.csv, or zonal_summary_<HUC>.csv ",
         "files in ", data_dir, ". Run watershed_metrics(), road_density(), or zonal_summary() ",
         "for each watershed first.", call. = FALSE)
  }

  parts <- lapply(hucs, function(h) list(
    id = list(huc12 = h, name = watershed_name(data_dir, h)),
    metrics = if (h %in% names(tabs$metrics)) metrics_columns(tabs$metrics[[h]]),
    roads = if (h %in% names(tabs$roads)) road_columns(tabs$roads[[h]]),
    zonal = if (h %in% names(tabs$zonal)) zonal_columns(tabs$zonal[[h]], buffers)))
  # Same columns for every row, grouped by table, each group in the order first seen
  cols <- unlist(lapply(c("id", "metrics", "roads", "zonal"), function(g)
    unique(unlist(lapply(parts, function(p) names(p[[g]]))))))
  rows <- lapply(parts, function(p) do.call(c, unname(p)))
  out <- do.call(rbind, lapply(rows, function(v) {
    v <- v[cols]; names(v) <- cols
    v[vapply(v, is.null, logical(1))] <- NA
    as.data.frame(v, stringsAsFactors = FALSE, check.names = FALSE)
  }))
  # A class missing from a watershed that has the zonal table covers 0 %
  pct <- grepl("_pct_|^pct_area_", names(out))
  has_zonal <- out$huc12 %in% names(tabs$zonal)
  for (j in which(pct)) out[[j]][has_zonal & is.na(out[[j]])] <- 0
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  utils::write.csv(out, out_file, row.names = FALSE, na = "")
  message(nrow(out), " watershed(s), ", ncol(out) - 2, " column(s) compared")
  out_file
}

slug <- function(x) gsub("^_+|_+$", "", gsub("[^a-z0-9]+", "_", tolower(as.character(x))))

watershed_name <- function(data_dir, h) {
  f <- file.path(data_dir, paste0("watershed_", h, ".gpkg"))
  if (!file.exists(f)) return(NA_character_)
  ws <- sf::st_drop_geometry(sf::st_read(f, quiet = TRUE))
  col <- intersect(c("watershed_name", "name"), names(ws))
  if (length(col) == 0) NA_character_ else as.character(ws[[col[1]]][1])
}

metrics_columns <- function(f) {
  m <- utils::read.csv(f, colClasses = c(huc12 = "character"), check.names = FALSE)
  as.list(m[1, setdiff(names(m), "huc12"), drop = FALSE])
}

road_columns <- function(f) {
  d <- utils::read.csv(f, colClasses = c(huc12 = "character"), na.strings = c("", "NA"))
  v <- list()
  for (i in seq_len(nrow(d))) {
    s <- slug(d$road_source[i])
    if (d$zone[i] == "watershed") {
      v[[paste0("road_density_km_km2_", s)]] <- d$road_density_km_km2[i]
      v[[paste0("n_crossings_", s)]] <- d$n_crossings[i]
      v[[paste0("crossings_per_stream_km_", s)]] <- d$crossings_per_stream_km[i]
    } else {
      v[[paste0("road_density_km_km2_", s, "_within_", d$buffer_m[i], "m")]] <-
        d$road_density_km_km2[i]
    }
  }
  v
}

zonal_columns <- function(f, buffers) {
  d <- utils::read.csv(f, colClasses = c(huc12 = "character", class = "character"),
                       na.strings = c("", "NA"))
  keep <- d$zone_type == "watershed" | (buffers & d$zone_type == "stream buffer")
  suffix <- ifelse(d$zone_type == "stream buffer", paste0("_within_", d$buffer_m, "m"), "")
  v <- list()
  for (i in which(keep)) {
    var <- slug(d$variable[i])
    if (is.na(d$class[i])) {
      v[[paste0(var, "_mean", suffix[i])]] <- d$mean[i]
    } else {
      lab <- if (!is.na(d$class_label[i])) d$class_label[i] else d$class[i]
      v[[paste0(var, "_pct_", slug(lab), suffix[i])]] <- d$class_percent[i]
    }
  }
  # Share of the watershed in each zone of a polygon layer (from the first variable)
  ws_area <- d$zone_area_km2[d$zone_type == "watershed"][1]
  z <- d[!d$zone_type %in% c("watershed", "stream buffer"), , drop = FALSE]
  z <- z[!duplicated(paste(z$zone_type, z$zone)), , drop = FALSE]
  for (i in seq_len(nrow(z))) {
    v[[paste0("pct_area_", slug(z$zone_type[i]), "_", slug(z$zone[i]))]] <-
      round(100 * z$zone_area_km2[i] / ws_area, 2)
  }
  v
}
