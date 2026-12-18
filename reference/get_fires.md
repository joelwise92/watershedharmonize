# Download MTBS fire perimeters and burn severity for a watershed

Downloads Monitoring Trends in Burn Severity (MTBS) burned area
boundaries for every fire that touches a watershed, and, for each year
with a fire, the MTBS thematic burn severity mosaic for the watershed.
MTBS maps large fires (generally 1,000 acres or more in the West, 500 in
the East) from 1984 on, about two years behind the present.

## Usage

``` r
get_fires(
  watershed_file,
  start_year = NULL,
  end_year = NULL,
  severity = TRUE,
  buffer_m = 300,
  attempts = 3,
  out_dir = "1_input/fire",
  meta_dir = "1_input/source_metadata/fire",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- start_year, end_year:

  First and last fire year to keep; `NULL` for no limit.

- severity:

  Also download burn severity.

- buffer_m:

  Meters added around the watershed for the severity rasters, so their
  edge is covered after resampling.

- attempts:

  Tries per request before giving up.

- out_dir:

  Folder for the downloads.

- meta_dir:

  Folder for the service descriptions.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the files exist.

## Value

A named vector of paths: `perimeters`
(`mtbs_perimeters_huc12_<HUC12>.gpkg`), and with `severity`, one
`severity_<year>` raster per fire year.

## Details

- Perimeters come from the Forest Service's MTBS map service (all years
  in one layer). Whole fires are kept, with MTBS's dNBR thresholds and
  the Landsat scenes used.

- Severity comes from the Forest Service's MTBS CONUS image service on
  GeoPlatform, which holds one 30 m mosaic per year. Each year is
  requested by itself, in EPSG:5070 at 30 m with nearest neighbor, so
  the class codes are kept. Codes are listed in
  [`mtbs_severity_classes_path()`](https://joelwise92.github.io/watershedharmonize/reference/mtbs_severity_classes_path.md).

The services' descriptions are saved as source metadata. A fire whose
year the image service does not hold yet gets a message and no severity
file.

## References

Eidenshink, J., Schwind, B., Brewer, K., Zhu, Z., Quayle, B., and
Howard, S. (2007). A project for monitoring trends in burn severity.
Fire Ecology, 3(1), 3-21. doi:10.4996/fireecology.0301003

## See also

[`harmonize_fires()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_fires.md).

## Examples

``` r
if (FALSE) { # \dontrun{
fire_raw <- get_fires(ws_file, start_year = 2000)
} # }
```
