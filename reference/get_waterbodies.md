# Download NHDPlus HR waterbodies for a watershed

Downloads the NHDPlus High Resolution waterbodies (lakes, ponds,
reservoirs, swamps and marshes, ice masses, and playas) that touch a
watershed from the USGS NHDPlus HR map service, and saves them
unchanged. Waterbodies that cross the boundary are kept whole;
[`harmonize_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_waterbodies.md)
clips them.

## Usage

``` r
get_waterbodies(
  watershed_file,
  attempts = 4,
  wait_s = 15,
  out_dir = "1_input/waterbodies",
  meta_dir = "1_input/source_metadata/waterbodies",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- attempts:

  Tries per page before giving up.

- wait_s:

  Seconds to wait after the first failed try; the wait grows with each
  try.

- out_dir:

  Folder for the download.

- meta_dir:

  Folder for the layer description.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved waterbodies,
`nhdplushr_waterbodies_huc12_<HUC12>.gpkg`.

## Details

The layer is queried directly, page by page, rather than through
nhdplusTools: the service often times out, and a direct query reports a
timeout as an error instead of as an area with no waterbodies.

## See also

[`harmonize_waterbodies()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_waterbodies.md).

## Examples

``` r
if (FALSE) { # \dontrun{
wb_file <- get_waterbodies(ws_file)
} # }
```
