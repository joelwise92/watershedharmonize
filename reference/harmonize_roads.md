# Clip roads to the watershed in the output coordinate system

Reprojects road segments (from
[`get_roads()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads.md),
[`get_roads_tiger()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_tiger.md),
or
[`get_roads_blm()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_blm.md))
and clips them to the watershed boundary, ready for
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md)
with `layer = "roads"`. Only the boundary's geometry is used, so no
watershed attributes are added. Attributes such as `gis_miles` still
describe the whole road segment, not the clipped piece. An empty roads
layer stays empty.

## Usage

``` r
harmonize_roads(
  roads_file,
  watershed_file,
  crs = 5070,
  out_dir = "3_incremental/clipped",
  prefix = "roads"
)
```

## Arguments

- roads_file:

  Path to the roads.

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- out_dir:

  Folder for the clipped roads.

- prefix:

  Start of the output file name: `"roads"` for Forest Service roads,
  `"roads_tiger"` for
  [`get_roads_tiger()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_tiger.md),
  `"roads_blm"` for
  [`get_roads_blm()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads_blm.md).

## Value

The path of the clipped roads, `<prefix>_<HUC12>.gpkg`.

## Examples

``` r
if (FALSE) { # \dontrun{
clipped <- harmonize_roads(roads_file, ws_file)
final   <- harmonize_attributes(clipped, "roads")
} # }
```
