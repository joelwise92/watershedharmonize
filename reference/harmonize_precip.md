# Put Atlas 14 rainfall grids on the common grid as intensity

For each grid zip from
[`get_precip()`](https://joelwise92.github.io/watershedharmonize/reference/get_precip.md):

## Usage

``` r
harmonize_precip(
  precip_files,
  watershed_file,
  crosswalk_file = crosswalk_path(),
  crs = 5070,
  resolution_m = 10,
  out_dir = "4_product/data"
)
```

## Arguments

- precip_files:

  Grid zip paths from
  [`get_precip()`](https://joelwise92.github.io/watershedharmonize/reference/get_precip.md).

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crosswalk_file:

  Crosswalk table; see
  [`crosswalk_path()`](https://joelwise92.github.io/watershedharmonize/reference/crosswalk_path.md).

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- out_dir:

  Folder for the rasters.

## Value

A named vector of raster paths, `<layer>_<HUC12>_<resolution>m.tif`,
named by layer.

## Details

1.  reads the ASCII grid straight from the zip (the zip is not changed);

2.  gives it NAD83 geographic coordinates if the file has none;

3.  crops it to the watershed plus a 2 km buffer, so no cells are
    missing at the edge;

4.  converts depth in thousandths of an inch over the storm to intensity
    in mm/hr;

5.  resamples it (bilinear) onto the common grid (see
    [`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md))
    and masks it to the watershed.

The conversion factor comes from the crosswalk row for the layer (such
as `precip_2yr_30m`) when there is one, so it is recorded in one place;
otherwise it is 0.0254 divided by the duration in hours. The source
grids have 800 m cells, so the 10 m output is smooth rather than
detailed.

## Examples

``` r
if (FALSE) { # \dontrun{
precip_rasters <- harmonize_precip(get_precip(ws_file), ws_file)
} # }
```
