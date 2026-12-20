# ==============================================================================
# 02_realfnirs_detection.R
# Real-fNIRS detection study: how do detectors compare on GENUINE fNIRS noise,
# at a matched false-positive rate?
#
# WHAT THIS SCRIPT DOES (one sentence): it loads real resting-state fNIRS
# recordings, uses each real channel time series as NOISE, injects a known
# canonical HRF at "experimental" onsets (and nothing at "control" onsets) at a
# controlled latency and SNR, and compares detectors not only on raw significance
# but on SENSITIVITY AT A MATCHED 5% FALSE-POSITIVE RATE calibrated from pure-noise
# runs. This is the fair way to compare detectors whose nominal calibration differs.
#
# WHY INJECT INTO REAL NOISE: it preserves exact ground truth (we know the onsets,
# amplitude, and latency) while the noise carries real fNIRS structure
# (drift, Mayer waves ~0.1 Hz, respiration, motion, strong autocorrelation).
#
# METHODS COMPARED:
#   - canonical      : ordinary GLM, fixed canonical HRF (OLS)
#   - canonical_AR   : same, but AR-prewhitened (the standard fNIRS autocorrelation fix)
#   - informed       : canonical + temporal-derivative basis, OLS (omnibus F)
#   - informed_AR    : informed basis, AR-prewhitened
#   - FIR            : finite-impulse-response GLM (omnibus F)
#   - wavelet        : phase-restricted wavelet band-power detector (paired t)
#
# OUTPUTS (written to out_xlsx):
#   - Comparison  : per (method, latency, SNR): detect_nominal (p<.05 rate) and
#                   sensitivity_at_5pct_FPR (the fair, calibrated sensitivity)
#   - Thresholds  : per method, the empirical statistic threshold giving 5% FPR on
#                   pure noise, and the nominal Type I rate at alpha=.05
#   - SignalRuns / NullRuns : the raw per-series statistics (signal and pure-noise)
#
# DATA: place the resting recordings under  data/<Subject>/resting.snirf  (this
# bundle already contains them). Each recording is read only as a noise carrier.
#
# HOW TO RUN: set the R working directory to the Study_Materials folder (so the
# relative path "data" resolves), install the libraries below, then source this
# file. Keep QUICK = TRUE for a fast 1-subject check; set FALSE for the full
# across-subjects run used in the paper (slower: ~30-60 min with the wavelet).
# ==============================================================================
rm(list = ls())
suppressMessages({ library(hdf5r); library(biwavelet); library(fmrihrf); library(openxlsx) })
Sys.setenv(HDF5_USE_FILE_LOCKING = "FALSE")   # let HDF5 open files on synced/locked filesystems

# ---------------- CONFIG ----------------
data_root <- "data" # <Subject>/resting.snirf under this bundle; run with the working directory set to the Study_Materials folder
# Robustness: find the data folder whether R's working directory is the bundle root,
# the code/ subfolder, or the parent. Or just set an absolute path here.
if (!dir.exists(data_root)) for (cand in c("data", file.path("..","data"), file.path("Study_Materials","data"), file.path("..","Study_Materials","data"))) if (dir.exists(cand)) { data_root <- cand; break }
snirf_paths     <- list.files(data_root, pattern = "resting\\.snirf$", recursive = TRUE, full.names = TRUE)
data_grp        <- "data1"       # SNIRF data block to read (/nirs/data1/...)
QUICK           <- FALSE          # TRUE = 1 subject, 8 channels (fast). FALSE = all subjects, ~16 channels.
preprocess      <- "detrend"     # per-channel preprocessing: "none" | "detrend" (linear) | "bandpass"
bp_hz           <- c(0.01, 0.5)  # band-pass edges (Hz) if preprocess == "bandpass"
band            <- c(6, 30)      # wavelet PERIOD band (s)
phase_deg       <- 5             # phase-restriction half-window (degrees)
post_win_s      <- 24            # post-onset analysis window (s)
event_spacing_s <- 30            # experimental onset spacing (s); 2x between_cond so control sits at the midpoint
between_cond_s  <- 15            # control onset = experimental + 15 s (control at the midpoint)
edge_pad_s      <- 30            # keep events this far from the recording edges (s)
fir_bin_s       <- 2             # FIR bin width (s)
latency_grid    <- c(0, 4, 8)    # injected HRF delays to test (s)
snr_grid        <- c(0.25, 0.5, 1)  # injected SNR = sd(injected response) / sd(channel noise)
target_fpr      <- 0.05          # the common specificity at which sensitivity is compared
out_xlsx        <- "fNIRS_Analysis1_real.xlsx"

