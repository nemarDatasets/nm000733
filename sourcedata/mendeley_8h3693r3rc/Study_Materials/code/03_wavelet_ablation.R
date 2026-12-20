# ==============================================================================
# 03_wavelet_ablation.R
# Ablation study: does the PHASE RESTRICTION (and the SIGNIFICANCE MASK) actually
# contribute to the phase-restricted wavelet detector, or is the detector's
# behavior driven by band-limited wavelet power alone?
#
# WHY THIS SCRIPT EXISTS: the proposed detector applies three masks to the wavelet
# power before band-averaging: (i) a significance mask (power above the 95% level
# against a red-noise background), (ii) a phase-restriction mask (instantaneous
# phase within +/- phase_deg of zero), and (iii) a cone-of-influence (COI) mask
# (edge safety). The phase restriction is the method's namesake novelty, yet on its
# own the main analysis cannot say whether it does any work. This script isolates
# that by toggling the significance and phase masks ON/OFF in a 2x2 design while
# keeping the COI mask always on, and comparing ONLY wavelet variants (no GLMs).
#
# THE FOUR VARIANTS (all share one CWT per series; only the masking differs):
#   - wavelet_full    : significance + phase + COI   (the proposed detector)
#   - wavelet_no_phase: significance + COI           (phase restriction removed)
#   - wavelet_no_sig  : phase + COI                  (significance mask removed)
#   - wavelet_power   : COI only                     (both removed = band-limited power)
#
# EVALUATION (identical framework to 02_realfnirs_detection.R): real resting fNIRS
# is used as the noise carrier; a known canonical HRF is injected at a controlled
# latency and SNR; each variant is scored by a paired t comparing post-onset band
# power between experimental and control events. We report, per variant:
#   - typeI_nominal           : false-positive rate at alpha=.05 on signal-free noise
#                               (does removing a mask BREAK calibration?)
#   - sensitivity_at_5pct_FPR : detection at a MATCHED 5% false-positive rate
#                               (does removing a mask COST latency-robust sensitivity?)
#
# HOW TO READ THE RESULT:
#   * If wavelet_full and wavelet_no_phase have similar Type I but wavelet_no_sig /
#     wavelet_power inflate, calibration is driven by the SIGNIFICANCE mask.
#   * If wavelet_no_phase inflates Type I or loses sensitivity relative to full, the
#     PHASE restriction is doing real work (supports the title's claim).
#   * If all four variants behave the same, the phase restriction adds little and the
#     contribution should be reframed around band-limited wavelet power.
#
# RESULT OF THIS ABLATION (real fNIRS, 14 subjects): all four variants are calibrated
# (Type I 0.002-0.036, all <= nominal 0.05), so the masks are NOT the source of
# calibration; the event-wise paired design is. The PHASE restriction adds large,
# consistent sensitivity (about +0.2 at matched 5% FPR across latency and SNR) and is
# RETAINED. The SIGNIFICANCE mask reduced sensitivity (about -0.06 to -0.16) without
# aiding calibration and has been DROPPED from the adopted detector in scripts 01/02/04
# (which use phase + cone-of-influence only). This script is kept intact as the evidence.
#
# HOW TO RUN: set the R working directory to the Study_Materials folder, install the
# libraries below, then source this file. Keep QUICK = TRUE for a fast 1-subject
# check; set FALSE for the full across-subjects run.
# ==============================================================================
rm(list = ls())
suppressMessages({ library(hdf5r); library(biwavelet); library(fmrihrf); library(openxlsx) })
Sys.setenv(HDF5_USE_FILE_LOCKING = "FALSE")   # let HDF5 open files on synced/locked filesystems

