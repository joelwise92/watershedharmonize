# Download LANDFIRE forest structure for a watershed

Requests LANDFIRE products, by default 2024 canopy cover (`LF2024_CC`)
and canopy height (`LF2024_CH`), from the LANDFIRE Product Service using
the rlandfire package. The area requested is the watershed plus a
buffer, in the output coordinate system. The zip that LANDFIRE returns
is saved unchanged, with a short record of the request as source
metadata.

## Usage

``` r
get_forest(
  watershed_file,
  products = c("LF2024_CC", "LF2024_CH"),
  email = Sys.getenv("LANDFIRE_EMAIL"),
  crs = 5070,
  buffer_m = 1000,
  out_dir = "1_input/forest",
  meta_dir = "1_input/source_metadata/forest",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column, such as the file
  from
  [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

- products:

  LANDFIRE product names, as listed in LANDFIRE's product table.

- email:

  Your email address, sent with the request as LANDFIRE requires.

- crs:

  EPSG code of the coordinate system LANDFIRE should return.

- buffer_m:

  Meters added around the watershed, so the edge is covered after
  resampling.

- out_dir:

  Folder for the downloaded zip.

- meta_dir:

  Folder for the request record.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Request again even if the file exists.

## Value

The path of the saved zip, `landfire_<products>_huc12_<HUC12>.zip`.

## Details

LANDFIRE asks for an email address with each request. Pass it as
`email`, or save it once as `LANDFIRE_EMAIL` in your `.Renviron` file
(see `usethis::edit_r_environ()`), which keeps it out of your scripts.
No LANDFIRE account is needed.

## See also

[`harmonize_forest()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_forest.md)
to put the products on the common grid.

## Examples

``` r
if (FALSE) { # \dontrun{
forest_file <- get_forest(ws_file)
} # }
```
