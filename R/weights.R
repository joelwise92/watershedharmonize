#' Connectivity weight from canopy cover
#'
#' Builds a weighting factor for [connectivity_index()] from canopy cover,
#' such as the LANDFIRE layer from [harmonize_forest()]: less canopy means a
#' higher weight (less impedance, better connected). The weight changes in a
#' straight line from `w_full_cover` at 100 percent cover to `w_no_cover` at
#' 0 percent. Cells with no canopy value (non-forest in LANDFIRE) get
#' `nonforest_weight`.
#'
#' The defaults are a simple, uncalibrated scale chosen only so the function
#' runs; choose values that suit your landscape and say so when you report
#' results. Canopy cover is not ground cover, which is what most directly
#' controls sediment movement: a grassy meadow has no canopy but is far from
#' bare. Set `nonforest_weight` with that in mind.
#'
#' @param canopy_file Path to a canopy cover raster in percent (0-100) on the
#'   common grid.
#' @param dem_file Path to the harmonized DEM, used for the grid and the
#'   watershed mask.
#' @param w_full_cover,w_no_cover Weights at 100 and 0 percent canopy cover.
#' @param nonforest_weight Weight for cells with no canopy value.
#' @param out_file Where to write the weight raster.
#'
#' @return The path of the weight raster.
#'
#' @seealso [disturbance_weight()] for a weight built from disturbance
#'   history; [connectivity_index()] to use either one.
#' @export
#' @examples
#' \dontrun{
#' w <- cover_weight(forest_final[["forest_cc"]], dem_final,
#'                   out_file = "4_product/weights/cover_weight.tif")
#' connectivity_index(dem_final, streams_final, weight = w, out_dir = "4_product/ic_cover")
#' }
cover_weight <- function(canopy_file, dem_file, w_full_cover = 0.1, w_no_cover = 1,
                         nonforest_weight = 1, out_file = "4_product/weights/cover_weight.tif") {
  for (v in c(w_full_cover, w_no_cover, nonforest_weight)) check_weight_value(v)
  dem <- terra::rast(dem_file)
  cc  <- terra::rast(canopy_file)
  if (!terra::compareGeom(cc, dem, stopOnError = FALSE)) cc <- terra::project(cc, dem, method = "near")
  if (terra::global(cc, "max", na.rm = TRUE)[[1]] > 100) {
    stop("Canopy cover should be in percent (0-100); this layer goes above 100.", call. = FALSE)
  }
  w <- w_no_cover - (w_no_cover - w_full_cover) * (cc / 100)
  w <- terra::cover(w, dem * 0 + nonforest_weight)
  write_weight(w, dem, "cover_weight", out_file)
}

