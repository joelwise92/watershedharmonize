# Topographic wetness index

Computes the topographic wetness index, TWI = ln(a / tan b) (Beven and
Kirkby 1979), where a is the specific catchment area (upslope area per
unit contour width, taken as the cell width) and b is the local slope.
Flow is routed on the depression-filled DEM, by D-infinity (Tarboton
1997; the default, which spreads flow over hillslopes) or D8. Slopes
below 0.001 m/m are raised to 0.001 so flats do not give infinite
values.

## Usage

``` r
wetness_index(
  dem_file,
  routing = c("dinf", "d8"),
  eps = 0.001,
  out_dir = "4_product/data"
)
```

## Arguments

- dem_file:

  Path to the DEM, projected in meters with square cells.

- routing:

  `"dinf"` or `"d8"`.

- eps:

  Height step used when filling depressions; see
  [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md).

- out_dir:

  Folder for the raster.

## Value

The path of `twi_<...>.tif`, named after the DEM.

## References

Beven, K. J., and Kirkby, M. J. (1979). A physically based, variable
contributing area model of basin hydrology. Hydrological Sciences
Bulletin, 24, 43-69.
