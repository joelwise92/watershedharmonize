# Compare watersheds side by side

Gathers the summary tables already made for each watershed into one
table with a row per watershed, ready to sort, plot, or model. It reads,
for every HUC code it finds in `data_dir`:

## Usage

``` r
compare_watersheds(
  data_dir = "4_product/data",
  huc12 = NULL,
  buffers = FALSE,
  out_file = "4_product/watershed_comparison.csv"
)
```

## Arguments

- data_dir:

  Folder holding the tables, usually `4_product/data`.

- huc12:

  Optional codes to include; by default every code with at least one of
  the tables.

- buffers:

  If `TRUE`, also add continuous means and class percents for each
  stream buffer in the zonal summaries (columns ending
  `_within_<distance>m`).

- out_file:

  Path of the CSV to write.

## Value

The path of `out_file`. Read it with
`read.csv(file, colClasses = c(huc12 = "character"))` to keep codes that
start with 0.

## Details

- `watershed_metrics_<HUC>.csv` from
  [`watershed_metrics()`](https://joelwise92.github.io/watershedharmonize/reference/watershed_metrics.md):
  every column (area, relief, hypsometric integral, slope, drainage
  density, ...).

- `road_density_<HUC>.csv` from
  [`road_density()`](https://joelwise92.github.io/watershedharmonize/reference/road_density.md):
  for each road layer, density over the watershed and in each stream
  buffer, the number of road-stream crossings, and crossings per km of
  stream.

- `zonal_summary_<HUC>.csv` from
  [`zonal_summary()`](https://joelwise92.github.io/watershedharmonize/reference/zonal_summary.md):
  the watershed mean of each continuous raster, the percent of the
  watershed in each class of each categorical raster, and the percent of
  the watershed in each zone (such as each land manager type).

A watershed missing one of the tables gets `NA` in those columns. A
class or zone found in other watersheds but not this one gets 0 percent;
a road layer not run for this watershed gets `NA`. Column names are
built from the variable, class, and road layer names, made lowercase
with underscores: `road_density_km_km2_roads_tiger`,
`land_cover_2024_pct_evergreen_forest`, `twi_mean`,
`pct_area_manager_type_fed`.

## Examples

``` r
if (FALSE) { # \dontrun{
# After watershed_metrics(), road_density(), and zonal_summary() for each HUC12
f <- compare_watersheds("4_product/data")
x <- read.csv(f, colClasses = c(huc12 = "character"))
x[order(-x$road_density_km_km2_roads_tiger), c("huc12", "name", "area_km2")]
} # }
```
