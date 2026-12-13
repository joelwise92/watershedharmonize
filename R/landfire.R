# Shared pieces for LANDFIRE requests (forest and disturbance).

# LANDFIRE requires the requester's email with each request. It is read from
# the LANDFIRE_EMAIL environment variable by default, so it never has to be
# written into a script.
check_landfire_email <- function(email) {
  if (length(email) != 1 || is.na(email) ||
      !grepl("^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$", email)) {
    stop("LANDFIRE needs your email address with each request. Either pass ",
         "`email = \"you@example.edu\"`, or save it once per computer: run ",
         "usethis::edit_r_environ(), add the line LANDFIRE_EMAIL=you@example.edu, ",
         "save, and restart R.", call. = FALSE)
  }
  email
}

# Request LANDFIRE products for an area and return the path of the zip that
# comes back, or stop with a clear message.
landfire_request <- function(products, aoi, email, crs, what) {
  resp <- tryCatch(
    rlandfire::landfireAPIv2(products = products, aoi = aoi, email = email,
                             projection = crs, path = tempfile(fileext = ".zip")),
    error = function(e) list(path = NULL, error = conditionMessage(e)))
  if (is.null(resp$path) || !file.exists(resp$path)) {
    stop("The LANDFIRE request for ", what, " did not return a file",
         if (!is.null(resp$error)) paste0(" (", resp$error, ")"),
         ". The LANDFIRE Product Service may be busy or down; wait and try again.",
         call. = FALSE)
  }
  resp$path
}

# The first GeoTIFF inside a LANDFIRE zip, read without unzipping.
read_landfire_zip <- function(zip_file) {
  tif <- grep("\\.tif$", utils::unzip(zip_file, list = TRUE)$Name, value = TRUE)[1]
  if (is.na(tif)) stop("No GeoTIFF inside ", zip_file, call. = FALSE)
  terra::rast(paste0("/vsizip/", normalizePath(zip_file, winslash = "/"), "/", tif))
}
