# Download daily discharge for gauges

Downloads daily mean discharge for every gauge found by
[`get_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/get_gauges.md),
in a single request for all of them (as USGS asks, rather than one
request per site), and saves it unchanged as a CSV. Values are in ft3/s
as USGS publishes them;
[`harmonize_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streamflow.md)
converts them to m3/s.

## Usage

``` r
get_streamflow(
  gauges_file,
  start = NA,
  end = NA,
  parameter_code = "00060",
  out_dir = "1_input/streamflow",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- gauges_file:

  Path from
  [`get_gauges()`](https://joelwise92.github.io/watershedharmonize/reference/get_gauges.md).

- start, end:

  First and last dates (`"YYYY-MM-DD"`); `NA` for the beginning or end
  of the record.

- parameter_code:

  USGS parameter code; `"00060"` is discharge.

- out_dir:

  Folder for the discharge table.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved discharge,
`usgs_daily_discharge_huc12_<HUC12>.csv`, or `NULL` with a message if
there are no gauges.

## Details

Provisional values (`approval_status`) may still be revised by USGS;
their qualifiers (for example ice-affected or estimated) are kept.

## Examples

``` r
if (FALSE) { # \dontrun{
q <- get_streamflow(get_gauges(ws_file, buffer_m = 5000), start = "2000-10-01")
} # }
```
