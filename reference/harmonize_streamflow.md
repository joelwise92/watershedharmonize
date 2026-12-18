# Convert daily discharge to m3/s

Turns the discharge from
[`get_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/get_streamflow.md)
into a tidy table: gauge, date, discharge in m3/s, approval status, and
qualifiers.

## Usage

``` r
harmonize_streamflow(streamflow_file, out_dir = "4_product/data")
```

## Arguments

- streamflow_file:

  Path from
  [`get_streamflow()`](https://joelwise92.github.io/watershedharmonize/reference/get_streamflow.md).

- out_dir:

  Folder for the table.

## Value

The path of `streamflow_<HUC12>.csv`.
