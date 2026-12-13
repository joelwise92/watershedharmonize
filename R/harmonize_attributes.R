#' Rename and convert a vector layer's attributes with a crosswalk
#'
#' Applies an attribute crosswalk to a vector layer, so every layer uses
#' consistent names and units. For each attribute marked `keep = TRUE` for
#' the layer, it:
#'
#' 1. sets the source's NoData code (`nodata_source`) to `NA`;
#' 2. converts units by multiplying (`multiply_by`), such as centimeters to meters;
#' 3. converts dates (`units = "date"`) to R `Date` values, including
#'    milliseconds since 1970 when `source_units` says so;
#' 4. renames it to `harmonized_name`.
#'
#' Attributes marked `keep = FALSE`, or not listed, are dropped. If the
#' crosswalk names an attribute the data doesn't have (for example, because
#' the provider renamed a field), it stops rather than silently dropping it.
#'
#' The package's default crosswalk ([crosswalk_path()]) covers the watershed
#' boundary, streams, and roads. To keep a field it drops, such as the
#' NHDPlus flow estimates, copy it, set `keep` to `TRUE`, give a
#' `harmonized_name`, and pass your copy as `crosswalk_file`.
#'
#' @param in_file Path to the layer, such as the file from
#'   [harmonize_watershed()].
#' @param layer The layer's name in the crosswalk's `layer` column, such as
#'   `"watershed_boundary"`.
#' @param crosswalk_file Path to the crosswalk CSV.
#' @param out_dir Folder for the result. It keeps the input's file name.
#'
#' @return The path of the harmonized layer.
#'
#' @export
#' @examples
#' # The default crosswalk's rows for the watershed boundary
#' cw <- read.csv(crosswalk_path())
#' cw[cw$layer == "watershed_boundary" & cw$keep, c("source_attribute", "harmonized_name")]
harmonize_attributes <- function(in_file, layer, crosswalk_file = crosswalk_path(),
                                 out_dir = "4_product/data") {
  v  <- sf::st_read(in_file, quiet = TRUE)
  cw <- read_crosswalk(crosswalk_file, layer)
  if (nrow(cw) == 0) {
    stop("The crosswalk has no attributes marked keep = TRUE for layer \"", layer,
         "\".", call. = FALSE)
  }

  missing <- setdiff(cw$source_attribute, names(v))
  if (length(missing) > 0) {
    stop("Crosswalk attributes not found in ", layer, ": ",
         paste(missing, collapse = ", "), call. = FALSE)
  }

  out <- lapply(seq_len(nrow(cw)), function(i) {
    convert_attribute(v[[cw$source_attribute[i]]], cw[i, ])
  })
  names(out) <- cw$harmonized_name
  out <- sf::st_sf(as.data.frame(out), geometry = sf::st_geometry(v))

  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  out_file <- file.path(out_dir, basename(in_file))
  sf::st_write(out, out_file, delete_dsn = TRUE, quiet = TRUE)
  out_file
}

#' Path to the package's default attribute crosswalk
#'
#' The crosswalk lists every source attribute of each vector layer, whether
#' it is kept, its harmonized name, units, unit conversion, and NoData code.
#' See [harmonize_attributes()].
#'
#' @return The file path of `crosswalk.csv` installed with the package.
#' @export
#' @examples
#' head(read.csv(crosswalk_path()))
crosswalk_path <- function() {
  system.file("extdata", "crosswalk.csv", package = "watershedharmonize", mustWork = TRUE)
}

# The crosswalk rows for one layer, kept attributes only. All columns are read
# as text so blank cells stay blank.
read_crosswalk <- function(crosswalk_file, layer) {
  cw <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")
  cw[cw$layer == layer & toupper(cw$keep) %in% "TRUE", , drop = FALSE]
}

# Apply one crosswalk row to one column of data.
convert_attribute <- function(x, row) {
  if (!is.na(row$nodata_source)) {
    x[!is.na(x) & x == as.numeric(row$nodata_source)] <- NA
  }
  if (!is.na(row$multiply_by)) {
    x <- x * as.numeric(row$multiply_by)
  }
  if (!is.na(row$units) && row$units == "date") {
    if (!is.na(row$source_units) && grepl("milliseconds", row$source_units)) {
      x <- as.Date(as.POSIXct(x / 1000, origin = "1970-01-01", tz = "UTC"))
    } else {
      x <- as.Date(x)
    }
  }
  x
}
