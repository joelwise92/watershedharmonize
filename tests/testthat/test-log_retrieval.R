test_that("each download adds a row with a checksum", {
  dir <- withr::local_tempdir()
  f1 <- file.path(dir, "a.txt"); writeLines("first", f1)
  f2 <- file.path(dir, "b.txt"); writeLines("second", f2)
  log_file <- file.path(dir, "logs", "retrieval_log.csv")

  log_retrieval("a", "source A", "https://example.org/a", "v1", f1, log_path = log_file)
  log_retrieval("b", "source B", "https://example.org/b", "v2",
                paste(f1, f2, sep = "; "), log_path = log_file)

  log <- read.csv(log_file, stringsAsFactors = FALSE)
  expect_equal(nrow(log), 2)
  expect_equal(log$layer, c("a", "b"))
  expect_equal(log$md5[1], unname(tools::md5sum(f1)))
  # Several files: one checksum each, in the same order
  expect_equal(log$md5[2], paste(unname(tools::md5sum(c(f1, f2))), collapse = "; "))
})

test_that("an old log without checksums is upgraded, not rewritten", {
  dir <- withr::local_tempdir()
  log_file <- file.path(dir, "retrieval_log.csv")
  write.csv(data.frame(layer = "old", source = "s", url = "u", version = "v",
                       file = "f", retrieved = "2026-10-01 00:00:00 MDT"),
            log_file, row.names = FALSE)
  f <- file.path(dir, "new.txt"); writeLines("new", f)

  log_retrieval("new", "s", "u", "v", f, log_path = log_file)

  log <- read.csv(log_file, stringsAsFactors = FALSE)
  expect_equal(log$layer, c("old", "new"))
  expect_true(is.na(log$md5[1]))   # unknown at download time, so left NA
  expect_false(is.na(log$md5[2]))
})
