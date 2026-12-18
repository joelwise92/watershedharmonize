# Watershed morphometrics

Computes standard shape, relief, slope, and drainage metrics for a
watershed from its boundary, DEM, and (optionally) streams, and writes
them as a one-row table, plus the hypsometric curve as a second table.
Run it on the harmonized files (all in the same projected coordinate
system, in meters).

## Usage

``` r
watershed_metrics(
  watershed_file,
  dem_file,
  streams_file = NULL,
  out_dir = "4_product/data"
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- dem_file:

  Path to the DEM, in the same coordinate system.

- streams_file:

  Optional path to the streams, in the same coordinate system.

- out_dir:

  Folder for the tables.

## Value

A named vector of paths: `watershed_metrics`
(`watershed_metrics_<HUC12>.csv`) and `hypsometric_curve`
(`hypsometric_curve_<HUC12>.csv`, relative area above each relative
elevation from 0 to 1 by 0.05).

## Details

- Shape: area, perimeter, basin length (the longest straight line
  between two points of the boundary), elongation ratio (diameter of a
  circle of the same area divided by basin length; Schumm 1956),
  circularity ratio (area divided by the area of a circle with the same
  perimeter; Miller 1953), and form factor (area divided by basin length
  squared; Horton 1932).

- Relief: minimum, maximum, mean, and median elevation; relief (maximum
  minus minimum); relief ratio (relief divided by basin length; Schumm
  1956); and the hypsometric integral, (mean - minimum) / (maximum -
  minimum) (Pike and Wilson 1971).

- Slope: mean slope of the DEM cells inside the watershed, in degrees
  and m/m.

- Drainage (with `streams_file`): total stream length, drainage density
  (stream length divided by area; Horton 1945), and the highest stream
  order if the streams have one.

## References

Horton, R. E. (1932). Drainage-basin characteristics. Transactions of
the American Geophysical Union, 13, 350-361.

Pike, R. J., and Wilson, S. E. (1971). Elevation-relief ratio,
hypsometric integral, and geomorphic area-altitude analysis. Geological
Society of America Bulletin, 82, 1079-1084.

Schumm, S. A. (1956). Evolution of drainage systems and slopes in
badlands at Perth Amboy, New Jersey. Geological Society of America
Bulletin, 67, 597-646.

## Examples

``` r
if (FALSE) { # \dontrun{
m <- watershed_metrics(ws_final, dem_final, streams_final)
read.csv(m[["watershed_metrics"]])
} # }
```
