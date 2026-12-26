# How each layer is processed

One sentence or paragraph per layer describing what the package's
`harmonize_*()` function does to it.
[`build_layer_catalog()`](https://joelwise92.github.io/watershedharmonize/reference/build_layer_catalog.md)
copies these into the catalog, and
[`build_eml()`](https://joelwise92.github.io/watershedharmonize/reference/build_eml.md)
copies them into the EML methods. If you process a layer differently,
change its note: `notes <- processing_notes(); notes["dem"] <- "..."`.
The notes go into XML, so avoid the characters `<` and `>`.

## Usage

``` r
processing_notes()
```

## Value

A named character vector, named by layer: `watershed_boundary`, `dem`,
`streams`, `soils`, `precip`, `forest`, `disturbance`, `roads`,
`roads_tiger`, `roads_blm`, `ownership`, `landcover`, `gauges`,
`streamflow`, `fire`, `snotel`, `waterbodies`, `wetlands`, `dams`,
`geology`, `water_quality`, `climate_gridmet`, `climate_terraclimate`,
`terrain`, `connectivity`, `surface`, `wetness`, `stream_distance`,
`catchments`, `road_crossings`, `road_density`, `zonal_summary`,
`rusle`, `debris_flow`.

## Examples

``` r
processing_notes()[["soils"]]
#> [1] "Component K from first horizon with a value; map unit K as component-percent weighted mean of components with K (kwfact and kffact separately); percent of map unit without K recorded; polygons rasterized to common grid (cell centers); masked to watershed; NoData = -9999."
```