# ---------------- STAT HELPERS ----------------
# Linear (non-circular) convolution of an event train with an HRF kernel.
conv_open <- function(ev,k) stats::convolve(ev, rev(k), type="open")[1:length(ev)]
# Manual OLS with a tiny ridge fallback if X'X is singular (keeps the run from
# crashing on a degenerate design); returns coefficients, covariance V, and df.
ols_fit <- function(X,y){ XtX<-crossprod(X)
  XtXi<-tryCatch(solve(XtX), error=function(e) solve(XtX + diag(ncol(X))*(1e-8*mean(diag(XtX)))))
  b<-as.numeric(XtXi%*%crossprod(X,y)); r<-y-X%*%b; df<-length(y)-ncol(X); s2<-sum(r^2)/max(df,1)
  list(beta=b, V=s2*XtXi, df=df) }
# t-statistic for a 1-df contrast c'beta (returns NA safely on a failed fit).
t_contrast <- function(f,cv){ if(is.null(f)||any(!is.finite(f$beta))) return(list(stat=NA,p=NA))
  est<-sum(cv*f$beta); se<-sqrt(as.numeric(t(cv)%*%f$V%*%cv)); tv<-est/se
  list(stat=tv, p=2*pt(abs(tv),f$df,lower.tail=FALSE)) }
# Omnibus F-statistic for a multi-row contrast C (informed / FIR), NA-guarded.
F_contrast <- function(f,C){ if(is.null(f)||any(!is.finite(f$beta))) return(list(stat=NA,p=NA))
  Cb<-C%*%f$beta; M<-C%*%f$V%*%t(C); Mi<-tryCatch(solve(M),error=function(e)NULL); if(is.null(Mi)) return(list(stat=NA,p=NA))
  Fv<-as.numeric(t(Cb)%*%Mi%*%Cb)/nrow(C); list(stat=Fv, p=pf(Fv,nrow(C),f$df,lower.tail=FALSE)) }

# AR prewhitening: the standard correction for the heavy temporal autocorrelation
# of fNIRS. Fit the model, estimate an autoregressive model of its residuals (order
# chosen by AIC up to max_order), then filter the data and design by (1 - AR) so the
# residuals are approximately white, and refit. This makes the GLM's t/F valid.
ar_prewhiten <- function(y, X, max_order){
  b0 <- tryCatch(as.numeric(qr.solve(X, y)), error=function(e) NULL); if(is.null(b0)) return(NULL)
  r  <- as.numeric(y - X %*% b0)                                   # OLS residuals
  a  <- tryCatch(ar(r, order.max = max(1,max_order), aic = FALSE, method = "yule-walker"), error=function(e) NULL)
  phi <- if(is.null(a) || length(a$ar)==0) numeric(0) else a$ar    # estimated AR coefficients
  if(length(phi)==0) return(list(y=y, X=X))                        # nothing to whiten
  flt <- function(z) as.numeric(stats::filter(z, c(1, -phi), method="convolution", sides=1))  # apply (1 - AR)
  yw <- flt(y); Xw <- apply(X,2,flt)                               # prewhiten data and every regressor
  ok <- stats::complete.cases(cbind(yw,Xw)); list(y=yw[ok], X=Xw[ok,,drop=FALSE]) }  # drop filter-edge NAs

# Read a SNIRF recording: returns the data matrix (time x channel), the time
# vector, and the sampling rate. Orientation is auto-corrected so rows are time.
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
# Choose which channels to analyze and how many random schedule offsets per channel:
if (QUICK) { target_channels <- head(seq_len(nch), 8); n_offset <- 1 } else {
  target_channels <- unique(round(seq(1, nch, length.out = 16))); n_offset <- 2 }
ar_order_max <- 10               # FIXED AR order (~0.2 s of lags). AIC over-selects to the 1 s cap (~50) on these oversampled recordings, which adds no calibration (Table 2) yet leaks the mismatched response (see 05_ar_order_check.R and 06_ar_leakage_dissociation.R). aic=FALSE below fits this order exactly.

