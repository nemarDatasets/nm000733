# Study materials: phase-restricted wavelet detection for event-related fNIRS

Self-contained code and data to reproduce the analyses in the study: a
simulation, a real-fNIRS detection comparison, and a phase-restriction ablation.

## Contents

```
Study_Materials/
  README.md                       this file
  DATA_SOURCE.md                  origin, citation, and license of the bundled data
  code/
    01_simulation_latency_snr.R   simulation: detector comparison vs latency and SNR
    02_realfnirs_detection.R      real fNIRS: matched-FPR detector comparison
    03_wavelet_ablation.R         real fNIRS: does the phase restriction do the work?
  data/
    Subj*/resting.snirf           real resting-state fNIRS recordings (noise carriers)
```

## What each script does

**`01_simulation_latency_snr.R`** generates a single-channel time series (a known
canonical HRF at experimental onsets, embedded in drift + 1/f + AR(1) noise), sweeps
hemodynamic latency (0-10 s) and SNR, and over many Monte Carlo repetitions measures,
for each detector, the recovered amplitude and the false-positive rate. Detectors:
canonical GLM, informed basis (canonical + temporal derivative), FIR, and the
phase-restricted wavelet detector. The reported simulation outcomes are the
amplitude-recovery error (versus the true peak of 1) and the Type I rate on pure
noise; a nominal detection rate is also written, but because the uncorrected GLMs are
not calibrated on this autocorrelated noise it is not used as a cross-method
sensitivity measure (the fair sensitivity comparison is made on real data in `02`).
Outputs `01_Method_Comparison_LatencySNR.xlsx` and `Method_Comparison_plots.pdf`.

**`02_realfnirs_detection.R`** loads the recordings in `data/`, uses each channel as
noise, injects a known HRF at experimental onsets at a controlled latency and SNR, and
compares detectors at a **matched 5% false-positive rate** (each method's threshold is
calibrated from pure-noise runs, so sensitivity is compared at a common specificity).
Detectors: canonical GLM (OLS and AR-prewhitened), informed basis (OLS and AR), FIR,
and the wavelet detector. Outputs `fNIRS_Analysis1_real.xlsx`.

**`03_wavelet_ablation.R`** isolates the contribution of the phase restriction. Using
the same real-fNIRS framework as `02`, it compares the adopted detector (phase
restriction + cone of influence) against an otherwise identical variant with the phase
mask removed (cone of influence only), computed from the same wavelet transform so that
nothing else differs. For completeness it also toggles a significance mask in a 2x2
design. Variants are reported by their Type I rate and their sensitivity at a matched
5% FPR. Outputs `Wavelet_Ablation_real.xlsx`.

The detector compared in `01` and `02` uses two masks only: the phase restriction
(instantaneous phase within +/-5 degrees of zero) and the cone of influence. Power
surviving both is averaged over a 6 to 30 s period band and contrasted between
experimental and control events by a paired t-test. A significance mask, evaluated in
the ablation, did not aid calibration and reduced sensitivity, so it is not part of the
adopted detector.

## How to run

1. Install R (>= 4.0) and the packages: `biwavelet`, `fmrihrf`, `openxlsx`, plus
   `hdf5r` for scripts `02` and `03` (and optionally `signal` if you set
   `preprocess = "bandpass"`). `fmrihrf` is from https://bbuchsbaum.github.io/fmrihrf/ .
2. Set R's working directory to this `Study_Materials` folder (the scripts also locate
   `data/` automatically if you run them from `code/`).
3. Source a script, e.g. `source("code/01_simulation_latency_snr.R")`.

Each script has a speed flag near the top (`QUICK_TEST` in `01`, `QUICK` in `02` and
`03`). It ships set to `FALSE`, which reproduces the full published numbers (the
real-fNIRS runs take roughly 30-60 minutes because of the wavelet transform and the AR
fits across all subjects and channels). Set it to `TRUE` for a fast subset run that
finishes in minutes to confirm everything works. All random draws are seeded, so the
reported numbers reproduce exactly.

## Reading the results

- Compare detectors on **amplitude error** and **false-positive rate** (simulation) and
  on **sensitivity at a matched 5% FPR** (real data), not on raw t/F magnitudes: t (1
  df) and F (multi-df) are not comparable across methods, and a single run's
  significance near the latency cancellation point is unstable.
- The headline real-data quantity is `sensitivity_at_5pct_FPR` in the `Comparison`
  sheet, read together with `typeI_nominal` in the `Thresholds` sheet.
- In `03`, the headline is the sensitivity gap between the phase-restricted detector and
  the no-phase variant at the same matched 5% FPR.

## Design notes

- **Period band 6 to 30 s** in every script: broad enough to span the evoked fNIRS
  response, short enough to remain resolvable in brief recordings.
- **Non-overlapping conditions.** In the simulation, experimental events are spaced 60 s
  and each control event is placed 30 s after its experimental event; in the real data,
  events are spaced 30 s with the control 15 s later. In both, the post-onset
  experimental and control windows do not overlap, which is what makes the event-wise
  paired contrast valid.

## Notes / caveats

- In `02` and `03`, the recordings are used only as a noise carrier; the response is
  injected, so ground truth (onsets, amplitude, latency) is exact. The dataset's own
  synthetic-HRF recordings (`resting_hrf_*.snirf`) are not used.
- The adopted detector (`01`, `02`) does not use the `biwavelet` significance field at
  all; it relies on the phase and cone-of-influence masks only. The significance mask
  appears only in the ablation (`03`), where `biwavelet` stores `$signif` as the
  power-to-threshold ratio (significant where `> 1`), a convention confirmed against the
  package source for the version used here.
- See `DATA_SOURCE.md` for the dataset's origin, citation, and license before
  redistributing this bundle publicly.
