# Summarize disturbance history per cell on the common grid

Translates each year's LANDFIRE disturbance codes with that year's own
attribute table (code meanings change between years), groups the types
with the table at
[`dist_type_groups_path()`](https://joelwise92.github.io/watershedharmonize/reference/landfire_dist_products_path.md),
and builds five summary layers:

## Usage

``` r
harmonize_disturbance(
  dist_files,
  watershed_file,
  groups_file = dist_type_groups_path(),
  products_file = landfire_dist_products_path(),
  crs = 5070,
  resolution_m = 10,
  out_dir = "4_product/data"
)
```

## Arguments

- dist_files:

  Paths from
  [`get_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/get_disturbance.md):
  the disturbance zips, then the attribute-table zip last.

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- groups_file:

  Table assigning each disturbance type to a group.

- products_file:

  Table of years and LANDFIRE product names.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- out_dir:

  Folder for the rasters and the code table.

## Value

A named vector of six paths: the five rasters
(`<layer>_<HUC12>_<resolution>m.tif`) and `codes`
(`disturbance_codes_<HUC12>.csv`).

## Details

- `dist_last_harvest_year`: most recent year with harvest, clearcut, or
  thinning;

- `dist_last_fire_year`: most recent year with fire;

- `dist_last_insect_year`: most recent year with insects or disease;

- `dist_count`: number of years with any disturbance;

- `dist_last_severity`: severity of the most recent disturbance (0 no
  severity class, 1 low, 2 medium or moderate, 3 high).

Cells never disturbed are NA in the year and severity layers and 0 in
`dist_count`. The layers are built at LANDFIRE's 30 m and then resampled
to the common grid (see
[`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md))
with nearest neighbor, since every value is a year, count, or class. A
disturbance type missing from the groups table is counted as "other",
with a warning.

A table of every code used is saved too: each year's LANDFIRE
`DIST_TYPE` and `SEVERITY` labels with the group and severity rank they
were given, so the source definitions travel with the product.

## Examples

``` r
if (FALSE) { # \dontrun{
dist_rasters <- harmonize_disturbance(get_disturbance(ws_file), ws_file)
} # }
```