# ---------------- fs-DEPENDENT PIECES ----------------
t_hrf  <- seq(0, post_win_s + max(latency_grid) + 8, by = dt)      # HRF grid long enough for delayed HRFs
canon  <- HRF_SPMG1(t_hrf); canon <- canon / max(canon)            # canonical HRF, peak-normalized
basisM <- HRF_SPMG2(t_hrf)                                         # [canonical, temporal derivative]
binw   <- round(fir_bin_s * fs)
nfir   <- floor(min(post_win_s, between_cond_s) / fir_bin_s)       # cap FIR window to the inter-condition gap
                                                                   #   so exp and control FIR bins never overlap
# 0/1 event train (note +1: fNIRS recordings are 1-indexed here so t=0 maps to sample 1)
impulse_vec <- function(onsets_s, N){ v<-numeric(N); idx<-round(onsets_s*fs)+1; idx<-idx[idx>=1 & idx<=N]; v[idx]<-1; v }
fir_design  <- function(ev, nfir, binw){ on<-which(ev>0); M<-matrix(0,length(ev),nfir)
  for(k in 0:(nfir-1)) for(s in on){ i0<-s+k*binw; i1<-min(s+(k+1)*binw-1,length(ev)); if(i0<=length(ev)) M[i0:i1,k+1]<-1 }; M }
# Mean of a series over [onset, onset+win) for each onset (wavelet detector input).
mean_after_onsets <- function(series, onsets_s, win_s){ L<-round(win_s*fs)
  sapply(onsets_s, function(on){ i0<-round(on*fs)+1; if(i0+L-1<=length(series)) mean(series[i0:(i0+L-1)]) else NA_real_ }) }
# Phase-restricted wavelet band power (same detector as the simulation; max.scale=40
# is enough for a 30 s band and faster than 100).
run_wavelet_power <- function(y, tvec){ wt_res<-wt(cbind(tvec,y), dt=dt, max.scale=40, mother="morlet",
    sig.level=0.95, sig.test=0, do.sig=TRUE)
  power<-wt_res$power.corr; ph<-Arg(wt_res$wave)*180/pi
  m<-(ph>=-phase_deg)&(ph<=phase_deg)
  coi_m<-outer(wt_res$period, wt_res$coi, FUN="<="); masked<-power*m*coi_m
  bidx<-which(wt_res$period>=band[1] & wt_res$period<=band[2]); colMeans(masked[bidx,,drop=FALSE], na.rm=TRUE) }
# Per-channel preprocessing then standardize to unit SD (so injected SNR is well defined).
prep <- function(x){ x<-as.numeric(x); x[!is.finite(x)]<-mean(x[is.finite(x)])
  if (preprocess=="detrend")  x <- residuals(lm(x ~ seq_along(x)))                 # remove linear drift
  if (preprocess=="bandpass"){ requireNamespace("signal"); bf<-signal::butter(2, bp_hz/(fs/2), type="pass"); x <- as.numeric(signal::filtfilt(bf, x)) }
  as.numeric(scale(x)) }
# Build an event schedule that fits the recording: experimental onsets every
# event_spacing_s starting at edge_pad_s (+ a random offset), control onsets 15 s later.
make_sched <- function(N, offset_s){ dur<-(N-1)*dt
  e <- seq(edge_pad_s+offset_s, dur-edge_pad_s-post_win_s, by=event_spacing_s)
  c <- e + between_cond_s; c <- c[c < dur-post_win_s]; n<-min(length(e),length(c))
  if (n < 4) return(NULL); list(exp=e[1:n], ctrl=c[1:n]) }

