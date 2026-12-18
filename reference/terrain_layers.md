# Terrain and flow-routing layers from the DEM

Derives four layers from a harmonized DEM (see
[`harmonize_dem()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dem.md)),
on the same grid:

## Usage

``` r
terrain_layers(dem_file, eps = 0.001, out_dir = "4_product/data")
```

## Arguments

- dem_file:

  Path to the harmonized DEM.

- eps:

  Elevation added per cell across filled depressions, in meters.

- out_dir:

  Folder for the rasters.

## Value

A named vector of four paths, `<layer>_<HUC12>_<resolution>m.tif`, named
`dem_filled`, `slope`, `flow_dir`, and `flow_acc`.

## Details

- `dem_filled`: elevation with closed depressions filled, so every cell
  drains to the watershed edge. Filling follows Planchon and Darboux
  (2002), raising each depression to its spill point plus a tiny
  gradient (`eps`, 1 mm per cell by default) so water can cross the
  filled area.

- `slope`: slope of the filled surface, in m/m (rise over run, not
  degrees), from the eight surrounding cells.

- `flow_dir`: D8 flow direction, the steepest downhill neighbor, coded
  as in ArcGIS and terra: 1 east, 2 southeast, 4 south, 8 southwest, 16
  west, 32 northwest, 64 north, 128 northeast, and 0 where flow leaves
  the watershed.

- `flow_acc`: contributing area, in km2: the area of every cell that
  drains through the cell, including itself.

The harmonized DEM itself is not changed; it keeps its pits, as the
processing notes say. Filling is a modeling choice for flow routing, so
it happens only here. Because the DEM is masked to the watershed, every
cell on the boundary can be an outlet; where the boundary follows a
ridge, little or no flow leaves there.

Everything runs in R without extra software. A 100 km2 watershed at 10 m
(about a million cells) takes roughly 10 to 30 seconds.

## References

Planchon, O., and Darboux, F. (2002). A fast, simple and versatile
algorithm to fill the depressions of digital elevation models. Catena
46, 159-176.
[doi:10.1016/S0341-8162(01)00164-3](https://doi.org/10.1016/S0341-8162%2801%2900164-3)

## Examples

``` r
if (FALSE) { # \dontrun{
terrain <- terrain_layers(dem_final)
} # }
```
