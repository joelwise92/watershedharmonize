# Download SNOTEL stations and daily data near a watershed

Finds NRCS SNOTEL stations within a distance of a watershed and
downloads their daily snow and weather records from the NRCS Air and
Water Database (AWDB) REST API. SNOTEL stations are automated mountain
sites measuring snow water equivalent, snow depth, precipitation, and
air temperature, many since the late 1970s or 1980s.

## Usage

``` r
get_snotel(
  watershed_file,
  buffer_m = 30000,
  elements = c("WTEQ", "SNWD", "PREC", "PRCP", "TAVG", "TMAX", "TMIN"),
  start = NULL,
  end = NULL,
  active_only = FALSE,
  attempts = 3,
  out_dir = "1_input/snotel",
  meta_dir = "1_input/source_metadata/snotel",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- buffer_m:

  Distance from the watershed to search, in meters. SNOTEL stations are
  sparse, so the default is 30 km; use 0 for stations inside the
  watershed only.

- elements:

  AWDB element codes; see
  [`snotel_elements_path()`](https://joelwise92.github.io/watershedharmonize/reference/snotel_elements_path.md).

- start, end:

  First and last date. `NULL` means each station's first day and today.

- active_only:

  Keep only stations still reporting.

- attempts:

  Tries per request before giving up.

- out_dir:

  Folder for the downloads.

- meta_dir:

  Folder for the station list.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the files exist.

## Value

A named vector of paths: `stations`
(`snotel_stations_huc12_<HUC12>.gpkg`) and, for each station,
`data_<id>_<state>` (the JSON reply).

## Details

The API has no spatial search, so the list of every SNOTEL station is
downloaded (and saved as source metadata) and filtered here. Each
station's record is then requested in one call and saved unchanged as
JSON. Values are in the stored US units (inches, degrees F) until
[`harmonize_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_snotel.md)
converts them.

## See also

[`harmonize_snotel()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_snotel.md),
and
[`get_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/get_gauges.md)
for stream gauges.

## Examples

``` r
if (FALSE) { # \dontrun{
sn <- get_snotel(ws_file, buffer_m = 30000, start = "1991-10-01")
} # }
```
