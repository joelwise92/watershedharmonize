# Download Water Quality Portal sites and results for a watershed

Finds Water Quality Portal (WQP) monitoring locations inside a watershed
(or within a distance of it) and downloads their physical and chemical
results. The WQP combines samples from USGS, EPA, state agencies,
tribes, and volunteer groups.

## Usage

``` r
get_water_quality(
  watershed_file,
  buffer_m = 0,
  characteristics = NULL,
  start = NULL,
  end = NULL,
  sites_per_request = 20,
  attempts = 4,
  wait_s = 10,
  out_dir = "1_input/water_quality",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- buffer_m:

  Distance from the watershed to search, in meters; 0 (the default)
  gives sites inside the watershed.

- characteristics:

  Characteristic names to request (such as
  `c("Total suspended solids", "Turbidity")`); `NULL` for all.

- start, end:

  First and last sample date to keep; `NULL` for no limit.

- sites_per_request:

  Sites per results request.

- attempts:

  Tries per request before giving up.

- wait_s:

  Seconds to wait after the first failed try; the wait grows with each
  try.

- out_dir:

  Folder for the downloads.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the files exist.

## Value

A named vector of paths: `sites` (`wqp_sites_huc12_<HUC12>.gpkg`) and,
if any site has results, `results` (`wqp_results_huc12_<HUC12>.csv`).

## Details

The WQX 3.0 services are used, not the legacy ones: the legacy services
stopped receiving USGS data in March 2024. WQX 3.0 is still marked as in
development, and it sometimes stops partway with "INCOMPLETE DATA ...
PLEASE RETRY". So sites are found with a box search, kept by their
location, and their results are requested by site ID a few at a time,
each request retried after a growing pause.

Results are saved as returned (the `basicPhysChem` profile), one CSV for
the watershed. Needs the dataRetrieval package.

## See also

[`harmonize_water_quality()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_water_quality.md).

## Examples

``` r
if (FALSE) { # \dontrun{
wq <- get_water_quality(ws_file, characteristics = c("Total suspended solids", "Turbidity"))
} # }
```