# score_stats(): run every detector on one series y and return one row per method
# with the detection STATISTIC (higher = more evidence) and its p-value. Used for
# both the signal series and the pure-noise (null) series.
score_stats <- function(y, tvec, exp_on, ctrl_on){ N<-length(y); one<-rep(1,N); out<-list()
  rec<-function(method,stat,p) data.frame(method=method, stat=stat, p=p, stringsAsFactors=FALSE)
  # build the per-condition regressors for this schedule
  re<-conv_open(impulse_vec(exp_on,N),canon);  rc<-conv_open(impulse_vec(ctrl_on,N),canon)            # canonical
  fe1<-conv_open(impulse_vec(exp_on,N),basisM[,1]); fe2<-conv_open(impulse_vec(exp_on,N),basisM[,2])   # informed exp
  fc1<-conv_open(impulse_vec(ctrl_on,N),basisM[,1]); fc2<-conv_open(impulse_vec(ctrl_on,N),basisM[,2]) # informed ctrl
  FE<-fir_design(impulse_vec(exp_on,N),nfir,binw); FC<-fir_design(impulse_vec(ctrl_on,N),nfir,binw)    # FIR designs
  Cinf <- rbind(c(0,1,0,-1,0), c(0,0,1,0,-1))                                        # informed contrast
  Cfir <- matrix(0,nfir,1+2*nfir); for(k in 1:nfir){ Cfir[k,1+k]<-1; Cfir[k,1+nfir+k]<- -1 }  # FIR contrast
  # canonical GLM (OLS)
  d<-t_contrast(ols_fit(cbind(one,re,rc),y), c(0,1,-1)); out[["canonical"]]<-rec("canonical",d$stat,d$p)
  # canonical GLM, AR-prewhitened
  pw<-ar_prewhiten(y, cbind(one,re,rc), ar_order_max)
  d<-if(is.null(pw)) list(stat=NA,p=NA) else t_contrast(ols_fit(pw$X,pw$y), c(0,1,-1)); out[["canonical_AR"]]<-rec("canonical_AR",d$stat,d$p)
  # informed basis (OLS), omnibus F
  Fi<-F_contrast(ols_fit(cbind(one,fe1,fe2,fc1,fc2),y), Cinf); out[["informed"]]<-rec("informed",Fi$stat,Fi$p)
  # informed basis, AR-prewhitened
  pwi<-ar_prewhiten(y, cbind(one,fe1,fe2,fc1,fc2), ar_order_max)
  Fi<-if(is.null(pwi)) list(stat=NA,p=NA) else F_contrast(ols_fit(pwi$X,pwi$y), Cinf); out[["informed_AR"]]<-rec("informed_AR",Fi$stat,Fi$p)
  # FIR (OLS), omnibus F
  Ff<-F_contrast(ols_fit(cbind(one,FE,FC),y), Cfir); out[["FIR"]]<-rec("FIR",Ff$stat,Ff$p)
  # wavelet detector: paired t on post-onset band power (non-overlapping exp/ctrl windows)
  a<-run_wavelet_power(y,tvec); wwin<-min(post_win_s, between_cond_s)
  ep<-mean_after_onsets(a,exp_on,wwin); cp<-mean_after_onsets(a,ctrl_on,wwin)
  ok<-is.finite(ep)&is.finite(cp); tw<-if(sum(ok)>1) t.test(ep[ok],cp[ok],paired=TRUE) else list(statistic=NA,p.value=NA)
  out[["wavelet"]]<-rec("wavelet",unname(tw$statistic),tw$p.value)
  do.call(rbind,out) }

# ---------------- SIGNAL SWEEP: subjects x channels x offsets x latency x SNR ----------------
# For each channel we use the real series as noise, build a random-offset schedule,
# inject the canonical HRF (delayed by `lat`) at the experimental onsets, scale the
# noise to the target SNR, and score every detector.
cat("Signal sweep...\n"); sig_rows<-list(); ri<-0
for (sp in snirf_paths){ dat<-read_snirf(sp, data_grp); subj<-basename(dirname(sp))
  if (abs(dat$fs - fs) > 1e-6) next                                # skip a file with a different fs
  for (ch in target_channels){ if (ch > ncol(dat$Y)) next
    raw0 <- prep(dat$Y[,ch]); N<-length(raw0); tvec<-seq(0,by=dt,length.out=N)   # real channel = unit-SD noise
    for (off in seq_len(n_offset)){ set.seed(ch*100+off); sch<-make_sched(N, runif(1,0,event_spacing_s)); if(is.null(sch)) next
      for (lat in latency_grid){ lk<-lag_hrf(HRF_SPMG1,lag=lat); k<-lk(t_hrf); k<-k/max(k)   # canonical delayed by lat
        sig<-conv_open(impulse_vec(sch$exp,N), k); sds<-sd(sig)                              # clean injected signal
        for (snr in snr_grid){ y<-sig + raw0*(sds/snr)                                       # signal + scaled noise
          r<-score_stats(y,tvec,sch$exp,sch$ctrl); r$latency<-lat; r$snr<-snr; r$subj<-subj; ri<-ri+1; sig_rows[[ri]]<-r } } } }
  cat(sprintf("  %s\n", subj)) }
