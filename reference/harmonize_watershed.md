# Reproject a watershed boundary to the output coordinate system

Reads a downloaded boundary (from
[`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md))
and writes it in the output coordinate system, ready for
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md).
Attributes are unchanged at this step, except that HUC10 and HUC8
boundaries, which the WBD gives no downstream code, get an empty
`tohuc`.

## Usage

``` r
harmonize_watershed(
  watershed_file,
  crs = 5070,
  out_dir = "3_incremental/clipped"
)
```

## Arguments

- watershed_file:

  Path to the boundary.

- crs:

  EPSG code of the output coordinate system.

- out_dir:

  Folder for the reprojected boundary.

## Value

The path of the reprojected boundary, `watershed_<HUC12>.gpkg`.

## Examples

``` r
if (FALSE) { # \dontrun{
ws_clip  <- harmonize_watershed("1_input/watershed/wbd_huc12_100301030801.gpkg")
ws_final <- harmonize_attributes(ws_clip, "watershed_boundary")
} # }
```
