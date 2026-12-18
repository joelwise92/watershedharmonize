# Connectivity weight from disturbance history

Builds a cover-management (C-factor) style weighting factor for
[`connectivity_index()`](https://joelwise92.github.io/watershedharmonize/reference/connectivity_index.md),
as Borselli et al. (2008) used, from the harmonized disturbance layers
and a table of C values that **you supply**. Start from the template
([`disturbance_weight_template()`](https://joelwise92.github.io/watershedharmonize/reference/disturbance_weight_template.md)),
fill in a C value and its source for each row, and remove rows you do
not need. The package ships no C values: they depend on forest type,
region, and the literature you trust, so that judgment stays with you.

## Usage

``` r
disturbance_weight(
  dist_files,
  table,
  reference_year = NULL,
  out_file = "4_product/weights/disturbance_weight.tif"
)
```

## Arguments

- dist_files:

  Named paths of the disturbance rasters from
  [`harmonize_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_disturbance.md);
  at least `dist_last_fire_year`, `dist_last_harvest_year`,
  `dist_last_insect_year`, `dist_last_severity`, and `dist_count`.

- table:

  Path to your filled-in table (CSV), or a data frame.

- reference_year:

  The year the weight should describe. By default, the latest
  disturbance year in the layers.

- out_file:

  Where to write the weight raster.

## Value

The path of the weight raster.

## Details

**The table.** One row per case: `type` (`fire`, `harvest`, `insect`, or
`undisturbed`), `severity` (`1` low, `2` moderate, `3` high, `0` no
severity class, or `any`), `years_min` and `years_max` (years since the
disturbance, inclusive; blank `years_max` means no upper limit),
`c_factor` (between 0 and 1), and `source` (your citation). There must
be exactly one `undisturbed` row.

**How each cell is assigned.** For each disturbance type, years since =
`reference_year` minus the type's last year. Severity is recorded only
for a cell's most recent disturbance, so it is used only for the type
(or types) that occurred in that year; for other types only `any` rows
can match. A row for the exact severity is preferred over an `any` row.
When a cell has several disturbances, it takes the highest C among them,
since the most open condition controls transfer. Cells with no
disturbance take the `undisturbed` value. If a disturbed cell matches no
row, the function stops and lists the cases to add.

The weight written is the C value itself, bounded below at 0.001.

## References

Borselli, L., Cassi, P., and Torri, D. (2008). Prolegomena to sediment
and flow connectivity in the landscape: a GIS and field numerical
assessment. Catena 75, 268-277.
[doi:10.1016/j.catena.2008.07.006](https://doi.org/10.1016/j.catena.2008.07.006)

## Examples

``` r
if (FALSE) { # \dontrun{
file.copy(disturbance_weight_template(), "c_factors.csv")
# ...fill in c_factor and source for each row, then:
w <- disturbance_weight(dist_final, "c_factors.csv",
                        out_file = "4_product/weights/disturbance_weight.tif")
connectivity_index(dem_final, streams_final, weight = w, out_dir = "4_product/ic_disturbance")
} # }
```
