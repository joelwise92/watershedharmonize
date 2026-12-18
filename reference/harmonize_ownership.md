# Clip land ownership to the watershed and put it on the common grid

Makes two products from the PAD-US areas of
[`get_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/get_ownership.md):

## Usage

``` r
harmonize_ownership(
  ownership_file,
  watershed_file,
  crs = 5070,
  resolution_m = 10,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- ownership_file:

  Path from
  [`get_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/get_ownership.md).

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- clip_dir:

  Folder for the clipped areas before renaming.

- out_dir:

  Folder for the final products.

## Value

A named vector of three paths: `ownership` (vector,
`ownership_<HUC12>.gpkg`), `ownership_manager` (raster,
`ownership_manager_<HUC12>_<resolution>m.tif`), and `legend`
(`ownership_legend_<HUC12>.csv`).

## Details

- **A vector layer** clipped to the watershed, with attributes renamed
  by the crosswalk (layer `"ownership"`). Ground that PAD-US does not
  cover becomes one polygon labeled "Private or unknown", so the layer
  covers the whole watershed.

- **A raster** on the common grid (see
  [`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md))
  coding each cell by land manager name, with 0 for private or unknown,
  plus a legend table with each code's manager name, manager type, and
  area. The raster carries the manager names too (in a companion
  `.tif.aux.xml` file), so maps label managers by name; keep that file
  with the GeoTIFF. Each cell takes the area under its center; where
  PAD-US areas overlap, fee land wins over other categories.

PAD-US codes are kept as published (for example manager type `FED`,
`STAT`, `LOC`; manager name `USFS`, `BLM`, `SLB` for state land board);
the PAD-US data standard defines them.

## Examples

``` r
if (FALSE) { # \dontrun{
own <- harmonize_ownership(get_ownership(ws_file), ws_file)
read.csv(own[["legend"]])
} # }
```