#' Connectivity weight from disturbance history
#'
#' Builds a cover-management (C-factor) style weighting factor for
#' [connectivity_index()], as Borselli et al. (2008) used, from the
#' harmonized disturbance layers and a table of C values that **you supply**.
#' Start from the template ([disturbance_weight_template()]), fill in a C
#' value and its source for each row, and remove rows you do not need. The
#' package ships no C values: they depend on forest type, region, and the
#' literature you trust, so that judgment stays with you.
#'
#' **The table.** One row per case: `type` (`fire`, `harvest`, `insect`, or
#' `undisturbed`), `severity` (`1` low, `2` moderate, `3` high, `0` no
#' severity class, or `any`), `years_min` and `years_max` (years since the
#' disturbance, inclusive; blank `years_max` means no upper limit),
#' `c_factor` (between 0 and 1), and `source` (your citation). There must be
#' exactly one `undisturbed` row.
#'
#' **How each cell is assigned.** For each disturbance type, years since =
#' `reference_year` minus the type's last year. Severity is recorded only for
#' a cell's most recent disturbance, so it is used only for the type (or
#' types) that occurred in that year; for other types only `any` rows can
#' match. A row for the exact severity is preferred over an `any` row. When a
#' cell has several disturbances, it takes the highest C among them, since the
#' most open condition controls transfer. Cells with no disturbance take the
#' `undisturbed` value. If a disturbed cell matches no row, the function stops
#' and lists the cases to add.
#'
#' The weight written is the C value itself, bounded below at 0.001.
#'
#' @param dist_files Named paths of the disturbance rasters from
#'   [harmonize_disturbance()]; at least `dist_last_fire_year`,
#'   `dist_last_harvest_year`, `dist_last_insect_year`, `dist_last_severity`,
#'   and `dist_count`.
#' @param table Path to your filled-in table (CSV), or a data frame.
#' @param reference_year The year the weight should describe. By default, the
#'   latest disturbance year in the layers.
#' @param out_file Where to write the weight raster.
#'
#' @return The path of the weight raster.
#'
#' @references
#' Borselli, L., Cassi, P., and Torri, D. (2008). Prolegomena to sediment
#' and flow connectivity in the landscape: a GIS and field numerical
#' assessment. Catena 75, 268-277. \doi{10.1016/j.catena.2008.07.006}
#'
#' @export
#' @examples
#' \dontrun{
#' file.copy(disturbance_weight_template(), "c_factors.csv")
#' # ...fill in c_factor and source for each row, then:
#' w <- disturbance_weight(dist_final, "c_factors.csv",
#'                         out_file = "4_product/weights/disturbance_weight.tif")
#' connectivity_index(dem_final, streams_final, weight = w, out_dir = "4_product/ic_disturbance")
#' }
disturbance_weight <- function(dist_files, table, reference_year = NULL,
                               out_file = "4_product/weights/disturbance_weight.tif") {
  tab <- read_weight_table(table)
  need <- c("dist_last_fire_year", "dist_last_harvest_year", "dist_last_insect_year",
            "dist_last_severity", "dist_count")
  missing <- setdiff(need, names(dist_files))
  if (length(missing) > 0) {
    stop("`dist_files` is missing: ", paste(missing, collapse = ", "),
         ". Pass the named result of harmonize_disturbance().", call. = FALSE)
  }
  r <- terra::rast(unname(unlist(dist_files[need])))
  names(r) <- c("fire", "harvest", "insect", "severity", "count")
  v <- as.data.frame(terra::values(r))
  latest <- suppressWarnings(max(as.matrix(v[, c("fire", "harvest", "insect")]), na.rm = TRUE))
  if (is.null(reference_year)) {
    if (!is.finite(latest)) stop("No disturbance in these layers; set `reference_year`.", call. = FALSE)
    reference_year <- latest
    message("Using reference_year = ", reference_year, " (the latest disturbance year).")
  }

  c_cell <- rep(NA_real_, nrow(v))
  recent <- suppressWarnings(apply(v[, c("fire", "harvest", "insect")], 1, max, na.rm = TRUE))
  unmatched <- character(0)
  for (type in c("fire", "harvest", "insect")) {
    has <- !is.na(v[[type]])
    if (!any(has)) next
    since <- reference_year - v[[type]][has]
    if (any(since < 0)) {
      stop(type, " years after reference_year ", reference_year, " are present.", call. = FALSE)
    }
    sev <- ifelse(v[[type]][has] == recent[has] & !is.na(v$severity[has]),
                  as.character(v$severity[has]), NA_character_)
    combos <- unique(data.frame(since = since, sev = sev))
    combos$c <- mapply(function(s, y) lookup_c(tab, type, s, y), combos$sev, combos$since)
    key  <- paste(since, sev)
    cval <- combos$c[match(key, paste(combos$since, combos$sev))]
    bad <- combos[is.na(combos$c), ]
    if (nrow(bad) > 0) {
      unmatched <- c(unmatched, sprintf("%s, severity %s, %d years since",
                                        type, ifelse(is.na(bad$sev), "unknown (any)", bad$sev),
                                        bad$since))
    }
    idx <- which(has)
    c_cell[idx] <- pmax(c_cell[idx], cval, na.rm = TRUE)
  }
  if (length(unmatched) > 0) {
    stop("No row in the C-factor table for these cases (add rows, or widen year ranges):\n  ",
         paste(utils::head(unique(unmatched), 20), collapse = "\n  "), call. = FALSE)
  }
  c_cell[is.na(c_cell)] <- tab$c_factor[tab$type == "undisturbed"]

  w <- terra::rast(r[[1]])
  terra::values(w) <- c_cell
  # dist_count is 0 for undisturbed cells inside the watershed and NA outside
  write_weight(w, r[["count"]], "disturbance_weight", out_file)
}

