# Optional full workflow using entirely synthetic data; never use clinical records.
# Rscript tests/synthetic_smoke.R [--boots N]
source("R_Code.R")
args <- commandArgs(trailingOnly=TRUE)
boots <- if (length(args)==2L && args[[1]]=="--boots") as.integer(args[[2]]) else 0L
stopifnot(!is.na(boots), boots >= 0L)
set.seed(124)
n <- 180L
# Correlated synthetic symptoms, no real patients/IDs or clinical data.
make_period <- function(p) {
  latent <- rbinom(n, 1, 0.5)
  symptoms <- setNames(as.data.frame(sapply(1:37,function(i) abs(latent-rbinom(n,1,0.12+0.006*i)))), SYMPTOMS)
  symptoms$period <- p
  symptoms
}
d <- rbind(make_period("T1"),make_period("T2"))
run_smoke <- function() {
tmp <- tempfile("smg-synthetic-")
dir.create(tmp)
on.exit(unlink(tmp,recursive=TRUE),add=TRUE)
input <- file.path(tmp,"synthetic.csv")
utils::write.csv(d,input,row.names=FALSE)
output <- file.path(tmp,"results")
main(c("--input",input,"--output",output,"--periods","T1,T2","--boots",as.character(boots),"--cores","1","--seed","2025"))
wanted <- c("adjacency_matrix.csv","centrality.csv","communities.csv","network.png","centrality.png","communities.png")
if(boots>0L) wanted<-c(wanted,"edge_bootstrap.csv","sample_estimates.csv","centrality_stability.txt")
for (period in c("T1","T2")) {
  for (name in wanted) stopifnot(file.exists(file.path(output,period,name)),file.info(file.path(output,period,name))$size>0)
  adj<-utils::read.csv(file.path(output,period,"adjacency_matrix.csv"),row.names=1,check.names=FALSE)
  stopifnot(nrow(adj)==37L,ncol(adj)==37L,max(abs(as.matrix(adj)-t(as.matrix(adj)))) < 1e-8)
}
manifest<-utils::read.csv(file.path(output,"run_manifest.csv"))
stopifnot(identical(as.character(manifest$period),c("T1","T2")),all(manifest$observations==n))
cat("SYNTHETIC_END_TO_END PASS\n")
}
run_smoke()
