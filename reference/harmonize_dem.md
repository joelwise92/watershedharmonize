# Put a DEM on the common grid

Reprojects the DEM onto the watershed's common grid (see
[`make_template()`](https://joelwise92.github.io/watershedharmonize/reference/make_template.md))
with bilinear resampling, which suits continuous data like elevation,
then masks it to the watershed. Cells that touch the watershed's edge
keep their values (the
[`terra::mask()`](https://rspatial.github.io/terra/reference/mask.html)
default), so the masked DEM reaches slightly past the boundary rather
than cutting it short. The unmasked reprojection is kept as an
intermediate file. The result is a cloud-optimized GeoTIFF with -9999 as
the NoData value. Elevations keep the source's vertical datum; no pits
or flats are filled.

## Usage

``` r
harmonize_dem(
  dem_file,
  watershed_file,
  crs = 5070,
  resolution_m = 10,
  out_dir = "4_product/data",
  inc_dir = "3_incremental/reprojected"
)
```

## Arguments

- dem_file:

  Path to the DEM, such as the file from
  [`get_dem()`](https://joelwise92.github.io/watershedharmonize/reference/get_dem.md).

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- crs:

  EPSG code of the output coordinate system.

- resolution_m:

  Cell size in meters.

- out_dir:

  Folder for the final DEM.

- inc_dir:

  Folder for the intermediate (unmasked) DEM.

## Value

The path of the final DEM, `dem_<HUC12>_<resolution>m.tif`.

## Examples

``` r
if (FALSE) { # \dontrun{
harmonize_dem("1_input/dem/usgs_3dep_13_huc12_100301030801.tif",
              "1_input/watershed/wbd_huc12_100301030801.gpkg")
} # }
```
