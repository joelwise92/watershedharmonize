#' Record a download in the retrieval log
#'
#' Appends one row to a CSV log each time a source is downloaded: the layer,
#' the source, its URL, the provider's version, the downloaded file or
#' files, the date and time, and an MD5 checksum of each file. The log is
#' the provenance record for the raw data: it says exactly what each product
#' was built from, which a later download cannot recreate.
#'
#' @param layer Short layer name, such as `"dem"`.
#' @param source Plain-language description of the source and how it was read.
#' @param url Address or addresses the data came from.
#' @param version The provider's version, or the closest record of it
#'   (a release date, a load date, tile dates).
#' @param file Path of the downloaded file. Several files can be given as one
#'   string separated by `"; "`; each gets its own checksum, in the same order.
#' @param log_path Path of the log. It is created on the first call.
#'
#' @return The row that was written, invisibly, as a one-row data frame.
#'
#' @export
#' @examples
#' f <- tempfile(fileext = ".txt")
#' writeLines("example", f)
#' log_file <- tempfile(fileext = ".csv")
#' log_retrieval("example", "A test source", "https://example.org",
#'               "v1", f, log_path = log_file)
#' read.csv(log_file)
log_retrieval <- function(layer, source, url, version, file,
                          log_path = "1_input/retrieval_log.csv") {
  entry <- data.frame(
    layer     = layer,
    source    = source,
    url       = url,
    version   = version,
    file      = file,
    retrieved = format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z"),
    md5       = file_md5(file),
    stringsAsFactors = FALSE
  )
  dir.create(dirname(log_path), recursive = TRUE, showWarnings = FALSE)
  first_entry <- !file.exists(log_path)
  if (!first_entry) upgrade_log(log_path)
  utils::write.table(entry, log_path, sep = ",", row.names = FALSE,
                     col.names = first_entry, append = !first_entry)
  invisible(entry)
}

# MD5 checksum of each file in a "; "-separated list of paths, returned in
# the same order and format. A file that does not exist gives NA.
file_md5 <- function(file) {
  paths <- trimws(strsplit(file, ";", fixed = TRUE)[[1]])
  paste(unname(tools::md5sum(paths)), collapse = "; ")
}

# Logs written before checksums were added have no md5 column. Add an empty
# one so old and new rows line up. Old rows stay NA: their checksum at
# download time is unknown, and hashing the files now would record a check
# that never happened.
upgrade_log <- function(log_path) {
  log <- utils::read.csv(log_path, stringsAsFactors = FALSE)
  if (!"md5" %in% names(log)) {
    log$md5 <- NA_character_
    utils::write.csv(log, log_path, row.names = FALSE)
  }
}
