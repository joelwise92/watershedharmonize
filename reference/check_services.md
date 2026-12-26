# Check that the data services are up

Sends one small request to each service the package downloads from and
reports which answer, how fast, and what went wrong for those that do
not. Run it before a long build: a service that is down will fail its
layer, and
[`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md)
will carry on without it, so knowing beforehand saves a rerun. Nothing
large is downloaded: map services are asked for their description,
cloud-optimized GeoTIFFs are opened for their header only, and other
services get a request for a short page.

## Usage

``` r
check_services(layers = NULL, timeout_s = 30, quiet = FALSE)
```

## Arguments

- layers:

  Optional layer names, as in
  [`build_watershed()`](https://joelwise92.github.io/watershedharmonize/reference/build_watershed.md)'s
  `layers`, to check only the services those need (plus the watershed
  boundary service, which every build uses). By default every service is
  checked.

- timeout_s:

  Seconds to wait for each service.

- quiet:

  If `FALSE`, print one line per service as it is checked.

## Value

A data frame, one row per service: `layer`, `service`, `status` (`"up"`
or `"down"`), `seconds`, `detail` (the error for a service that is
down), and `url` (what was checked).

## Details

A service that answers here can still fail for a particular request (a
large area, a busy moment), and some fall back to a second source when
the first fails (land cover, geology), so one being down does not always
mean its layer will fail.

## Examples

``` r
if (FALSE) { # \dontrun{
check_services()
s <- check_services(c("dem", "soils", "fire"))
s[s$status == "down", ]
} # }
```