# ---------------- CONFIG (kept identical to 02 so the ablation is comparable) ----------------
data_root       <-  "data"        # <Subject>/resting.snirf under this bundle; run with the working directory set to the Study_Materials folder
# Robustness: find the data folder whether R's working directory is the bundle root,
# the code/ subfolder, or the parent. Or just set an absolute path here.
if (!dir.exists(data_root)) for (cand in c("data", file.path("..","data"), file.path("Study_Materials","data"), file.path("..","Study_Materials","data"))) if (dir.exists(cand)) { data_root <- cand; break }
snirf_paths     <- list.files(data_root, pattern = "resting\\.snirf$", recursive = TRUE, full.names = TRUE)
data_grp        <- "data1"       # SNIRF data block to read (/nirs/data1/...)
QUICK           <- FALSE          # TRUE = 1 subject, 8 channels (fast). FALSE = all subjects, ~16 channels.
preprocess      <- "detrend"     # per-channel preprocessing: "none" | "detrend" (linear) | "bandpass"
bp_hz           <- c(0.01, 0.5)  # band-pass edges (Hz) if preprocess == "bandpass"
band            <- c(6, 30)      # wavelet PERIOD band (s)
phase_deg       <- 5             # phase-restriction half-window (degrees) used by the phase mask
post_win_s      <- 24            # post-onset analysis window (s)
event_spacing_s <- 30            # experimental onset spacing (s); 2x between_cond so control sits at the midpoint
between_cond_s  <- 15            # control onset = experimental + 15 s (control at the midpoint)
edge_pad_s      <- 30            # keep events this far from the recording edges (s)
latency_grid    <- c(0, 4, 8)    # injected HRF delays to test (s)
snr_grid        <- c(0.25, 0.5, 1)  # injected SNR = sd(injected response) / sd(channel noise)
target_fpr      <- 0.05          # the common specificity at which sensitivity is compared
out_xlsx        <- "Wavelet_Ablation_real.xlsx"

# The four ablation variants, defined by which masks they apply (COI is always on).
variant_names <- c("wavelet_full","wavelet_no_phase","wavelet_no_sig","wavelet_power")

# ---------------- BASIC HELPERS ----------------
# Linear (non-circular) convolution of an event train with an HRF kernel.
conv_open <- function(ev,k) stats::convolve(ev, rev(k), type="open")[1:length(ev)]

# Read a SNIRF recording: returns the data matrix (time x channel), the time vector,
# and the sampling rate. Orientation is auto-corrected so rows are time.
read_snirf <- function(path, data_grp="data1"){
  f <- H5File$new(path, mode="r"); on.exit(f$close_all())
  base <- paste0("nirs/", data_grp, "/")
  Y  <- f[[paste0(base,"dataTimeSeries")]][,]; tm <- as.numeric(f[[paste0(base,"time")]][])
  if (nrow(Y) != length(tm) && ncol(Y) == length(tm)) Y <- t(Y)   # ensure [time x channel]
  list(Y = Y, time = tm, fs = 1/median(diff(tm))) }

# ---------------- DISCOVER FILES + READ FIRST (set fs, channels) ----------------
stopifnot(length(snirf_paths) >= 1)                                # fail early if data not found
if (QUICK) snirf_paths <- snirf_paths[1]                           # fast mode: just the first subject
dat0 <- read_snirf(snirf_paths[1], data_grp); fs <- dat0$fs; dt <- 1/fs
nch <- ncol(dat0$Y)
cat(sprintf("%d file(s); first: %d samples x %d channels | fs=%.2f Hz | dur=%.1f s\n",
            length(snirf_paths), nrow(dat0$Y), nch, fs, (nrow(dat0$Y)-1)*dt))
if (QUICK) { target_channels <- head(seq_len(nch), 8); n_offset <- 1 } else {
  target_channels <- unique(round(seq(1, nch, length.out = 16))); n_offset <- 2 }

# ---------------- fs-DEPENDENT PIECES ----------------
t_hrf  <- seq(0, post_win_s + max(latency_grid) + 8, by = dt)      # HRF grid long enough for delayed HRFs
canon  <- HRF_SPMG1(t_hrf); canon <- canon / max(canon)            # canonical HRF, peak-normalized (for injection)
# 0/1 event train (note +1: fNIRS recordings are 1-indexed here so t=0 maps to sample 1)
impulse_vec <- function(onsets_s, N){ v<-numeric(N); idx<-round(onsets_s*fs)+1; idx<-idx[idx>=1 & idx<=N]; v[idx]<-1; v }
# Mean of a series over [onset, onset+win) for each onset (per-event band-power input).
mean_after_onsets <- function(series, onsets_s, win_s){ L<-round(win_s*fs)
  sapply(onsets_s, function(on){ i0<-round(on*fs)+1; if(i0+L-1<=length(series)) mean(series[i0:(i0+L-1)]) else NA_real_ }) }
# Per-channel preprocessing then standardize to unit SD (so injected SNR is well defined).
prep <- function(x){ x<-as.numeric(x); x[!is.finite(x)]<-mean(x[is.finite(x)])
  if (preprocess=="detrend")  x <- residuals(lm(x ~ seq_along(x)))                 # remove linear drift
  if (preprocess=="bandpass"){ requireNamespace("signal"); bf<-signal::butter(2, bp_hz/(fs/2), type="pass"); x <- as.numeric(signal::filtfilt(bf, x)) }
  as.numeric(scale(x)) }
