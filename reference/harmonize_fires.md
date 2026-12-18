# Clip fire perimeters, grid burn severity, and tabulate it

Clips the perimeters from
[`get_fires()`](https://joelwise92.github.io/watershedharmonize/reference/get_fires.md)
to the watershed, adding each fire's area inside the watershed (the
whole fire's area is kept too), and renames their attributes with the
crosswalk. Each year's severity is put on the common grid (see
[`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md))
by nearest neighbor, masked to the watershed, and labeled with the class
names of
[`mtbs_severity_classes_path()`](https://joelwise92.github.io/watershedharmonize/reference/mtbs_severity_classes_path.md)
(in a companion `.tif.aux.xml` file). A table gives each class's area
and percent of the watershed by year.

## Usage

``` r
harmonize_fires(
  fire_files,
  watershed_file,
  crs = 5070,
  resolution_m = 10,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- fire_files:

  Paths from
  [`get_fires()`](https://joelwise92.github.io/watershedharmonize/reference/get_fires.md),
  as returned.

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- clip_dir:

  Folder for the clipped perimeters before renaming.

- out_dir:

  Folder for the final files.

## Value

A named vector of paths: `fires` (`mtbs_perimeters_huc12_<HUC12>.gpkg`),
one `fire_severity_<year>` raster per year, and, if there is any,
`fire_severity_summary` (`fire_severity_summary_<HUC12>.csv`).
