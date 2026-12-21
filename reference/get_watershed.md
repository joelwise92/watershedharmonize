# Download a watershed boundary (HUC12, or a whole HUC10 or HUC8)

Downloads one hydrologic unit boundary from the USGS Watershed Boundary
Dataset (WBD) and saves it as a GeoPackage. Every other layer starts
from this file. Usually this is a HUC12; a 10- or 8-digit code gives the
whole HUC10 or HUC8 as one watershed, so that flow routing and
connectivity run through the entire unit instead of stopping at HUC12
boundaries.

## Usage

``` r
get_watershed(
  huc12,
  out_dir = "1_input/watershed",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- huc12:

  The hydrologic unit code, as text (keep leading zeros): 12 digits for
  a HUC12 (such as `"100301030801"`), or 10 or 8 digits for a whole
  HUC10 or HUC8. Use
  [`find_huc12()`](https://joelwise92.github.io/watershedharmonize/reference/find_huc12.md)
  to look a HUC12 up from a point; its first 10 or 8 digits are the
  HUC10 and HUC8 that contain it.

- out_dir:

  Folder for the downloaded boundary.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved boundary, `wbd_huc12_<code>.gpkg` (or
`wbd_huc10_`, `wbd_huc08_`), with the WBD's own attributes (including
the code, `name`, `states`, `areasqkm`, and `loaddate`).

## Details

The WBD attributes are kept unchanged. For a HUC10 or HUC8 a `huc12`
column holding the unit's own code is added, because every layer
function names its files from that column.

If the boundary was already downloaded, that file is reused. Raw files
are never edited, so an existing file is as valid as a new download, and
reusing it means the rest of a project can run while the USGS service is
down. The original download stays in the retrieval log. To download
again, delete the file or set `refresh = TRUE`.

## See also

[`harmonize_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_watershed.md)
to reproject it;
[`find_huc12()`](https://joelwise92.github.io/watershedharmonize/reference/find_huc12.md).

## Examples

``` r
if (FALSE) { # \dontrun{
ws_file <- get_watershed("100301030801")   # Upper Tenderfoot Creek, MT
basin   <- get_watershed("1003010308")     # all of Tenderfoot Creek (HUC10)
} # }
```
