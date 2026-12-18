# Find USGS stream gauges with daily discharge

Finds USGS monitoring locations in or near a watershed that have a daily
mean discharge record, using the USGS Water Data APIs through the
dataRetrieval package, and saves them as points with their name,
drainage area, and period of record. Many HUC12 watersheds have no gauge
inside them, so `buffer_m` widens the search; `inside_watershed` says
which gauges are inside the watershed itself.

## Usage

``` r
get_gauges(
  watershed_file,
  buffer_m = 0,
  parameter_code = "00060",
  out_dir = "1_input/streamflow",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- buffer_m:

  Distance around the watershed to search, in meters.

- parameter_code:

  USGS parameter code; `"00060"` is discharge (ft3/s).

- out_dir:

  Folder for the gauge list.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Search again even if the file exists.

## Value

The path of the saved gauges, `usgs_gauges_huc12_<HUC12>.gpkg` (points
in NAD83 geographic coordinates).

## Details

The USGS APIs limit requests per hour. A free API key raises the limit:
sign up at <https://api.waterdata.usgs.gov/signup/> and add
`API_USGS_PAT = "your key"` to your `.Renviron` (see
`usethis::edit_r_environ()`); dataRetrieval reads it from there.

## See also

[`get_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/get_streamflow.md)
for their daily discharge;
[`harmonize_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_gauges.md).

## Examples

``` r
if (FALSE) { # \dontrun{
gauges <- get_gauges(ws_file, buffer_m = 5000)
} # }
```
