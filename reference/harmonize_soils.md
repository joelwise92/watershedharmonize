# Put soil K-factors on the common grid

Computes K-factors for each map unit with
[`soil_k_by_mapunit()`](https://joelwise92.github.io/watershedharmonize/reference/soil_k_by_mapunit.md),
joins them to the map unit polygons, and rasterizes three layers onto
the watershed's common grid (see
[`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md)),
masked to the watershed:

## Usage

``` r
harmonize_soils(
  soils_files,
  watershed_file,
  crs = 5070,
  resolution_m = 10,
  out_dir = "4_product/data"
)
```

## Arguments

- soils_files:

  The two paths from
  [`get_soils()`](https://joelwise92.github.io/watershedharmonize/reference/get_soils.md):
  polygons, then horizons.

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- out_dir:

  Folder for the rasters and the map unit table.

## Value

A named vector of four paths: `soil_kw`, `soil_kf`, `soil_pct_no_k`
(`<name>_<HUC12>_<resolution>m.tif`), and `mapunits`
(`soil_mapunits_<HUC12>.csv`).

## Details

- `soil_kw`: whole-soil K-factor;

- `soil_kf`: fine-earth K-factor;

- `soil_pct_no_k`: percent of the map unit with no K-factor.

Each cell takes the value of the polygon under its center. Rasters are
cloud-optimized GeoTIFFs with -9999 as the NoData value. The map unit
table is saved alongside them.

## Examples

``` r
if (FALSE) { # \dontrun{
soil_rasters <- harmonize_soils(get_soils(ws_file), ws_file)
} # }
```
