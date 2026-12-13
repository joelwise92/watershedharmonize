# Download provider metadata files. Some provider pages respond slowly, so the
# download time limit is raised to `timeout_s` while they download. A failed
# download gives one warning, removes any partial file, and does not stop the
# layer download. Returns the paths that were saved.
download_metadata <- function(urls, meta_dir, timeout_s = 300) {
  dir.create(meta_dir, recursive = TRUE, showWarnings = FALSE)
  old <- options(timeout = max(timeout_s, getOption("timeout")))
  on.exit(options(old), add = TRUE)
  saved <- character(0)
  for (f in names(urls)) {
    dest <- file.path(meta_dir, f)
    ok <- tryCatch({
      utils::download.file(urls[[f]], dest, mode = "wb", quiet = TRUE)
      TRUE
    }, error = function(e) FALSE, warning = function(w) FALSE)
    if (ok) {
      saved <- c(saved, dest)
    } else {
      if (file.exists(dest)) unlink(dest)
      warning("Could not download provider metadata ", f, " from ", urls[[f]],
              "; the data were saved without it.", call. = FALSE)
    }
  }
  saved
}
