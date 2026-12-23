# Summarize rasters by watershed, stream buffer, or zone

Summarizes one or more rasters over the watershed, over bands along its
streams, and over the zones of any polygon layer (land manager or owner
from
[`get_ownership()`](https://joelwise92.github.io/watershedharmonize/reference/get_ownership.md),
geology units, fire perimeters, or your own), each clipped to the
watershed.

## Usage

``` r
zonal_summary(
  raster_file,
  watershed_file,
  zones_file = NULL,
  zone_field = NULL,
  streams_file = NULL,
  buffers_m = NULL,
  categorical = NULL,
  out_file = NULL
)
```

## Arguments

- raster_file:

  Path(s) to rasters. Each band is summarized; its name becomes
  `variable`.

- watershed_file:

  Path to the watershed boundary.

- zones_file:

  Optional path to polygons to summarize by, such as the harmonized
  `ownership_*.gpkg`.

- zone_field:

  Column of `zones_file` naming each zone (such as `"manager_name"` or
  `"manager_type"` for ownership). Polygons with the same value are
  combined. Without it, each polygon is its own zone.

- streams_file:

  Optional path to the stream lines, for stream buffer zones.

- buffers_m:

  Distances from streams, in meters, for the buffer zones.

- categorical:

  `NULL` to decide from class labels, or `TRUE`/`FALSE` to treat every
  raster that way.

- out_file:

  Path of the CSV to write. By default
  `4_product/data/zonal_summary_<HUC>.csv`, which
  [`compare_watersheds()`](https://joelwise92.github.io/watershedharmonize/reference/compare_watersheds.md)
  finds.

## Value

The path of `out_file`, a table with one row per variable and zone (and
class, for categorical rasters): `huc12`, `variable`, `zone_type`
(`"watershed"`, `"stream buffer"`, or the name of `zone_field`), `zone`,
`buffer_m`, `zone_area_km2`, `pct_with_data`, then for continuous
rasters `mean`, `sd`, `min`, `p25`, `median`, `p75`, `max`, and for
categorical ones `class`, `class_label`, `class_area_km2`, and
`class_percent` (percent of the zone's cells with data). Empty cells are
missing values. Read it with
`read.csv(file, colClasses = c(huc12 = "character", class = "character"), na.strings = c("", "NA"))`
to keep codes that start with 0 as text and the empty cells as `NA`.

## Details

Continuous rasters (elevation, slope, wetness index, connectivity) get
the mean, standard deviation, minimum, quartiles, and maximum.
Categorical rasters (land cover, burn severity, or any raster with class
labels) get the area and percent of each class instead; a raster counts
as categorical when it has class labels, or when `categorical = TRUE`.

A cell belongs to a zone when its center is inside it. Zones may overlap
(a 100 m stream buffer contains the 30 m one, and fire perimeters can
overlap), and each is summarized on its own. `pct_with_data` is the
share of a zone's cells with a value, so a raster that does not cover
the whole zone, or is masked to part of it, shows up.

## Examples

``` r
if (FALSE) { # \dontrun{
zonal_summary(c(twi_file, slope_file, landcover_file), ws_final,
              zones_file = ownership_final, zone_field = "manager_type",
              streams_file = streams_final, buffers_m = c(30, 100),
              out_file = "4_product/data/zonal_summary_100301030801.csv")
} # }
```
