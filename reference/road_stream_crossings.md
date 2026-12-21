# Find where roads cross streams

Finds every point where a road line crosses a stream line, the usual
places for culverts and bridges and a common source of road sediment
reaching streams. Each crossing carries the road's and the stream's
attributes, so crossings on perennial streams or large drainages can be
picked out.

## Usage

``` r
road_stream_crossings(
  roads_file,
  streams_file,
  out_file = "4_product/data/road_crossings.gpkg"
)
```

## Arguments

- roads_file:

  Path(s) to road lines, such as harmonized `roads_*.gpkg`,
  `roads_tiger_*.gpkg`, or `roads_blm_*.gpkg`. Names, if given, become
  `road_source`; otherwise it comes from the file name.

- streams_file:

  Path to the stream lines.

- out_file:

  Path of the GeoPackage to write.

## Value

The path of `out_file`: one point per crossing with `crossing_id`,
`road_source`, `road_id`, `road_name`, the stream's `nhdplus_id`,
`stream_name`, `stream_order`, `feature_code`, `stream_flow` (perennial,
intermittent, ephemeral, or artificial path) and `drainage_area_km2`
where the streams have them, `crossing_type` (`"cross"` or `"overlap"`),
and `x` and `y`.

## Details

Where a road runs along a stream (the two lines overlap rather than
cross), the overlap is reported once, at its midpoint. Crossings are
counted per road layer: with several layers (Forest Service and Census
roads, say), a road mapped in both is counted in each, with
`road_source` telling them apart. Crossings depend on how well the two
datasets line up: a road that bridges a stream on the ground but is
mapped a little short of it is missed, and a road mapped across a stream
it does not cross is not.

## See also

[`road_density()`](https://joelwise92.github.io/watershedharmonize/reference/road_density.md)

## Examples

``` r
if (FALSE) { # \dontrun{
road_stream_crossings(c(roads_final, roads_tiger_final), streams_final,
                      out_file = "4_product/data/road_crossings_100301030801.gpkg")
} # }
```
