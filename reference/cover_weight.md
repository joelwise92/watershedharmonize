# Connectivity weight from canopy cover

Builds a weighting factor for
[`connectivity_index()`](https://joelwise92.github.io/watershedharmonize/reference/connectivity_index.md)
from canopy cover, such as the LANDFIRE layer from
[`harmonize_forest()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_forest.md):
less canopy means a higher weight (less impedance, better connected).
The weight changes in a straight line from `w_full_cover` at 100 percent
cover to `w_no_cover` at 0 percent. Cells with no canopy value
(non-forest in LANDFIRE) get `nonforest_weight`.

## Usage

``` r
cover_weight(
  canopy_file,
  dem_file,
  w_full_cover = 0.1,
  w_no_cover = 1,
  nonforest_weight = 1,
  out_file = "4_product/weights/cover_weight.tif"
)
```

## Arguments

- canopy_file:

  Path to a canopy cover raster in percent (0-100) on the common grid.

- dem_file:

  Path to the harmonized DEM, used for the grid and the watershed mask.

- w_full_cover, w_no_cover:

  Weights at 100 and 0 percent canopy cover.

- nonforest_weight:

  Weight for cells with no canopy value.

- out_file:

  Where to write the weight raster.

## Value

The path of the weight raster.

## Details

The defaults are a simple, uncalibrated scale chosen only so the
function runs; choose values that suit your landscape and say so when
you report results. Canopy cover is not ground cover, which is what most
directly controls sediment movement: a grassy meadow has no canopy but
is far from bare. Set `nonforest_weight` with that in mind.

## See also

[`disturbance_weight()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight.md)
for a weight built from disturbance history;
[`connectivity_index()`](https://joelwise92.github.io/watershedharmonize/reference/connectivity_index.md)
to use either one.

## Examples

``` r
if (FALSE) { # \dontrun{
w <- cover_weight(forest_final[["forest_cc"]], dem_final,
                  out_file = "4_product/weights/cover_weight.tif")
connectivity_index(dem_final, streams_final, weight = w, out_dir = "4_product/ic_cover")
} # }
```