# Build an event schedule that fits the recording.
make_sched <- function(N, offset_s){ dur<-(N-1)*dt
  e <- seq(edge_pad_s+offset_s, dur-edge_pad_s-post_win_s, by=event_spacing_s)
  c <- e + between_cond_s; c <- c[c < dur-post_win_s]; n<-min(length(e),length(c))
  if (n < 4) return(NULL); list(exp=e[1:n], ctrl=c[1:n]) }

# ---------------- THE ABLATION CORE: four band-power series from ONE CWT ----------------
# Compute the complex Morlet CWT once, then build the four variants by applying
# different mask combinations before band-averaging. This is the only place where
# the variants differ; everything downstream (per-event mean, paired t, calibration)
# is identical across variants, so any difference is attributable to the masks.
run_wavelet_variants <- function(y, tvec){
  wt_res <- wt(cbind(tvec,y), dt=dt, max.scale=40, mother="morlet",
               sig.level=0.95, sig.test=0, do.sig=TRUE)
  power   <- wt_res$power.corr                         # bias-corrected wavelet power
  ph      <- Arg(wt_res$wave) * 180/pi                 # instantaneous phase (degrees)
  sig_m   <- wt_res$signif > 1                         # significance mask (power/threshold ratio > 1; see NOTE)
  phase_m <- (ph >= -phase_deg) & (ph <= phase_deg)    # phase-restriction mask (near-zero phase)
  coi_m   <- outer(wt_res$period, wt_res$coi, FUN="<=")# cone-of-influence mask (edge safety; ALWAYS applied)
  bidx    <- which(wt_res$period>=band[1] & wt_res$period<=band[2])  # rows in the HRF period band
  # band-average the masked power into a single time series (masked-out cells contribute 0)
  bandavg <- function(mask) colMeans((power*mask)[bidx,,drop=FALSE], na.rm=TRUE)
  list(
    wavelet_full     = bandavg(sig_m * phase_m * coi_m),  # proposed: significance + phase + COI
    wavelet_no_phase = bandavg(sig_m *           coi_m),  # phase restriction REMOVED
    wavelet_no_sig   = bandavg(          phase_m * coi_m),# significance mask REMOVED
    wavelet_power    = bandavg(                    coi_m) # both REMOVED = band-limited power (COI only)
  )
}
# NOTE: this assumes biwavelet stores $signif as the power/threshold RATIO (so "significant"
# means > 1). If your biwavelet version stores the raw threshold instead, replace
# (wt_res$signif > 1) with (power > wt_res$signif).

# score_variants(): run all four variants on one series and return one row per variant
# with the paired-t detection statistic (experimental vs control band power) and its p.
score_variants <- function(y, tvec, exp_on, ctrl_on){
  vars <- run_wavelet_variants(y, tvec)
  wwin <- min(post_win_s, between_cond_s)              # non-overlapping post-onset window
  do.call(rbind, lapply(variant_names, function(nm){
    a  <- vars[[nm]]
    ep <- mean_after_onsets(a, exp_on,  wwin)          # per experimental event: mean band power
    cp <- mean_after_onsets(a, ctrl_on, wwin)          # per control event: mean band power
    ok <- is.finite(ep) & is.finite(cp)
    tw <- if (sum(ok) > 1) t.test(ep[ok], cp[ok], paired=TRUE) else list(statistic=NA, p.value=NA)
    data.frame(method=nm, stat=unname(tw$statistic), p=tw$p.value, stringsAsFactors=FALSE)
  }))
}

# ---------------- SIGNAL SWEEP: subjects x channels x offsets x latency x SNR ----------------
# Use each real channel as noise, inject the canonical HRF (delayed by `lat`) at the
# experimental onsets, scale the noise to the target SNR, and score every variant.
cat("Signal sweep (ablation)...\n"); sig_rows<-list(); ri<-0
for (sp in snirf_paths){ dat<-read_snirf(sp, data_grp); subj<-basename(dirname(sp))
  if (abs(dat$fs - fs) > 1e-6) next
  for (ch in target_channels){ if (ch > ncol(dat$Y)) next
    raw0 <- prep(dat$Y[,ch]); N<-length(raw0); tvec<-seq(0,by=dt,length.out=N)
    for (off in seq_len(n_offset)){ set.seed(ch*100+off); sch<-make_sched(N, runif(1,0,event_spacing_s)); if(is.null(sch)) next
      for (lat in latency_grid){ lk<-lag_hrf(HRF_SPMG1,lag=lat); k<-lk(t_hrf); k<-k/max(k)   # canonical delayed by lat
        sig<-conv_open(impulse_vec(sch$exp,N), k); sds<-sd(sig)                              # clean injected signal
        for (snr in snr_grid){ y<-sig + raw0*(sds/snr)                                       # signal + scaled noise
          r<-score_variants(y,tvec,sch$exp,sch$ctrl); r$latency<-lat; r$snr<-snr; r$subj<-subj; ri<-ri+1; sig_rows[[ri]]<-r } } } }
  cat(sprintf("  %s\n", subj)) }
