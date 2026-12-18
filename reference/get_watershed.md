# Download a HUC12 watershed boundary

Downloads one 12-digit hydrologic unit (HUC12) boundary from the USGS
Watershed Boundary Dataset (WBD) and saves it unchanged as a GeoPackage.
Every other layer starts from this file.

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

  The 12-digit HUC12 code, as text (keep leading zeros), such as
  `"100301030801"`. Use
  [`find_huc12()`](https://joelwise92.github.io/watershedharmonize/reference/find_huc12.md)
  to look one up from a point.

- out_dir:

  Folder for the downloaded boundary.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved boundary, `wbd_huc12_<HUC12>.gpkg`, with the WBD's
own attributes (including `huc12`, `name`, `states`, `areasqkm`,
`tohuc`, and `loaddate`).

## Details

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
} # }
```
