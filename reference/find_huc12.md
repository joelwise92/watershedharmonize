# Find the HUC12 watershed that contains a point

Looks up the 12-digit hydrologic unit (HUC12) in the USGS Watershed
Boundary Dataset that contains a point, so you can choose a study
watershed from a location on a map.

## Usage

``` r
find_huc12(lon, lat)
```

## Arguments

- lon:

  Longitude in decimal degrees (negative in the United States).

- lat:

  Latitude in decimal degrees.

## Value

A data frame with one row: `huc12` (the 12-digit code), `name`,
`states`, and `areasqkm`.

## Details

The inputs are checked before anything is downloaded. Swapped
coordinates are the most common mistake (a point written "latitude,
longitude" and entered in that order), so the function stops with a
clear message when the longitude is positive and the latitude negative,
as no point in the United States is.

## Examples

``` r
if (FALSE) { # \dontrun{
# Upper Tenderfoot Creek, Montana
find_huc12(lon = -110.93, lat = 46.93)
} # }
```
