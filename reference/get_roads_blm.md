# Download BLM roads for a watershed

Queries the Bureau of Land Management's national Ground Transportation
Linear Features (GTLF) Public Display map service for BLM roads that
touch the watershed, and saves them unchanged (NAD83, EPSG:4269). By
default it reads layer 0 (roads managed for public motorized use) and
layer 1 (roads managed for limited public motorized use); each road
keeps a `blm_layer` column saying which. Trail layers (2-7) can be added
through `layers`.

## Usage

``` r
get_roads_blm(
  watershed_file,
  layers = c(0, 1),
  attempts = 3,
  wait_s = 15,
  page_size = 2000,
  out_dir = "1_input/roads_blm",
  meta_dir = "1_input/source_metadata/roads_blm",
  log_path = "1_input/retrieval_log.csv",
  refresh = FALSE
)
```

## Arguments

- watershed_file:

  Path to the watershed boundary with a `huc12` column, such as the file
  from
  [`get_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/get_watershed.md).

- layers:

  Layer numbers of the Public Display service to read.

- attempts:

  Tries per page before giving up.

- wait_s:

  Seconds to wait after the first failed try; the wait grows with each
  try.

- page_size:

  Segments per request (the service's maximum is 2,000).

- out_dir:

  Folder for the downloaded roads.

- meta_dir:

  Folder for the provider's metadata.

- log_path:

  Retrieval log to append to; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- refresh:

  Download again even if the file exists.

## Value

The path of the saved roads, `blm_gtlf_huc12_<HUC12>.gpkg`.

## Details

The service shows routes that BLM manages or designates for public use,
so it does not include every route BLM has inventoried. Like
[`get_roads()`](https://joelwise92.github.io/watershedharmonize/reference/get_roads.md),
results are requested in pages with retries, and a watershed with no BLM
roads gets an empty layer with every column. Several attributes are BLM
codes (asset class, surface type); each layer's description, including
the code lists, is saved as source metadata.

## See also

[`harmonize_roads()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_roads.md)
with `prefix = "roads_blm"`, then
[`harmonize_attributes()`](https://joelwise92.github.io/watershedharmonize/reference/harmonize_attributes.md)
with `layer = "roads_blm"`.

## Examples

``` r
if (FALSE) { # \dontrun{
blm <- get_roads_blm(ws_file)
blm_final <- harmonize_attributes(harmonize_roads(blm, ws_file, prefix = "roads_blm"),
                                  "roads_blm")
} # }
```
