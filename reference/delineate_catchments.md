# Delineate the catchment upstream of any point

Delineates the area draining to each of one or more points, from D8 flow
routing on the depression-filled DEM. Each point is first moved to the
cell with the most upstream area within `snap_m`, so points placed
beside a stream land on it. Every catchment is the full area upstream of
its point, so catchments of points on the same stream overlap.

## Usage

``` r
delineate_catchments(
  dem_file,
  points,
  snap_m = 50,
  eps = 0.001,
  out_file = "4_product/data/catchments.gpkg"
)
```

## Arguments

- dem_file:

  Path to the DEM, projected in meters with square cells.

- points:

  Points as an sf object or a path to a vector file; their attributes
  are kept.

- snap_m:

  Distance to search for the cell with the most upstream area. 0 uses
  each point's own cell.

- eps:

  Height step used when filling depressions; see
  [`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md).

- out_file:

  Path of the GeoPackage to write.

## Value

The path of `out_file`: one polygon per point with the point's
attributes, `outlet_x` and `outlet_y` (the snapped outlet), `snap_m`
(how far it moved), and `area_km2`.

## Details

The catchments cannot reach beyond the DEM. With a watershed's own DEM,
that is the watershed; for a point near the outlet of a larger basin,
build that basin (a HUC10 code in
[`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md))
and use its DEM.

## Examples

``` r
if (FALSE) { # \dontrun{
delineate_catchments(dem_final, gauges_final, snap_m = 100,
                     out_file = "4_product/data/gauge_catchments.gpkg")
} # }
```
