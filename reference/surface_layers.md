# Aspect and curvature from a DEM

Computes slope aspect and three curvatures from a DEM: total, profile
(along the slope, which speeds or slows flow), and plan (across the
slope, which spreads or gathers flow). Curvatures use the Zevenbergen
and Thorne (1987) fit of each cell's 3 x 3 neighborhood.

## Usage

``` r
surface_layers(dem_file, out_dir = "4_product/data")
```

## Arguments

- dem_file:

  Path to the DEM, projected in meters with square cells (the harmonized
  DEM).

- out_dir:

  Folder for the rasters.

## Value

A named vector of paths: `aspect`, `curvature`, `profile_curvature`, and
`plan_curvature`, named after the DEM (for `dem_<HUC12>_10m.tif`,
`aspect_<HUC12>_10m.tif` and so on).

## Details

Signs: every curvature is positive on convex ground (ridges, noses,
hilltops, slopes that steepen downhill) and negative on concave ground
(hollows, valleys, slopes that flatten downhill). Units are 1/m. Aspect
is in degrees clockwise from north (0 north, 90 east), `NA` on flat
cells.

## References

Zevenbergen, L. W., and Thorne, C. R. (1987). Quantitative analysis of
land surface topography. Earth Surface Processes and Landforms, 12,
47-56.

## See also

[`terrain_layers()`](https://joelwise92.github.io/watershedharmonize/reference/terrain_layers.md)
for slope and flow routing.
