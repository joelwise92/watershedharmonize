# Road density for a watershed and near its streams

Computes road length per unit area for the whole watershed and for bands
along its streams (all ground within each buffer distance of a stream,
inside the watershed). Road density near streams is often a better guide
to road sediment reaching streams than density over the whole watershed.
With streams, the whole-watershed rows also give the number of
road-stream crossings and crossings per km of stream.

## Usage

``` r
road_density(
  roads_file,
  watershed_file,
  streams_file = NULL,
  buffers_m = c(30, 100),
  out_file = NULL
)
```

## Arguments

- roads_file:

  Path(s) to road lines; names, if given, become `road_source`, as in
  [`road_stream_crossings()`](https://joelwise92.github.io/watershedharmonize/reference/road_stream_crossings.md).

- watershed_file:

  Path to the watershed boundary.

- streams_file:

  Optional path to the stream lines, for the buffer rows and crossings.

- buffers_m:

  Distances from streams, in meters, for the near-stream rows.

- out_file:

  Path of the CSV to write. By default
  `4_product/data/road_density_<HUC>.csv`, which
  [`compare_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/compare_watersheds.md)
  finds.

## Value

The path of `out_file`: one row per road source and zone, with `huc12`,
`road_source`, `zone` (`"watershed"` or `"stream buffer"`), `buffer_m`,
`zone_area_km2`, `road_length_km`, `road_density_km_km2`, and for the
watershed rows `stream_length_km`, `n_crossings`, and
`crossings_per_stream_km`.

## Details

Each road layer gets its own rows, including layers with no roads in the
watershed (length 0). Layers overlap (a Forest Service road may also be
a Census road), so add them only if you know they do not.

HUC codes can start with 0, so read the table with
`read.csv(file, colClasses = c(huc12 = "character"))` to keep them as
text.

## See also

[`road_stream_crossings()`](https://joelwise92.github.io/watershedharmonize/reference/road_stream_crossings.md)

## Examples

``` r
if (FALSE) { # \dontrun{
road_density(c(fs = roads_final, census = roads_tiger_final), ws_final,
             streams_final, buffers_m = c(30, 100),
             out_file = "4_product/data/road_density_100301030801.csv")
} # }
```
