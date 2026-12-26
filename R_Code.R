#!/usr/bin/env Rscript
# Longitudinal symptom network analysis using binary Ising models.
# Input: prepared patient-period rows, exactly named S1 through S37 symptom columns.
# Never commit real patient data or analysis outputs.

options(stringsAsFactors = FALSE)
VALID_PERIODS <- paste0("T", 1:6)
SYMPTOMS <- paste0("S", 1:37)
NEEDED <- c("IsingFit", "bootnet", "qgraph", "igraph", "readxl", "RColorBrewer")

parse_args <- function(args) {
  out <- list(input = NULL, output = "results", periods = "T1,T2,T3,T4,T5,T6",
              sheet = "R_data", boots = 1000L, cores = 1L, seed = 2025L)
  if (length(args) %% 2L != 0L) stop("Arguments must be --key value pairs.", call. = FALSE)
  given <- character()
  i <- 1L
  while (i <= length(args)) {
    if (!startsWith(args[[i]], "--")) stop("Expected an option starting with --.", call. = FALSE)
    key <- sub("^--", "", args[[i]])
    if (!key %in% names(out) || key %in% given) stop("Unknown or duplicate option: --", key, call. = FALSE)
    given <- c(given, key)
    out[[key]] <- args[[i + 1L]]
    i <- i + 2L
  }
  if (is.null(out$input) || !nzchar(out$input)) stop("Provide --input <CSV-or-XLSX-file>.", call. = FALSE)
  integer_option <- function(value, name, minimum) {
    value <- as.character(value)
    if (!grepl("^[0-9]+$", value)) stop(name, " must be an integer.", call. = FALSE)
    number <- suppressWarnings(as.integer(value))
    if (is.na(number) || number < minimum) stop(name, " must be >= ", minimum, ".", call. = FALSE)
    number
  }
  out$boots <- integer_option(out$boots, "--boots", 0L)
  out$cores <- integer_option(out$cores, "--cores", 1L)
  out$seed <- integer_option(out$seed, "--seed", 0L)
  out$periods <- trimws(strsplit(out$periods, ",", fixed = TRUE)[[1]])
  validate_periods(out$periods)
  out
}

validate_periods <- function(periods) {
  if (!length(periods) || anyNA(periods) || any(!periods %in% VALID_PERIODS) || anyDuplicated(periods))
    stop("Periods must be unique values from T1 to T6.", call. = FALSE)
  invisible(periods)
}

read_input <- function(path, sheet) {
  if (!file.exists(path)) stop("Input file does not exist.", call. = FALSE)
  ext <- tolower(tools::file_ext(path))
  if (ext == "csv") return(utils::read.csv(path, check.names = FALSE))
  if (ext %in% c("xlsx", "xls")) {
    if (!requireNamespace("readxl", quietly = TRUE)) stop("Install readxl to read Excel.")
    return(as.data.frame(readxl::read_excel(path, sheet = sheet, .name_repair = "minimal")))
  }
  stop("Input must be .csv, .xlsx, or .xls.", call. = FALSE)
}

prepare_all_periods <- function(dat, periods) {
  validate_periods(periods)
  if (!is.data.frame(dat) || anyDuplicated(names(dat))) stop("Input must have unique column names.")
  missing <- setdiff(SYMPTOMS, names(dat))
  if (length(missing)) stop("Missing required symptom columns: ", paste(missing, collapse = ", "))
  if ("period" %in% names(dat)) {
    labels <- trimws(as.character(dat$period))
    if (anyNA(labels) || any(!labels %in% VALID_PERIODS))
      stop("period must contain only T1-T6 with no missing labels.")
  } else {
    if (length(periods) != 1L)
      stop("Multiple periods require a period column; refusing to reuse one dataset across periods.")
    labels <- rep(periods[[1]], nrow(dat))
  }
  extras <- setdiff(names(dat), c(SYMPTOMS, "period"))
  if (length(extras)) message("Ignoring ", length(extras), " non-symptom metadata column(s).")
  # Explicitly select S1-S37; metadata, IDs and other numeric columns never enter the network.
  x <- dat[, SYMPTOMS, drop = FALSE]
  if (!all(vapply(x, is.numeric, logical(1)))) stop("S1-S37 must be numeric binary 0/1 columns.")
  if (anyNA(x)) stop("Missing symptom values; apply and report a documented preprocessing policy first.")
  if (!all(vapply(x, function(z) all(is.finite(z) & z %in% c(0, 1)), logical(1))))
    stop("Symptom columns must contain only finite 0/1 values.")
  # Prepare and validate every requested period before fitting or creating output files.
  result <- lapply(periods, function(period) {
    subset <- x[labels == period, , drop = FALSE]
    if (nrow(subset) < 2L) stop(period, ": fewer than two observations.")
    keep <- vapply(subset, function(z) length(unique(z)) > 1L, logical(1))
    if (sum(keep) < 2L) stop(period, ": fewer than two non-constant symptom columns remain.")
    if (any(!keep)) warning(period, ": removing constant symptoms: ", paste(names(subset)[!keep], collapse = ", "))
    list(data = subset[, keep, drop = FALSE], dropped = names(subset)[!keep], n = nrow(subset))
  })
  names(result) <- periods
  result
}

