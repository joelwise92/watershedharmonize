# Citations for the data in a build

Lists the citation for each dataset in a layer catalog, ready for the
data section of a thesis, paper, or report: the publisher's suggested
citation (with its DOI) where there is one, and otherwise the dataset,
its publisher, and its web address. Each carries the date it was
retrieved, from the catalog, and continuously updated datasets get that
year. The package itself is cited last.

## Usage

``` r
cite_data(
  catalog_file,
  format = c("text", "markdown", "bibtex"),
  include_package = TRUE,
  out_file = NULL
)
```

## Arguments

- catalog_file:

  Path to a layer catalog from
  [`build_layer_catalog()`](https://joelwise92.github.io/watershedharmonize/reference/build_layer_catalog.md)
  (as
  [`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md)
  writes), or a vector of several, to cite the data for many watersheds
  at once.

- format:

  `"text"` for reference-list entries, `"markdown"` for the same with
  links, or `"bibtex"` for a reference manager or LaTeX.

- include_package:

  Add the citation for watershedharmonize.

- out_file:

  Optional path to write the citations to.

## Value

A character vector of citations, one per dataset, in the order the
layers appear in the catalog (written to `out_file` if given).

## Details

Check the list before publishing: some datasets ask to be cited by
version or volume (NOAA Atlas 14, for example, by the volume covering
your area), and publishers update their suggested citations.

## Examples

``` r
if (FALSE) { # \dontrun{
cat(cite_data("4_product/layer_catalog_100301030801.csv"), sep = "\n\n")
cite_data("4_product/layer_catalog_100301030801.csv", format = "bibtex",
          out_file = "data_references.bib")
} # }
```