sig_df<-do.call(rbind, sig_rows)

# ---------------- NULL SWEEP: pure real noise (no injected signal) ----------------
# Same channels/schedules, but score the raw noise with no signal. The distribution
# of each method's statistic here defines its false-positive behavior.
cat("Null sweep...\n"); null_rows<-list(); ni<-0
for (sp in snirf_paths){ dat<-read_snirf(sp, data_grp); subj<-basename(dirname(sp))
  if (abs(dat$fs - fs) > 1e-6) next
  for (ch in target_channels){ if (ch > ncol(dat$Y)) next
    raw0 <- prep(dat$Y[,ch]); N<-length(raw0); tvec<-seq(0,by=dt,length.out=N)
    for (off in seq_len(n_offset)){ set.seed(9000+ch*100+off); sch<-make_sched(N, runif(1,0,event_spacing_s)); if(is.null(sch)) next
      r<-score_stats(raw0,tvec,sch$exp,sch$ctrl); ni<-ni+1; null_rows[[ni]]<-r } } }
null_df<-do.call(rbind, null_rows)

# ---------------- CALIBRATE + COMPARE ----------------
methods <- unique(sig_df$method)
# For each method: (a) the empirical one-sided threshold on its NULL statistic that
# yields exactly target_fpr (the 1 - 0.05 = 95th percentile), and (b) its nominal
# Type I rate at alpha = .05 (fraction of null runs with p < .05). as.numeric() drops
# the "95%" name quantile() attaches, so the later merge keys cleanly.
thr_tab <- data.frame(
  method          = methods,
  calib_threshold = sapply(methods, function(m) as.numeric(quantile(null_df$stat[null_df$method==m], 1-target_fpr, na.rm=TRUE))),
  typeI_nominal   = sapply(methods, function(m) mean(null_df$p[null_df$method==m] < 0.05, na.rm=TRUE)),
  stringsAsFactors = FALSE)

# Nominal detection rate (fraction of signal runs with p < .05) per cell.
det_nom <- aggregate(I(p<0.05) ~ method+latency+snr, sig_df, mean); names(det_nom)[4]<-"detect_nominal"
# Sensitivity at a MATCHED 5% FPR: a signal run counts as detected if its statistic
# exceeds that method's calibrated threshold. Joined by merge (not name lookup) for safety.
sig_df <- merge(sig_df, thr_tab[,c("method","calib_threshold")], by="method")
sig_df$hit <- as.integer(sig_df$stat > sig_df$calib_threshold)
det_matched <- aggregate(hit ~ method+latency+snr, sig_df, mean); names(det_matched)[4]<-"sensitivity_at_5pct_FPR"
# Across-subject dispersion of sensitivity (subject = unit of variation; Reviewer 2.8).
# Sensitivity is computed per subject within each cell, then summarized across the subjects.
per_subj <- aggregate(hit ~ method+latency+snr+subj, sig_df, mean)
ss <- aggregate(hit ~ method+latency+snr, per_subj, function(v) c(mean=mean(v), sd=sd(v), min=min(v), max=max(v), n=length(v)))
ss <- cbind(ss[c("method","latency","snr")], as.data.frame(ss$hit)); names(ss)[4:8] <- c("subj_mean","subj_sd","subj_min","subj_max","n_subj")

comp <- Reduce(function(a,b) merge(a,b,by=c("method","latency","snr")), list(det_nom, det_matched, ss))
comp <- comp[order(comp$method, comp$snr, comp$latency),]

write.xlsx(list(Comparison=comp, Thresholds=thr_tab, SignalRuns=sig_df, NullRuns=null_df),
           file=out_xlsx, rowNames=FALSE)
cat("\nWrote:", out_xlsx, "\n\nNominal Type I (target 0.05) and calibrated thresholds:\n"); print(thr_tab, row.names=FALSE)
cat("\nSensitivity at MATCHED 5% FPR (the fair comparison):\n")
print(comp[,c("method","latency","snr","sensitivity_at_5pct_FPR","subj_sd","subj_min","subj_max","n_subj","detect_nominal")], row.names=FALSE)
