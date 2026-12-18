# Build the layer catalog

Writes one row per layer combining the retrieval log (source, version,
retrieval date, checksum) with the properties of the raw and harmonized
files (see
[`describe_layer()`](https://joelwise92.github.io/watershedharmonize/reference/describe_layer.md)),
how the layer was processed (see
[`processing_notes()`](https://joelwise92.github.io/watershedharmonize/reference/processing_notes.md)),
and the functions and code version that made it.

## Usage

``` r
build_layer_catalog(
  raw,
  harmonized,
  log_path = "1_input/retrieval_log.csv",
  processing = processing_notes(),
  code_version = NA_character_,
  out_file = "4_product/layer_catalog.csv"
)
```

## Arguments

- raw, harmonized:

  Named lists of file paths, one element per layer. Names must match the
  layer names in the retrieval log (such as `watershed_boundary`, `dem`,
  `streams`, `soils`, `precip`, `forest`, `disturbance`, `roads`).

- log_path:

  The retrieval log; see
  [`log_retrieval()`](https://joelwise92.github.io/watershedharmonize/reference/log_retrieval.md).

- processing:

  Processing note for each layer, named by layer.

- code_version:

  Text identifying the code that made the files, such as a git commit.
  The package version is always recorded as well.

- out_file:

  Where to write the catalog.

## Value

The path of the catalog (CSV).

## Details

Each layer is matched to the newest log row that lists all of its raw
files, not just the newest row for the layer, so a log shared by several
watersheds still gives the right entry. A layer can have several files
(soils has two); the first is described and all are listed.

## Examples

``` r
if (FALSE) { # \dontrun{
build_layer_catalog(
  raw        = list(watershed_boundary = ws_raw, dem = dem_file),
  harmonized = list(watershed_boundary = ws_final, dem = dem_final))
} # }
```
