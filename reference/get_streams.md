# Download NHDPlus HR stream flowlines for a watershed

Queries the USGS NHDPlus High Resolution (NHDPlus HR) web service for
the network flowlines that touch a watershed and saves them unchanged as
a GeoPackage, with all of the service's attributes. Flowlines that cross
the boundary are kept whole;
[`harmonize_streams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streams.md)
clips them.

## Usage

``` r
get_streams(
  watershed_file,
  tiles = 2,
  attempts = 4,
  wait_s = 15,
  out_dir = "1_input/streams",
  meta_dir = "1_input/source_metadata/streams",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column, such as the file
  from
  [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

- tiles:

  Number of tiles along each side of the bounding box.

- attempts:

  Tries per tile before giving up.

- wait_s:

  Seconds to wait after the first failed try; the wait grows with each
  try (`wait_s`, `2 * wait_s`, ...).

- out_dir:

  Folder for the downloaded flowlines.

- meta_dir:

  Folder for the web service's description (source metadata).

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved flowlines,
`nhdplushr_flowlines_huc12_<HUC12>.gpkg`.

## Details

The service can time out on large requests or when it is unstable, and
it reports a timeout the same way as an area with no streams. So the
watershed's bounding box is split into tiles (2 x 2 by default), each
tile is queried separately and retried after a growing pause, and the
tiles are then combined: flowlines crossing tile edges are
de-duplicated, and only flowlines touching the watershed are kept. That
gives the same result as one whole-watershed query.

If this watershed's streams were already downloaded, that file is
reused, as in
[`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

## See also

[`harmonize_streams()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_streams.md),
then
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md)
with `layer = "streams"`.

## Examples

``` r
if (FALSE) { # \dontrun{
ws_file      <- get_watershed("100301030801")
streams_file <- get_streams(ws_file)
} # }
```
