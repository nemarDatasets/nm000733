# Data source

The recordings in `data/` are the plain resting-state fNIRS files from:

von Lühmann, A., Li, X., Gilmore, N., Boas, D. A., Yücel, M. A. (2020). Open access
multimodal fNIRS resting state dataset with and without synthetic hemodynamic
responses. Frontiers in Neuroscience 14, 579353.
https://doi.org/10.3389/fnins.2020.579353

## What is included

Fourteen participants (Subj33 through Subj51), one `resting.snirf` recording each, in
SNIRF (HDF5) format (68 channels, about 50 Hz, about 302 s per recording):

```
data/
  Subj33/resting.snirf
  ...
  Subj51/resting.snirf
```

## How the data are used

Each recording is used only as an empirical noise carrier: a known hemodynamic response
is injected on top of it, so the ground truth (onsets, amplitude, latency) is exact
while the noise carries real fNIRS structure (see the manuscript, Methods 2.5). The
authors' own synthetic-HRF recordings (`resting_hrf_*.snirf`) are not used and are not
included here.

## License and attribution

These files are redistributed under the dataset's original open-access terms. Please
cite von Lühmann et al. (2020) in any use, and confirm the current license at the source
(NITRC, https://www.nitrc.org/) before further redistribution.
