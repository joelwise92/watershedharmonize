#' Find the HUC12 watershed that contains a point
#'
#' Looks up the 12-digit hydrologic unit (HUC12) in the USGS Watershed
#' Boundary Dataset that contains a point, so you can choose a study
#' watershed from a location on a map.
#'
#' The inputs are checked before anything is downloaded. Swapped coordinates
#' are the most common mistake (a point written "latitude, longitude" and
#' entered in that order), so the function stops with a clear message when
#' the longitude is positive and the latitude negative, as no point in the
#' United States is.
#'
#' @param lon Longitude in decimal degrees (negative in the United States).
#' @param lat Latitude in decimal degrees.
#'
#' @return A data frame with one row: `huc12` (the 12-digit code), `name`,
#'   `states`, and `areasqkm`.
#'
#' @export
#' @examples
#' \dontrun{
#' # Upper Tenderfoot Creek, Montana
#' find_huc12(lon = -110.93, lat = 46.93)
#' }
find_huc12 <- function(lon, lat) {
  usage <- "Example: find_huc12(lon = -110.93, lat = 46.93)  (longitude first)"
  if (!is.numeric(lon) || !is.numeric(lat) || length(lon) != 1 || length(lat) != 1 ||
      is.na(lon) || is.na(lat)) {
    stop("Give lon and lat as two separate numbers, not text. ", usage, call. = FALSE)
  }
  if (abs(lat) > 90 || abs(lon) > 180 || (lon > 0 && lat < 0)) {
    stop("lon = ", lon, ", lat = ", lat, " looks swapped. In the US, longitude is ",
         "negative and latitude is positive. ", usage, call. = FALSE)
  }
  pt <- sf::st_sfc(sf::st_point(c(lon, lat)), crs = 4326)
  hu <- tryCatch(
    nhdplusTools::get_huc(AOI = pt, type = "huc12"),
    error = function(e) stop("HUC12 lookup failed; the USGS WBD service may be down. ",
                             "Try again later. (", conditionMessage(e), ")", call. = FALSE))
  if (is.null(hu) || nrow(hu) == 0) {
    stop("No HUC12 found at lon = ", lon, ", lat = ", lat,
         ". Check that the point is in the US and longitude comes first.", call. = FALSE)
  }
  as.data.frame(sf::st_drop_geometry(hu)[, c("huc12", "name", "states", "areasqkm")])
}
