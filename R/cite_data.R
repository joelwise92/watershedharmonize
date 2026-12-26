#' Citations for the data in a build
#'
#' Lists the citation for each dataset in a layer catalog, ready for the data
#' section of a thesis, paper, or report: the publisher's suggested citation
#' (with its DOI) where there is one, and otherwise the dataset, its
#' publisher, and its web address. Each carries the date it was retrieved, from
#' the catalog, and continuously updated datasets get that year. The package
#' itself is cited last.
#'
#' Check the list before publishing: some datasets ask to be cited by
#' version or volume (NOAA Atlas 14, for example, by the volume covering your
#' area), and publishers update their suggested citations.
#'
#' @param catalog_file Path to a layer catalog from [build_layer_catalog()]
#'   (as [build_watershed()] writes), or a vector of several, to cite the data
#'   for many watersheds at once.
#' @param format `"text"` for reference-list entries, `"markdown"` for the same
#'   with links, or `"bibtex"` for a reference manager or LaTeX.
#' @param include_package Add the citation for watershedharmonize.
#' @param out_file Optional path to write the citations to.
#'
#' @return A character vector of citations, one per dataset, in the order the
#'   layers appear in the catalog (written to `out_file` if given).
#' @export
#' @examples
#' \dontrun{
#' cat(cite_data("4_product/layer_catalog_100301030801.csv"), sep = "\n\n")
#' cite_data("4_product/layer_catalog_100301030801.csv", format = "bibtex",
#'           out_file = "data_references.bib")
#' }
cite_data <- function(catalog_file, format = c("text", "markdown", "bibtex"),
                      include_package = TRUE, out_file = NULL) {
  format <- match.arg(format)
  cat <- do.call(rbind, lapply(catalog_file, function(f)
    utils::read.csv(f, colClasses = "character", na.strings = c("", "NA"))[, c("layer", "retrieved")]))
  refs <- utils::read.csv(data_citations_path(), colClasses = "character",
                          na.strings = c("", "NA"))
  cat$date <- as.Date(substr(cat$retrieved, 1, 10))
  # Latest retrieval of each layer, in catalog order
  layers <- unique(cat$layer)
  accessed <- vapply(layers, function(l) {
    d <- cat$date[cat$layer == l]
    if (all(is.na(d))) NA_character_ else format(max(d, na.rm = TRUE))
  }, character(1))
  refs$row <- seq_len(nrow(refs))
  hit <- refs[refs$layer %in% layers, , drop = FALSE]
  hit$accessed <- accessed[hit$layer]
  # One entry per citation key (several layers can share one), latest access
  hit <- hit[order(hit$key, hit$accessed, decreasing = TRUE), , drop = FALSE]
  hit <- hit[!duplicated(hit$key), , drop = FALSE]
  hit <- hit[order(match(hit$layer, layers), hit$row), , drop = FALSE]
  uncited <- setdiff(layers, refs$layer)
  uncited <- uncited[!uncited %in% c("terrain", "connectivity")]   # derived, no source data
  if (length(uncited) > 0) {
    warning("No citation is listed for: ", paste(uncited, collapse = ", "), call. = FALSE)
  }
  hit$year <- ifelse(is.na(hit$year), substr(hit$accessed, 1, 4), hit$year)
  out <- vapply(seq_len(nrow(hit)), function(i) format_citation(hit[i, ], format), character(1))
  if (include_package) out <- c(out, package_citation(format))
  if (!is.null(out_file)) {
    dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
    writeLines(out, out_file, sep = if (format == "bibtex") "\n\n" else "\n\n")
  }
  out
}

#' Path to the table of data citations
#'
#' The citations [cite_data()] uses, one or more per layer: `layer`, `key`,
#' `type`, `author` (semicolons between people), `year` (empty for
#' continuously updated data, which get the year retrieved), `title`,
#' `container` (journal or series), `publisher`, `doi`, and `url`.
#'
#' @return Path to the CSV.
#' @export
data_citations_path <- function() {
  system.file("extdata", "data_citations.csv", package = "watershedharmonize", mustWork = TRUE)
}

format_citation <- function(r, format) {
  link <- if (!is.na(r$doi)) paste0("https://doi.org/", r$doi) else r$url
  # Data are cited with the date retrieved; papers and reports are fixed
  acc <- if (!is.na(r$accessed) && !r$type %in% c("article", "report")) {
    paste0("Accessed ", r$accessed, ".")
  } else ""
  if (format == "bibtex") {
    authors <- gsub(";\\s*", " and ", r$author)
    if (!grepl(",", r$author) || grepl("^U\\.S\\.|^USDA|^NOAA|^Bureau|^National|^LANDFIRE|^Monitoring|^Soil Survey",
                                       r$author)) authors <- paste0("{", r$author, "}")
    type <- switch(r$type, article = "article", report = "techreport", "misc")
    fields <- c(author = authors, year = r$year, title = paste0("{", r$title, "}"),
                journal = if (r$type == "article") r$container else NA,
                institution = if (r$type == "report") r$publisher else NA,
                number = if (r$type == "report") r$container else NA,
                howpublished = if (r$type %in% c("misc", "dataset")) r$container else NA,
                publisher = if (r$type %in% c("misc", "dataset")) r$publisher else NA,
                doi = r$doi, url = if (is.na(r$doi)) r$url else NA,
                note = if (nzchar(acc)) acc else NA)
    fields <- fields[!is.na(fields)]
    return(paste0("@", type, "{", r$key, ",\n",
                  paste0("  ", names(fields), " = {", fields, "}", collapse = ",\n"), "\n}"))
  }
  who <- trimws(strsplit(r$author, ";")[[1]])
  authors <- if (length(who) > 1) {
    paste0(paste(who[-length(who)], collapse = ", "), ", and ", who[length(who)])
  } else who
  parts <- c(paste0(authors, ", ", r$year, ", ", r$title),
             if (!is.na(r$container)) r$container,
             if (is.na(r$container) && !is.na(r$publisher) && !identical(r$publisher, r$author))
               r$publisher)
  body <- paste(parts, collapse = ": ")
  link_txt <- if (format == "markdown") paste0("<", link, ">") else link
  trimws(paste0(body, ", ", link_txt, ". ", acc))
}

package_citation <- function(format) {
  v <- as.character(utils::packageVersion("watershedharmonize"))
  url <- "https://github.com/joelwise92/watershedharmonize"
  year <- format(Sys.Date(), "%Y")
  if (format == "bibtex") {
    return(paste0("@misc{wise_watershedharmonize,\n  author = {Wise, Joel},\n  year = {", year,
                  "},\n  title = {{watershedharmonize: Download and Harmonize Public Geospatial ",
                  "Data for Watersheds}},\n  note = {R package version ", v, "},\n  url = {",
                  url, "}\n}"))
  }
  link <- if (format == "markdown") paste0("<", url, ">") else url
  paste0("Wise, J., ", year, ", watershedharmonize: Download and Harmonize Public Geospatial ",
         "Data for Watersheds: R package version ", v, ", ", link, ".")
}
