# Download SSURGO soils for a watershed

Downloads soil survey (SSURGO) data for a watershed from the NRCS Soil
Data Access service, using the soilDB package, and saves it unchanged:

## Usage

``` r
get_soils(
  watershed_file,
  out_dir = "1_input/soils",
  meta_dir = "1_input/source_metadata/soils",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column, such as the file
  from
  [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

- out_dir:

  Folder for the downloaded soils.

- meta_dir:

  Folder for the survey and map unit tables.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the files exist.

## Value

A named vector of two paths: `polygons`
(`ssurgo_mupolygons_huc12_<HUC12>.gpkg`) and `horizons`
(`ssurgo_horizons_huc12_<HUC12>.csv`).

## Details

- the soil map unit polygons that touch the watershed, kept whole (not
  clipped), as a GeoPackage;

- the component and horizon records for those map units, including the
  K-factors `kwfact` (whole soil) and `kffact` (fine earth), as a CSV
  table.

The survey areas with their version dates, and the map unit names, are
saved as source metadata (`ssurgo_survey_areas_<HUC12>.csv` and
`ssurgo_mapunits_<HUC12>.csv`), and the survey version dates are written
to the retrieval log. SSURGO is updated once a year, so the version date
tells you which edition you have.

Soil Data Access sometimes returns an error object instead of a table
during outages; that stops with a message saying so, rather than failing
later with a confusing error.

## See also

[`harmonize_soils()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_soils.md)
to turn them into K-factor rasters.

## Examples

``` r
if (FALSE) { # \dontrun{
soils_files <- get_soils(ws_file)
} # }
```
