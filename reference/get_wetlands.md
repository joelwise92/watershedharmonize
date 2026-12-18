# Download National Wetlands Inventory wetlands for a watershed

Downloads the U.S. Fish and Wildlife Service National Wetlands Inventory
(NWI) wetland and deepwater habitat polygons that touch a watershed from
the NWI wetlands map service, and saves them unchanged. Polygons that
cross the boundary are kept whole;
[`harmonize_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_wetlands.md)
clips them.

## Usage

``` r
get_wetlands(
  watershed_file,
  attempts = 4,
  wait_s = 15,
  out_dir = "1_input/wetlands",
  meta_dir = "1_input/source_metadata/wetlands",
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

The path of the saved wetlands, `nwi_wetlands_huc12_<HUC12>.gpkg`.

## Details

The service returns at most 500 features per request, so the query is
paged. NWI is mapped from aerial imagery and misses some wetlands (such
as small, forested, or drier ones); its date and quality vary by area.

## See also

[`harmonize_wetlands()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_wetlands.md).

## Examples

``` r
if (FALSE) { # \dontrun{
wet_file <- get_wetlands(ws_file)
} # }
```
