# D-infinity flow routing (Tarboton 1997). Each cell's flow leaves along the
# steepest downhill direction over eight triangular facets formed with its
# neighbors, and is split between the two neighbors that bound that facet in
# proportion to how close the direction is to each. Works on a filled
# surface from fill_depressions(), where every interior cell has a lower
# neighbor.

# Facets as (cardinal neighbor, diagonal neighbor) offsets in a padded
# column-major matrix with NR rows; row 1 is north.
dinf_facets <- function(NR) {
  E <- NR; NE <- NR - 1; N <- -1; NW <- -NR - 1; W <- -NR; SW <- -NR + 1; S <- 1; SE <- NR + 1
  data.frame(card = c(E, N, N, W, W, S, S, E), diag = c(NE, NE, NW, NW, SW, SW, SE, SE))
}

# Receivers and fractions for every cell: two receivers (positions in
# route$cells, NA if none) and the fraction going to each. Cells with no
# downhill facet (outlets on the edge) send nothing; if a facet cannot be
# formed because a neighbor is missing, the D8 receiver gets everything.
dinf_routing <- function(W, res = 1, d8 = NULL) {
  if (is.null(d8)) d8 <- d8_routing(W, res)
  P <- pad(W); v <- as.vector(P)
  f <- dinf_facets(nrow(P))
  cells <- d8$cells
  e0 <- v[cells]
  best_s <- rep(0, length(cells))
  r1 <- rep(NA_integer_, length(cells)); r2 <- r1
  p1 <- rep(0, length(cells)); p2 <- p1
  diag_len <- sqrt(2) * res
  for (k in seq_len(nrow(f))) {
    e1 <- v[cells + f$card[k]]
    e2 <- v[cells + f$diag[k]]
    s1 <- (e0 - e1) / res          # toward the cardinal neighbor
    s2 <- (e1 - e2) / res          # across the facet toward the diagonal
    sd <- (e0 - e2) / diag_len     # straight to the diagonal neighbor
    inside <- !is.na(s1) & !is.na(s2) & s1 > 0 & s2 > 0 & atan2(s2, s1) < pi / 4
    s <- ifelse(inside, sqrt(s1^2 + s2^2), NA_real_)
    a <- ifelse(inside, atan2(s2, s1), NA_real_)   # 0 = cardinal, pi/4 = diagonal
    # Otherwise the steepest direction in this facet is along one of its edges
    edge_card <- !inside & !is.na(s1) & (is.na(sd) | s1 >= sd)
    edge_diag <- !inside & !is.na(sd) & !edge_card
    s[edge_card] <- s1[edge_card]; a[edge_card] <- 0
    s[edge_diag] <- sd[edge_diag]; a[edge_diag] <- pi / 4
    better <- !is.na(s) & s > best_s
    best_s[better] <- s[better]
    frac_diag <- a[better] / (pi / 4)
    r1[better] <- cells[better] + f$card[k]
    r2[better] <- cells[better] + f$diag[k]
    p1[better] <- 1 - frac_diag
    p2[better] <- frac_diag
  }
  pos <- integer(length(v)); pos[cells] <- seq_along(cells)
  r1 <- ifelse(is.na(r1), NA_integer_, pos[r1])
  r2 <- ifelse(is.na(r2), NA_integer_, pos[r2])
  # Fall back to D8 where no facet worked but a lower neighbor exists
  none <- is.na(r1) & !is.na(d8$ds)
  r1[none] <- d8$ds[none]; p1[none] <- 1; p2[none] <- 0
  # Drop receivers that get nothing
  r1[p1 <= 0] <- NA_integer_; r2[p2 <= 0] <- NA_integer_
  list(cells = cells, r1 = r1, r2 = r2, p1 = p1, p2 = p2, elev = e0, dims = dim(P))
}

# D-infinity accumulation of one or more per-cell values (columns of x),
# visiting cells from highest to lowest. With x = 1 this is the number of
# contributing cells, the cell itself included.
dinf_accumulate <- function(route, x = matrix(1, length(route$cells), 1)) {
  x <- as.matrix(x)
  acc <- x
  r1 <- route$r1; r2 <- route$r2; p1 <- route$p1; p2 <- route$p2
  for (i in order(route$elev, decreasing = TRUE)) {
    a <- acc[i, ]
    j <- r1[i]; if (!is.na(j)) acc[j, ] <- acc[j, ] + a * p1[i]
    j <- r2[i]; if (!is.na(j)) acc[j, ] <- acc[j, ] + a * p2[i]
  }
  acc
}

# A per-cell vector (in route$cells order) as a matrix the size of the grid.
cells_to_matrix <- function(route, x) {
  out <- rep(NA_real_, prod(route$dims)); out[route$cells] <- x
  unpad(matrix(out, route$dims[1]))
}
