# Tidy Water Quality Portal sites and results

Reprojects the sites from
[`get_water_quality()`](https://joelwise92.github.io/watershedharmonize/reference/get_water_quality.md)
and renames their attributes with the crosswalk, and turns the results
into a long table with one row per result: site, organization, date and
time, medium, characteristic, sample fraction, value, unit, detection
limit, and quality fields. Units are kept as reported (they differ by
characteristic and organization); `is_qc_sample` marks quality-control
samples such as blanks and replicates. A summary table gives, for each
characteristic, fraction, and unit, the number of results and sites, the
date range, and the minimum, median, and maximum value.

## Usage

``` r
harmonize_water_quality(
  wq_files,
  crs = 5070,
  clip_dir = "3_incremental/clipped",
  out_dir = "4_product/data"
)
```

## Arguments

- wq_files:

  Paths from
  [`get_water_quality()`](https://joelwise92.github.io/watershedharmonize/reference/get_water_quality.md),
  as returned.

- crs:

  EPSG code of the output coordinate system.

- clip_dir:

  Folder for the reprojected sites before renaming.

- out_dir:

  Folder for the final files.

## Value

A named vector of paths: `wq_sites`, and if there are results,
`water_quality` (`water_quality_<HUC12>.csv`) and
`water_quality_summary` (`water_quality_summary_<HUC12>.csv`).
