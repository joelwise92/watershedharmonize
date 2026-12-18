# Download LANDFIRE annual disturbance history for a watershed

Gets LANDFIRE Annual Disturbance (final) rasters for a range of years,
in two parts:

## Usage

``` r
get_disturbance(
  watershed_file,
  start_year = 1999,
  end_year = 2025,
  email = Sys.getenv("LANDFIRE_EMAIL"),
  crs = 5070,
  buffer_m = 1000,
  batch_size = 10,
  tables_url = NULL,
  products_file = landfire_dist_products_path(),
  out_dir = "1_input/disturbance",
  meta_dir = "1_input/source_metadata/disturbance",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column, such as the file
  from
  [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

- start_year, end_year:

  First and last disturbance years.

- email:

  Your email address, sent with the request as LANDFIRE requires.

- crs:

  EPSG code of the coordinate system LANDFIRE should return.

- buffer_m:

  Meters added around the watershed.

- batch_size:

  Years per LANDFIRE request.

- tables_url:

  Address of LANDFIRE's zip of attribute tables for all years. `NULL`
  (the default) uses
  `https://landfire.gov/sites/default/files/CSV/AllYears/DistCSV_AllYears.zip?release=R5`;
  pass another address if LANDFIRE moves the file.

- products_file:

  Table of years and LANDFIRE product names.

- out_dir:

  Folder for the downloaded zips.

- meta_dir:

  Folder for the table of products used.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the files exist.

## Value

A vector of zip paths: one per batch of years
(`landfire_dist_<first>_<last>_huc12_<HUC12>.zip`), then the attribute
tables (`landfire_DistCSV_AllYears.zip`) last.

## Details

1.  LANDFIRE's attribute tables for every disturbance year, as one zip
    of CSV files. Each year's table says what that year's raster codes
    mean (type and severity), and the meanings change between years. The
    zip is shared by every watershed, so it is downloaded once per
    `out_dir`.

2.  The rasters themselves, requested from the LANDFIRE Product Service
    with rlandfire in batches of years, for the watershed plus a buffer,
    in the output coordinate system. Each batch's zip is saved
    unchanged.

LANDFIRE product names follow no fixed pattern (2008 is `LF2008_Dist08`
but 2009 is `LF2010_Dist09`), so they come from the table at
[`landfire_dist_products_path()`](https://joelwise92.github.io/watershedharmonize/reference/landfire_dist_products_path.md).
When LANDFIRE releases a new year, add a row to a copy of that table and
pass it as `products_file`.

LANDFIRE asks for an email address with each request; see
[`get_forest()`](https://joelwise92.github.io/watershedharmonize/reference/get_forest.md).

## See also

[`harmonize_disturbance()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_disturbance.md)
to summarize the history per cell.

## Examples

``` r
if (FALSE) { # \dontrun{
dist_files <- get_disturbance(ws_file)                       # 1999-2025
recent     <- get_disturbance(ws_file, start_year = 2015)
} # }
```