run_period <- function(prepared, period, output_dir, boots, cores) {
  x <- prepared$data
  period_dir <- file.path(output_dir, period)
  dir.create(period_dir, recursive = TRUE, showWarnings = FALSE)
  net <- bootnet::estimateNetwork(x, default = "IsingFit", tuning = 0.5, rule = "AND", missing = "stop")
  w <- net$graph
  if (!is.matrix(w) || !all(dim(w) == ncol(x)) || any(!is.finite(w))) stop(period, ": invalid estimated weight matrix.")
  dimnames(w) <- list(names(x), names(x))
  utils::write.csv(w, file.path(period_dir, "adjacency_matrix.csv"), row.names = TRUE)
  cent <- qgraph::centrality_auto(w)$node.centrality
  utils::write.csv(cent, file.path(period_dir, "centrality.csv"), row.names = TRUE)

  # Walktrap uses non-negative edge weights; retain the absolute Ising weights
  # for community detection and keep the signed weights in the adjacency export.
  community_graph <- igraph::graph_from_adjacency_matrix(abs(w), mode = "undirected",
                                                          weighted = TRUE, diag = FALSE)
  community_fit <- igraph::cluster_walktrap(community_graph, weights = igraph::E(community_graph)$weight)
  membership <- data.frame(symptom = colnames(w), community = igraph::membership(community_fit))
  utils::write.csv(membership, file.path(period_dir, "communities.csv"), row.names = FALSE)

  grDevices::png(file.path(period_dir, "network.png"), width = 1800, height = 1400, res = 180)
  qgraph::qgraph(w, layout = "spring", labels = colnames(w), theme = "colorblind")
  grDevices::dev.off()
  grDevices::png(file.path(period_dir, "centrality.png"), width = 1800, height = 1400, res = 180)
  qgraph::centralityPlot(w, include = c("Strength", "Betweenness", "Closeness"), orderBy = "Strength")
  grDevices::dev.off()
  grDevices::png(file.path(period_dir, "communities.png"), width = 1800, height = 1400, res = 180)
  qgraph::qgraph(w, layout = "spring", labels = colnames(w), groups = split(membership$symptom, membership$community),
                 color = grDevices::colorRampPalette(RColorBrewer::brewer.pal(8L, "Set2"))(length(unique(membership$community))))
  grDevices::dev.off()

  if (boots > 0L) {
    nonparam <- bootnet::bootnet(net, nBoots = boots, type = "nonparametric", statistics = "edge", nCores = cores)
    utils::write.csv(nonparam$bootTable, file.path(period_dir, "edge_bootstrap.csv"), row.names = FALSE)
    utils::write.csv(nonparam$sampleTable, file.path(period_dir, "sample_estimates.csv"), row.names = FALSE)
    case <- bootnet::bootnet(net, nBoots = boots, type = "case", statistics = c("strength", "betweenness", "closeness"), nCores = cores)
    capture.output(bootnet::corStability(case), file = file.path(period_dir, "centrality_stability.txt"))
  }
  message("Finished ", period, " (n=", nrow(x), ", symptoms=", ncol(x), ")")
}

main <- function(args = commandArgs(trailingOnly = TRUE)) {
  args <- parse_args(args)
  input_data <- read_input(args$input, args$sheet)
  prepared <- prepare_all_periods(input_data, args$periods)
  missing <- NEEDED[!vapply(NEEDED, requireNamespace, logical(1), quietly = TRUE)]
  if (length(missing)) stop("Install required packages first: ", paste(missing, collapse = ", "), call. = FALSE)
  set.seed(args$seed)
  dir.create(args$output, recursive = TRUE, showWarnings = FALSE)
  run_info <- data.frame(period = names(prepared),
                         observations = vapply(prepared, function(x) x$n, integer(1)),
                         included_symptoms = vapply(prepared, function(x) ncol(x$data), integer(1)),
                         dropped_symptoms = vapply(prepared, function(x) paste(x$dropped, collapse = ","), character(1)),
                         seed = args$seed, boots = args$boots, cores = args$cores,
                         gamma = 0.5, rule = "AND")
  utils::write.csv(run_info, file.path(args$output, "run_manifest.csv"), row.names = FALSE)
  versions <- data.frame(package = NEEDED, version = vapply(NEEDED, function(n) as.character(utils::packageVersion(n)), character(1)))
  utils::write.csv(versions, file.path(args$output, "package_versions.csv"), row.names = FALSE)
  capture.output(utils::sessionInfo(), file = file.path(args$output, "session_info.txt"))
  for (period in args$periods) run_period(prepared[[period]], period, args$output, args$boots, args$cores)
  invisible(TRUE)
}

if (sys.nframe() == 0L) main()