sig_df<-do.call(rbind, sig_rows)

# ---------------- NULL SWEEP: pure real noise (no injected signal) ----------------
# The distribution of each variant's statistic here defines its false-positive behavior.
cat("Null sweep (ablation)...\n"); null_rows<-list(); ni<-0
for (sp in snirf_paths){ dat<-read_snirf(sp, data_grp); subj<-basename(dirname(sp))
  if (abs(dat$fs - fs) > 1e-6) next
  for (ch in target_channels){ if (ch > ncol(dat$Y)) next
    raw0 <- prep(dat$Y[,ch]); N<-length(raw0); tvec<-seq(0,by=dt,length.out=N)
    for (off in seq_len(n_offset)){ set.seed(9000+ch*100+off); sch<-make_sched(N, runif(1,0,event_spacing_s)); if(is.null(sch)) next
      r<-score_variants(raw0,tvec,sch$exp,sch$ctrl); ni<-ni+1; null_rows[[ni]]<-r } } }
null_df<-do.call(rbind, null_rows)

# ---------------- CALIBRATE + COMPARE (matched 5% FPR, per variant) ----------------
# For each variant: (a) the empirical one-sided threshold on its NULL statistic that
# yields target_fpr (the 95th percentile), and (b) its nominal Type I rate at alpha=.05.
thr_tab <- data.frame(
  method          = variant_names,
  calib_threshold = sapply(variant_names, function(m) as.numeric(quantile(null_df$stat[null_df$method==m], 1-target_fpr, na.rm=TRUE))),
  typeI_nominal   = sapply(variant_names, function(m) mean(null_df$p[null_df$method==m] < 0.05, na.rm=TRUE)),
  stringsAsFactors = FALSE)

# Nominal detection rate (fraction of signal runs with p < .05) per cell.
det_nom <- aggregate(I(p<0.05) ~ method+latency+snr, sig_df, mean); names(det_nom)[4]<-"detect_nominal"
# Sensitivity at a MATCHED 5% FPR: a signal run counts as detected if its statistic
# exceeds that variant's calibrated threshold.
sig_df <- merge(sig_df, thr_tab[,c("method","calib_threshold")], by="method")
sig_df$hit <- as.integer(sig_df$stat > sig_df$calib_threshold)
det_matched <- aggregate(hit ~ method+latency+snr, sig_df, mean); names(det_matched)[4]<-"sensitivity_at_5pct_FPR"
# Across-subject dispersion of sensitivity (subject = unit of variation; Reviewer 2.8).
per_subj <- aggregate(hit ~ method+latency+snr+subj, sig_df, mean)
ss <- aggregate(hit ~ method+latency+snr, per_subj, function(v) c(mean=mean(v), sd=sd(v), min=min(v), max=max(v), n=length(v)))
ss <- cbind(ss[c("method","latency","snr")], as.data.frame(ss$hit)); names(ss)[4:8] <- c("subj_mean","subj_sd","subj_min","subj_max","n_subj")

comp <- Reduce(function(a,b) merge(a,b,by=c("method","latency","snr")), list(det_nom, det_matched, ss))
# order variants in a fixed, interpretable sequence
comp$method <- factor(comp$method, levels=variant_names)
comp <- comp[order(comp$method, comp$snr, comp$latency),]; comp$method <- as.character(comp$method)

write.xlsx(list(Comparison=comp, Thresholds=thr_tab, SignalRuns=sig_df, NullRuns=null_df),
           file=out_xlsx, rowNames=FALSE)
cat("\nWrote:", out_xlsx, "\n\nType I (target 0.05) per variant -- does removing a mask break calibration?\n")
print(thr_tab, row.names=FALSE)
cat("\nSensitivity at MATCHED 5% FPR per variant -- does removing a mask cost sensitivity?\n")
print(comp[,c("method","latency","snr","sensitivity_at_5pct_FPR","subj_sd","subj_min","subj_max","n_subj")], row.names=FALSE)
