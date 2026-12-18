# Put Annual NLCD on the common grid and tabulate land cover

Resamples each year from
[`get_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/get_landcover.md)
onto the common grid (see
[`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md))
and masks it to the watershed: nearest neighbor for land cover classes,
bilinear for impervious percent. For land cover, it also writes a table
of each class's area and percent of the watershed for every year, with
class names from
[`nlcd_classes_path()`](https://joelwise92.github.io/watershedharmonize/reference/nlcd_classes_path.md).

## Usage

``` r
harmonize_landcover(
  landcover_files,
  watershed_file,
  crs = 5070,
  resolution_m = 10,
  out_dir = "4_product/data"
)
```

## Arguments

- landcover_files:

  Paths from
  [`get_landcover()`](https://joelwise92.github.io/watershedharmonize/reference/get_landcover.md),
  named by product and year (as returned).

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- out_dir:

  Folder for the rasters and table.

## Value

A named vector of raster paths
(`<product>_<year>_<HUC12>_<resolution>m.tif`), plus, for land cover,
`land_cover_summary` (`land_cover_summary_<HUC12>.csv`).

## Details

The 30 m source is resampled to the grid's cell size; at 10 m each
source cell becomes nine cells with the same class, so no detail is
added. Land cover rasters carry the class names (in a companion
`.tif.aux.xml` file), so maps label classes by name; keep that file with
the GeoTIFF.
