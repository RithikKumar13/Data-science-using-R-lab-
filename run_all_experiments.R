# Run each experiment in a separate R process and keep outputs beside its program.
args <- commandArgs(trailingOnly = FALSE)
script_arg <- grep("^--file=", args, value = TRUE)
root <- if (length(script_arg)) dirname(normalizePath(sub("^--file=", "", script_arg[1]))) else getwd()
out_root <- file.path(root, "Experiments_01_to_16")
dir.create(out_root, showWarnings = FALSE)
spec <- data.frame(
  number = c(1:5, 13:16),
  name = c("Data_Science_Process", "Data_Collection_and_Preparation", "Exploratory_Data_Analysis", "Graphical_Presentation", "Simple_Linear_Regression", "MapReduce", "Hadoop_Streaming", "Matrix_Multiplication", "Relational_Algebra"),
  source = c(sprintf("Experiment_%02d.R", 1:5), "Experiment_13_MapReduce.R", "Experiment_14_Hadoop_Streaming.R", "Experiment_15_Matrix_Multiplication.R", "Experiment_16_Relational_Algebra.R")
)
rscript <- file.path(R.home("bin"), "Rscript.exe")
rows <- list()
for (i in 1:16) {
  s <- spec[spec$number == i, ]
  if (!nrow(s)) {
    rows[[i]] <- data.frame(number=i, experiment="Requirements not supplied", status="SKIPPED", exit_code=NA_integer_, folder="")
    next
  }
  folder <- file.path(out_root, sprintf("Experiment_%02d_%s", i, s$name))
  dir.create(folder, showWarnings=FALSE)
  program <- file.path(folder, "program.R")
  code <- readLines(file.path(root, s$source), warn=FALSE)
  # The supplied streaming exercise uses its own private working directory.
  # Avoid recursive deletion on reruns; existing generated files are overwritten.
  if (i == 14) code <- sub("unlink(job_dir, recursive = TRUE); dir.create(job_dir, recursive = TRUE)", "dir.create(job_dir, recursive = TRUE, showWarnings = FALSE)", code, fixed=TRUE)
  preamble <- c("# Outputs are saved beside this standalone program.",
    "local({", "  a <- commandArgs(trailingOnly = FALSE)",
    "  f <- grep('^--file=', a, value = TRUE)",
    "  p <- if (length(f)) sub('^--file=', '', f[1]) else tryCatch(sys.frame(1)$ofile, error=function(e) NULL)",
    "  if (!is.null(p)) setwd(dirname(normalizePath(p)))", "})")
  if (i >= 13) preamble <- c(preamble, "options(device = function(...) png('plot_%03d.png', width=1800, height=900, res=140))")
  writeLines(c(preamble, code, "while (dev.cur() > 1L) invisible(dev.off())"), program)
  cat(sprintf("Running experiment %02d: %s\n", i, s$name)); flush.console()
  status <- system2(rscript, c("--vanilla", shQuote(program)), stdout=file.path(folder,"output.txt"), stderr=file.path(folder,"run_log.txt"))
  rows[[i]] <- data.frame(number=i, experiment=s$name, status=if(status==0) "SUCCESS" else "FAILED", exit_code=status, folder=basename(folder))
}
manifest <- do.call(rbind, rows)
write.csv(manifest, file.path(out_root,"run_summary.csv"), row.names=FALSE)
writeLines(c("Experiments 01 to 16", "", "Each available experiment has program.R, output.txt, run_log.txt and generated data/PNG plots.", "Run again with: Rscript --vanilla run_all_experiments.R", "", "Experiments 06 to 12 skipped as requested: programs not supplied.", "Experiment 14 executes a local Hadoop Streaming simulation; it does not run a Hadoop cluster.", "", capture.output(print(manifest, row.names=FALSE))), file.path(out_root,"README.txt"))
print(manifest, row.names=FALSE)
if(any(manifest$status=="FAILED")) quit(status=1)

