# Record a download in the retrieval log

Appends one row to a CSV log each time a source is downloaded: the
layer, the source, its URL, the provider's version, the downloaded file
or files, the date and time, and an MD5 checksum of each file. The log
is the provenance record for the raw data: it says exactly what each
product was built from, which a later download cannot recreate.

## Usage

``` r
log_retrieval(
  layer,
  source,
  url,
  version,
  file,
  log_path = "1_input/retrieval_log.csv"
)
```

## Arguments

- layer:

  Short layer name, such as `"dem"`.

- source:

  Plain-language description of the source and how it was read.

- url:

  Address or addresses the data came from.

- version:

  The provider's version, or the closest record of it (a release date, a
  load date, tile dates).

- file:

  Path of the downloaded file. Several files can be given as one string
  separated by `"; "`; each gets its own checksum, in the same order.

- log_path:

  Path of the log. It is created on the first call.

## Value

The row that was written, invisibly, as a one-row data frame.

## Examples

``` r
f <- tempfile(fileext = ".txt")
writeLines("example", f)
log_file <- tempfile(fileext = ".csv")
log_retrieval("example", "A test source", "https://example.org",
              "v1", f, log_path = log_file)
read.csv(log_file)
#>     layer        source                 url version
#> 1 example A test source https://example.org      v1
#>                                   file               retrieved
#> 1 /tmp/Rtmpp0AS5y/file1de315e01c3b.txt 2026-12-23 23:58:22 UTC
#>                                md5
#> 1 ddce269a1e3d054cae349621c198dd52
```
