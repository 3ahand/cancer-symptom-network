# Base-R test suite: no clinical data and no external package installation needed.
source("R_Code.R")
passed <- 0L
check <- function(name, expect) {
  stopifnot(isTRUE(expect))
  passed <<- passed + 1L
  cat("PASS:", name, "\n")
}
fails <- function(expr, pattern) {
  error <- tryCatch({force(expr); NULL}, error = function(e) conditionMessage(e))
  !is.null(error) && grepl(pattern, error, fixed = TRUE)
}
set.seed(2025)
d <- setNames(as.data.frame(matrix(sample(0:1, 200 * 37, replace = TRUE), 200, 37)), SYMPTOMS)
d$period <- rep(c("T1", "T2"), each = 100)
d$numeric_patient_metadata <- sample(0:1, 200, replace = TRUE)
a <- prepare_all_periods(d, c("T1", "T2"))
check("separate periods", nrow(a$T1$data) == 100L && nrow(a$T2$data) == 100L)
check("exact symptoms only", identical(names(a$T1$data), SYMPTOMS))
check("period row isolation", identical(a$T1$data$S1, d$S1[1:100]) && identical(a$T2$data$S1, d$S1[101:200]))
one <- d[1:100, SYMPTOMS]
check("single pre-filtered period accepted", nrow(prepare_all_periods(one, "T1")$T1$data) == 100L)
check("reject multiple periods without labels", fails(prepare_all_periods(one, c("T1", "T2")), "Multiple periods require"))
check("reject unsupported period", fails(prepare_all_periods(d, "T7"), "unique values"))
check("reject duplicate period", fails(prepare_all_periods(d, c("T1","T1")), "unique values"))
check("reject absent requested period", fails(prepare_all_periods(d, "T6"), "fewer than two observations"))
check("reject missing symptom column", fails(prepare_all_periods(d[,setdiff(names(d),"S37")], "T1"), "Missing required symptom"))
bad <- d; bad$S2[1] <- 2
check("reject non-binary symptoms", fails(prepare_all_periods(bad, "T1"), "finite 0/1"))
bad <- d; bad$S3[1] <- NA
check("reject missing symptom values", fails(prepare_all_periods(bad, "T1"), "Missing symptom values"))
bad <- d; bad$period[1] <- "T7"
check("reject invalid period label", fails(prepare_all_periods(bad, "T1"), "period must contain"))
bad <- d; bad$period[1] <- NA
check("reject missing period label", fails(prepare_all_periods(bad, "T1"), "period must contain"))
bad <- d; names(bad)[2] <- names(bad)[1]
check("reject duplicate column", fails(prepare_all_periods(bad, "T1"), "unique column names"))
bad <- d; bad$S4 <- as.character(bad$S4)
check("reject non-numeric symptom values", fails(prepare_all_periods(bad, "T1"), "numeric binary"))
bad <- d; bad$S5 <- 0
a <- suppressWarnings(prepare_all_periods(bad, "T1"))
check("constant symptom explicitly reported", identical(a$T1$dropped, "S5") && !"S5" %in% names(a$T1$data))
check("invalid fractional cores rejected", fails(parse_args(c("--input","example.csv","--cores","1.5")), "integer"))
check("zero bootstrap accepted for smoke", parse_args(c("--input","example.csv","--boots","0"))$boots == 0L)
check("seed recorded", parse_args(c("--input","example.csv","--seed","42"))$seed == 42L)
cat("TOTAL:", passed, "PASS\n")
