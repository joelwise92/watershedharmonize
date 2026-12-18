# Download National Inventory of Dams records for a watershed

Downloads dams from the U.S. Army Corps of Engineers National Inventory
of Dams (NID) public map service that lie inside a watershed or within a
distance of it, and saves them unchanged. The NID lists dams that are
high or significant hazard, or at least 25 feet tall and storing 15
acre-feet, or at least 6 feet tall and storing 50 acre-feet; smaller
dams are mostly missing.

## Usage

``` r
get_dams(
  watershed_file,
  buffer_m = 0,
  attempts = 3,
  out_dir = "1_input/dams",
  meta_dir = "1_input/source_metadata/dams",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column.

- buffer_m:

  Distance from the watershed to search, in meters; 0 (the default)
  gives dams inside the watershed.

- attempts:

  Tries per page before giving up.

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

The path of the saved dams, `nid_dams_huc12_<HUC12>.gpkg`.

## Details

Only owner types are requested, not owner names: many dams are owned by
private individuals.

## See also

[`harmonize_dams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_dams.md).

## Examples

``` r
if (FALSE) { # \dontrun{
dams_file <- get_dams(ws_file, buffer_m = 10000)
} # }
```