#' Path to the disturbance weight template
#'
#' A blank C-factor table for [disturbance_weight()]: rows for fire by
#' severity and time since fire, harvest, insects, and undisturbed ground,
#' with empty `c_factor` and `source` columns for you to fill from the
#' literature. Copy it, fill it in, and delete or add rows as needed.
#'
#' @return The path of `disturbance_weight_template.csv` in the installed
#'   package.
#' @export
#' @examples
#' read.csv(disturbance_weight_template())
disturbance_weight_template <- function() {
  system.file("extdata", "disturbance_weight_template.csv", package = "watershedharmonize",
              mustWork = TRUE)
}

# Read and check a C-factor table.
read_weight_table <- function(table) {
  tab <- if (is.data.frame(table)) table else
    utils::read.csv(table, colClasses = "character", na.strings = "", strip.white = TRUE)
  tab <- as.data.frame(lapply(tab, as.character), stringsAsFactors = FALSE)
  need <- c("type", "severity", "years_min", "years_max", "c_factor", "source")
  if (!all(need %in% names(tab))) {
    stop("The C-factor table needs columns: ", paste(need, collapse = ", "),
         ". See disturbance_weight_template().", call. = FALSE)
  }
  tab[tab == ""] <- NA
  tab$type <- tolower(trimws(tab$type))
  bad_type <- setdiff(tab$type, c("fire", "harvest", "insect", "undisturbed"))
  if (length(bad_type) > 0) stop("Unknown type(s): ", paste(bad_type, collapse = ", "), call. = FALSE)
  if (any(is.na(tab$c_factor))) {
    stop("Fill in c_factor for every row, or delete rows you don't need (rows ",
         paste(which(is.na(tab$c_factor)), collapse = ", "), " are blank).", call. = FALSE)
  }
  tab$c_factor <- as.numeric(tab$c_factor)
  if (any(is.na(tab$c_factor) | tab$c_factor <= 0 | tab$c_factor > 1)) {
    stop("Every c_factor must be a number greater than 0 and at most 1.", call. = FALSE)
  }
  if (sum(tab$type == "undisturbed") != 1) {
    stop("The table needs exactly one 'undisturbed' row.", call. = FALSE)
  }
  tab$severity  <- ifelse(is.na(tab$severity), "any", tolower(trimws(tab$severity)))
  tab$years_min <- suppressWarnings(as.numeric(tab$years_min))
  tab$years_max <- suppressWarnings(as.numeric(tab$years_max))
  tab$years_min[is.na(tab$years_min)] <- 0
  tab
}

# C value for one case, preferring an exact-severity row over an 'any' row.
lookup_c <- function(tab, type, sev, since) {
  rows <- tab[tab$type == type & tab$years_min <= since &
                (is.na(tab$years_max) | since <= tab$years_max), ]
  if (!is.na(sev)) {
    exact <- rows[rows$severity == sev, ]
    if (nrow(exact) > 0) return(exact$c_factor[1])
  }
  any_rows <- rows[rows$severity == "any", ]
  if (nrow(any_rows) > 0) any_rows$c_factor[1] else NA_real_
}

check_weight_value <- function(v) {
  if (!is.numeric(v) || length(v) != 1 || is.na(v) || v <= 0 || v > 1) {
    stop("Weights must be single numbers greater than 0 and at most 1.", call. = FALSE)
  }
}

# Bound, mask, and write a weight raster.
write_weight <- function(w, template, name, out_file) {
  w <- terra::clamp(w, lower = 0.001, upper = 1)
  w <- terra::mask(w, template)
  names(w) <- name
  dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
  terra::writeRaster(w, out_file, filetype = "COG", datatype = "FLT4S", NAflag = -9999,
                     overwrite = TRUE)
  out_file
}
