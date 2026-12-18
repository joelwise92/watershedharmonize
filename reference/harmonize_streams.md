# Clip stream flowlines to the watershed in the output coordinate system

Reprojects flowlines (from
[`get_streams()`](https://joelwise92.github.io/watershedharmonize/reference/get_streams.md))
and clips them to the watershed boundary, ready for
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md)
with `layer = "streams"`. Only the boundary's geometry is used, so no
watershed attributes are added.

## Usage

``` r
harmonize_streams(
  streams_file,
  watershed_file,
  crs = 5070,
  out_dir = "3_incremental/clipped"
)
```

## Arguments

- streams_file:

  Path to the flowlines.

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- out_dir:

  Folder for the clipped flowlines.

## Value

The path of the clipped flowlines, `streams_<HUC12>.gpkg`.

## Details

Attributes are not recalculated after clipping: `lengthkm`, the smoothed
elevations, and the drainage area still describe the whole original
flowline, so a clipped outlet flowline can report a minimum elevation
below the lowest point in the watershed.

## Examples

``` r
if (FALSE) { # \dontrun{
clipped <- harmonize_streams(streams_file, ws_file)
final   <- harmonize_attributes(clipped, "streams")
} # }
```
