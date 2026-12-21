#' Write metadata into the data files themselves
#'
#' Copies each layer's description, units, source, retrieval date,
#' processing, and package version into its GeoTIFF and GeoPackage files, so
#' a file copied on its own still says what it is. GIS software shows these
#' items: in QGIS under Layer Properties > Information, in ArcGIS Pro under
#' Properties > Source > Raster Information, and in R with
#' `terra::describe(file)` or `sf::gdal_utils("info", file)`.
#'
#' Rasters get the standard TIFF tags `TIFFTAG_IMAGEDESCRIPTION` (what the
#' values are, with units) and `TIFFTAG_SOFTWARE`, plus `variable`, `units`,
#' and the source items below. GeoPackages get the description in the layer's
#' `gpkg_contents` entry and one `variable_<name>` item per column ("units;
#' description"), plus the source items. Source items, when the layer is in
#' the layer catalog: `source`, `source_url`, `source_version`, `retrieved`,
#' `processing`, and `functions`. CSV tables are left alone; the data
#' dictionary describes them.
#'
#' Each file is rewritten in place (a GeoTIFF stays a cloud-optimized
#' GeoTIFF, with its band statistics computed in full). On Windows a file that is open in R or a GIS cannot be replaced:
#' close it, or remove the R objects that read it, first.
#'
#' @param files Named list of harmonized files, as given to
#'   [build_data_dictionary()]: names are crosswalk layers.
#' @param catalog_file Optional layer catalog from [build_layer_catalog()],
#'   for the source items. Files not in the catalog (such as derived terrain
#'   layers) get the description, units, and package version only.
#' @param crosswalk_file The crosswalk holding descriptions and units.
#' @param code_version Text identifying the code that made the files, such as
#'   a git commit, added to the package version.
#'
#' @return The paths of the files written, invisibly.
#' @export
#' @examples
#' \dontrun{
#' embed_metadata(list(slope = "4_product/data/slope_100301030801_10m.tif"))
#' terra::describe("4_product/data/slope_100301030801_10m.tif")
#' }
embed_metadata <- function(files, catalog_file = NULL, crosswalk_file = crosswalk_path(),
                           code_version = NA_character_) {
  if (is.null(names(files)) || any(names(files) == "")) {
    stop("`files` must be a list named by crosswalk layer.", call. = FALSE)
  }
  cw <- utils::read.csv(crosswalk_file, colClasses = "character", na.strings = "")
  cw <- expand_year_rows(cw, names(files))
  cw <- cw[toupper(cw$keep) == "TRUE", , drop = FALSE]
  catalog <- if (!is.null(catalog_file)) {
    utils::read.csv(catalog_file, colClasses = "character", na.strings = c("", "NA"))
  }
  software <- paste0("watershedharmonize ", utils::packageVersion("watershedharmonize"),
                     if (!is.na(code_version)) paste0("; ", code_version))
  gc()   # release file handles held by objects no longer in use

  written <- character(0)
  for (layer in names(files)) {
    rows <- cw[cw$layer == layer, , drop = FALSE]
    for (f in unlist(files[[layer]])) {
      if (!grepl("\\.(tif|gpkg)$", f, ignore.case = TRUE) || !file.exists(f)) next
      md <- c(software = software, written = format(Sys.Date()),
              source_items(catalog, f))
      if (grepl("\\.tif$", f, ignore.case = TRUE)) {
        md <- c(raster_items(rows, layer), md)
        rewrite_raster(f, md)
      } else {
        v <- vector_items(rows, layer)
        rewrite_vector(f, c(v$items, md), v$description)
      }
      written <- c(written, f)
    }
  }
  invisible(written)
}

# Description and units for a raster: its one crosswalk row.
raster_items <- function(rows, layer) {
  if (nrow(rows) == 0) {
    return(c(TIFFTAG_IMAGEDESCRIPTION = layer))
  }
  r <- rows[1, ]
  units <- if (is.na(r$units)) "" else r$units
  desc <- clean_md(paste0(r$harmonized_name, if (nzchar(units)) paste0(" (", units, ")"),
                          ": ", r$description))
  c(TIFFTAG_IMAGEDESCRIPTION = desc, variable = r$harmonized_name, units = units)
}

# A one-line layer description plus one item per column for a vector layer.
vector_items <- function(rows, layer) {
  if (nrow(rows) == 0) return(list(items = character(0), description = layer))
  items <- vapply(seq_len(nrow(rows)), function(i) {
    u <- if (is.na(rows$units[i])) "" else rows$units[i]
    clean_md(paste0(u, "; ", rows$description[i]))
  }, character(1))
  names(items) <- paste0("variable_", rows$harmonized_name)
  desc <- paste0(gsub("_", " ", layer), ": ", paste(rows$harmonized_name, collapse = ", "))
  list(items = items, description = clean_md(desc))
}

# Source items from the catalog row that lists this file.
source_items <- function(catalog, f) {
  if (is.null(catalog) || nrow(catalog) == 0) return(character(0))
  hit <- vapply(strsplit(catalog$harmonized_file, ";\\s*"),
                function(x) basename(f) %in% basename(x), logical(1))
  if (!any(hit)) return(character(0))
  r <- catalog[which(hit)[1], ]
  out <- c(source = r$source, source_url = r$source_url, source_version = r$version,
           retrieved = r$retrieved, processing = r$processing, functions = r$functions)
  out <- out[!is.na(out) & nzchar(out)]
  vapply(out, clean_md, character(1))
}

# GDAL metadata items are KEY=VALUE text: keep each value on one line.
clean_md <- function(x) gsub("\\s+", " ", trimws(as.character(x)))

mo_options <- function(md) {
  as.vector(rbind("-mo", paste0(names(md), "=", unname(md))))
}

rewrite_raster <- function(f, md) {
  tmp <- tempfile(fileext = ".tif")
  sf::gdal_utils("translate", f, tmp,
                 options = c("-of", "COG", "-co", "COMPRESS=LZW", "-stats", mo_options(md)))
  replace_file(tmp, f)
}

rewrite_vector <- function(f, md, description) {
  tmp <- tempfile(fileext = ".gpkg")
  sf::gdal_utils("vectortranslate", f, tmp,
                 options = c("-f", "GPKG", "-lco", paste0("DESCRIPTION=", description),
                             mo_options(md)))
  replace_file(tmp, f)
}

# Put the rewritten file in place of the original. A side-car .aux.xml (class
# labels) belongs to the original and stays; GDAL's copy of it is dropped.
replace_file <- function(tmp, f) {
  on.exit(unlink(c(tmp, paste0(tmp, ".aux.xml"))), add = TRUE)
  if (!file.copy(tmp, f, overwrite = TRUE)) {
    stop("Could not replace ", f, ". Is it open in R or a GIS? Close it and try again.",
         call. = FALSE)
  }
  invisible(f)
}
