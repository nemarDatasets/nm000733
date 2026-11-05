# Review packet: mendeley_8h3693r3rc

- cid: mendeley:8h3693r3rc | family: snirf | census format: snirf | device: unknown | licence: CC-BY-4.0 | census hours 0.66 | census participants 8
- BIDS tree: /voyager/ceph/groups/sdp190/bpinto/fnirs-bids-20261104/work/mendeley_8h3693r3rc/bids
- converter snapshot: /voyager/ceph/groups/sdp190/bpinto/fnirs-bids-20261104/code/911207ec88/scripts/fnirs_bids (commit 911207ec88)
- dataset config: /voyager/ceph/groups/sdp190/bpinto/fnirs-bids-20261104/code/911207ec88/scripts/fnirs_bids/configs/mendeley_8h3693r3rc.json

## Gate report
```json
{
 "id": "mendeley_8h3693r3rc",
 "validator": {
  "rc": 0,
  "errors": 0,
  "warnings": 407,
  "codes": {
   "warning:SIDECAR_KEY_RECOMMENDED": 280,
   "warning:JSON_KEY_RECOMMENDED": 127
  },
  "schema": "1.2.7",
  "validator": null
 },
 "roundtrip": {
  "n": 14,
  "ok": 14,
  "data_exact": 14,
  "n_times_ok": 14,
  "time_equal": 14,
  "mne_ok": 14
 },
 "events": {
  "expected": 0,
  "tsv": 0,
  "src_stim_rows": 0,
  "duplicate_rows": 0,
  "placeholder_rows": 0,
  "from_source_events_tsv": 0
 },
 "warnings": [],
 "privacy": {
  "n_files": 75,
  "findings": 0,
  "kinds": {},
  "tokens_checked": 0
 },
 "files": 75,
 "bytes": 163378639,
 "subjects": 14,
 "hours": 1.173,
 "verdict": "GATE_OK",
 "reasons": []
}
```
## Conversion report summary
- selected format snirf; formats seen {'snirf': 8, 'duplicates_by_fingerprint': 0, 'added_from_listing': 6, 'listing_copies': 0}; selected 14; ok 14; fail 0; subjects 14 (census measured 8); hours 1.173; subject rules {'auto:census': 14}
- errors: 0
- first and last recordings (of 14):
  - {"bids": "sub-33/nirs/sub-33_task-rest_nirs.snirf", "n_times_src": 15100, "n_times_out": 15100, "n_ch_src": 68, "data_exact": true, "time_equal": true, "events_src": 0, "events_tsv": 0, "events_from": "snirf_stim", "fs": 50.0, "duration_s": 302.0, "pos_dim": 2, "mne_ok": true, "edits": {"subject_id": 1, "date": 1, "dropped_tags": 2, "kept_tags": 4, "extra_nirs_blocks": 0, "renamed_block": 0}, "notes": [], "types": {"NIRSCWAMPLITUDE": 68}}
  - {"bids": "sub-34/nirs/sub-34_task-rest_nirs.snirf", "n_times_src": 12850, "n_times_out": 12850, "n_ch_src": 68, "data_exact": true, "time_equal": true, "events_src": 0, "events_tsv": 0, "events_from": "snirf_stim", "fs": 50.0, "duration_s": 257.0, "pos_dim": 2, "mne_ok": true, "edits": {"subject_id": 1, "date": 1, "dropped_tags": 2, "kept_tags": 4, "extra_nirs_blocks": 0, "renamed_block": 0}, "notes": [], "types": {"NIRSCWAMPLITUDE": 68}}
  - {"bids": "sub-36/nirs/sub-36_task-rest_nirs.snirf", "n_times_src": 15400, "n_times_out": 15400, "n_ch_src": 68, "data_exact": true, "time_equal": true, "events_src": 0, "events_tsv": 0, "events_from": "snirf_stim", "fs": 50.0, "duration_s": 308.0, "pos_dim": 2, "mne_ok": true, "edits": {"subject_id": 1, "date": 1, "dropped_tags": 2, "kept_tags": 4, "extra_nirs_blocks": 0, "renamed_block": 0}, "notes": [], "types": {"NIRSCWAMPLITUDE": 68}}
  - {"bids": "sub-49/nirs/sub-49_task-rest_nirs.snirf", "n_times_src": 15350, "n_times_out": 15350, "n_ch_src": 68, "data_exact": true, "time_equal": true, "events_src": 0, "events_tsv": 0, "events_from": "snirf_stim", "fs": 50.0, "duration_s": 307.0, "pos_dim": 2, "mne_ok": true, "edits": {"subject_id": 1, "date": 1, "dropped_tags": 2, "kept_tags": 4, "extra_nirs_blocks": 0, "renamed_block": 0}, "notes": [], "types": {"NIRSCWAMPLITUDE": 68}}
  - {"bids": "sub-51/nirs/sub-51_task-rest_nirs.snirf", "n_times_src": 15350, "n_times_out": 15350, "n_ch_src": 68, "data_exact": true, "time_equal": true, "events_src": 0, "events_tsv": 0, "events_from": "snirf_stim", "fs": 50.0, "duration_s": 307.0, "pos_dim": 2, "mne_ok": true, "edits": {"subject_id": 1, "date": 1, "dropped_tags": 2, "kept_tags": 4, "extra_nirs_blocks": 0, "renamed_block": 0}, "notes": [], "types": {"NIRSCWAMPLITUDE": 68}}
- aggregates over recordings: {'data_exact': 14, 'time_equal': 14, 'mne_ok': 14, 'optodes_differ_from_first_run': 0, 'pos_dim_2': 14, 'events_from_snirf_stim': 14}

## Tree (top level + first subject; tree total 75 files)
- README
- code
- dataset_description.json
- participants.json
- participants.tsv
- sub-33
- sub-34
- sub-36
- sub-37
- sub-38
- sub-39
- sub-40
- sub-41
- sub-43
- sub-44
- sub-46
- sub-47
- sub-49
- sub-51
- sub-33/nirs/sub-33_task-rest_nirs.snirf
- sub-33/nirs/sub-33_task-rest_channels.tsv
- sub-33/nirs/sub-33_optodes.tsv
- sub-33/nirs/sub-33_task-rest_nirs.json
- sub-33/nirs/sub-33_coordsystem.json

## dataset_description.json
```
{
  "Name": "Resting-state fNIRS recordings (von Lühmann et al. 2020), as redistributed with 'Phase-restricted wavelet detection of event-related fNIRS responses'",
  "BIDSVersion": "1.10.0",
  "DatasetType": "raw",
  "License": "CC-BY-4.0",
  "Authors": [
    "von Lühmann, Alexander",
    "Li, Xinge",
    "Gilmore, Natalie",
    "Boas, David A.",
    "Yücel, Meryem A.",
    "Sobeh, Aial"
  ],
  "ReferencesAndLinks": [
    "https://doi.org/10.17632/8h3693r3rc",
    "https://data.mendeley.com/datasets/8h3693r3rc",
    "https://doi.org/10.3389/fnins.2020.579353"
  ],
  "GeneratedBy": [
    {
      "Name": "fnirs_bids converter (ieeg-discovery-agent, scripts/fnirs_bids)",
      "Version": "911207ec88",
      "CodeURL": "https://github.com/bruAristimunha/ieeg-discovery-agent/tree/fnirs-bids/scripts/fnirs_bids",
      "Description": "Conversion of the public release to BIDS-NIRS for a private NEMAR copy"
    }
  ],
  "SourceDatasets": [
    {
      "DOI": "doi:10.17632/8h3693r3rc",
      "URL": "https://data.mendeley.com/datasets/8h3693r3rc"
    }
  ],
  "HowToAcknowledge": "Please cite the original data release and the associated paper (doi:10.3389/fnins.2020.579353)."
}

```
## participants.tsv
```
participant_id
sub-33
sub-34
sub-36
sub-37
sub-38
sub-39
sub-40
sub-41
sub-43
sub-44
sub-46
sub-47
sub-49
sub-51

```
## participants.json
```
{
  "participant_id": {
    "Description": "BIDS subject label (source code kept when it is a plain code; otherwise replaced by p### to avoid identifying names)"
  }
}

```
## README
```
# Resting-state fNIRS recordings (von Lühmann et al. 2020), as redistributed with 'Phase-restricted wavelet detection of event-related fNIRS responses'

Private NEMAR copy of a public fNIRS data release, converted to BIDS-NIRS (BIDS 1.10, SNIRF). It is not for publication by this deposit; please obtain and cite the original release.

## Original description (repository metadata, shortened)

Code and data to reproduce the analyses in "Phase-restricted wavelet detection of event-related fNIRS responses: calibrated and latency-robust detection under physiological noise." The bundle contains three fully commented R scripts and the fourteen resting-state fNIRS recordings used in the paper. [...]

## Source

- Repository: mendeley (mendeley:8h3693r3rc)
- Dataset DOI: https://doi.org/10.17632/8h3693r3rc
- URL: https://data.mendeley.com/datasets/8h3693r3rc
- Authors (from the source dataset description; the repository account list differs): von Lühmann, Alexander; Li, Xinge; Gilmore, Natalie; Boas, David A.; Yücel, Meryem A.; Sobeh, Aial
- Publication year: 2026
- Licence stated by the source: CC-BY-4.0 (https://creativecommons.org/licenses/by/4.0/legalcode)
- Associated paper: doi:10.3389/fnins.2020.579353 [dataset config (reviewed)]

## Contents of this copy

- Recordings converted: 14 of 14 selected (snirf files in the release); subjects: 14; total duration: 1.173 h.
- fNIRS recording files found by the census, by format: {'snirf': 8, 'added_from_listing': 6}. Only the snirf files were converted.
- 6 snirf files missing from the census inventory (same name and size as another file but different content) were found in the archive listing and converted.
- Other files in the release, not converted (file type: count, from the census inventory): {'r': 7, 'xlsx': 6, 'ds_store': 5, 'png': 3, 'rhistory': 1}. They stay available from the source repository.
- The release's R analysis scripts (code/), result tables (Result Tables/*.xlsx), figures (Figures/*.png), README.md / DATA_SOURCE.md and macOS metadata files are not included. The upstream synthetic-HRF recordings (resting_hrf_*.snirf) are not part of this release.
- Tasks (BIDS task labels): rest.
- Wavelengths (census, nm): 690; 830.
- Signal type (census): raw CW intensity (SNIRF dataType 1).
- BIDS channel types in the converted files (channel count over all runs): {'NIRSCWAMPLITUDE': 952}. channels.tsv units are n/a unless the SNIRF file states a dataUnit.

## Participants

- participants.tsv lists the 14 converted subjects. No per-subject demographic table was found in the release, so only participant_id is given.

## Conversion

- SNIRF files were copied object by object (signals, time, probe, stimuli and auxiliary groups unchanged). Only /nirs/metaDataTags was rewritten: SubjectID set to the BIDS label, MeasurementDate reduced to year-month-01 (or set to unknown when the tag held no date), and tags outside a technical allow-list (units, manufacturer, model, software version, measurement time of day) dropped.
- Subject labels: plain source codes are kept; other source codes (names, initials, dates in folder names) are replaced by p###. The source-file -> BIDS mapping is kept by the depositor and not included.
- No signal was filtered, resampled, cropped or rescaled. The conversion was checked by re-reading every output SNIRF and comparing samples, time vector and channel list with the source file (all equal), and by counting events independently in the source.
- 14 of 14 converted files open with mne.io.read_raw_snirf (MNE-Python).
- Original files are not included under sourcedata/ in this copy (they keep acquisition dates and source folder names that this copy removes); they remain available from the source repository.

## Optode positions

- The source files store a flat 2-D probe layout (z = 0 or 2-D arrays only). optodes.tsv gives x, y of that layout with z n/a; these are layout coordinates, not anatomical positions.
- Census position class: (c) 2D layout only.

## Events

- 0 events over all runs, one events.tsv per run with events; trial_type is the stimulus name in the source file.
- The fNIRS files of this release carry no event markers. Resting-state recordings without events. Each SNIRF has one empty stim group named '1', kept as in the source; there are no events.tsv files.
- Condition labels found by the census: 1.

## Known gaps

- Provenance: the release redistributes resting-state files of the open dataset by von Lühmann et al. (2020, doi:10.3389/fnins.2020.579353, NITRC); its DATA_SOURCE.md states they are redistributed under that dataset's original terms. Please cite the original dataset..
- The release holds 14 recordings (Subj33-Subj51); recordings of Subj39, Subj40, Subj41, Subj43, Subj46 and Subj49 are not yet converted in this copy (remove this line once all 14 are converted)..
- Each SNIRF carries 8 unnamed auxiliary channels (aux1-aux8), copied unchanged; their content is not described in the release..


```
## sample sub-33/nirs/sub-33_task-rest_nirs.json
```
{
  "TaskName": "rest",
  "SamplingFrequency": 50.0,
  "NIRSChannelCount": 68,
  "NIRSSourceOptodeCount": 8,
  "NIRSDetectorOptodeCount": 20,
  "RecordingDuration": 302.0,
  "RecordingType": "continuous"
}

```
## sample sub-33/nirs/sub-33_task-rest_channels.tsv
```
name	type	source	detector	wavelength_nominal	units	status
S1_D1 690	NIRSCWAMPLITUDE	S1	D1	690.0	n/a	good
S1_D5 690	NIRSCWAMPLITUDE	S1	D5	690.0	n/a	good
S1_D6 690	NIRSCWAMPLITUDE	S1	D6	690.0	n/a	good
S2_D2 690	NIRSCWAMPLITUDE	S2	D2	690.0	n/a	good
S2_D6 690	NIRSCWAMPLITUDE	S2	D6	690.0	n/a	good
S2_D7 690	NIRSCWAMPLITUDE	S2	D7	690.0	n/a	good
S3_D3 690	NIRSCWAMPLITUDE	S3	D3	690.0	n/a	good
S3_D7 690	NIRSCWAMPLITUDE	S3	D7	690.0	n/a	good
S3_D8 690	NIRSCWAMPLITUDE	S3	D8	690.0	n/a	good
S4_D4 690	NIRSCWAMPLITUDE	S4	D4	690.0	n/a	good
S4_D5 690	NIRSCWAMPLITUDE	S4	D5	690.0	n/a	good
S4_D10 690	NIRSCWAMPLITUDE	S4	D10	690.0	n/a	good
S4_D15 690	NIRSCWAMPLITUDE	S4	D15	690.0	n/a	good
S4_D16 690	NIRSCWAMPLITUDE	S4	D16	690.0	n/a	good
S5_D5 690	NIRSCWAMPLITUDE	S5	D5	690.0	n/a	good
S5_D6 690	NIRSCWAMPLITUDE	S5	D6	690.0	n/a	good
S5_D11 690	NIRSCWAMPLITUDE	S5	D11	690.0	n/a	good
S5_D16 690	NIRSCWAMPLITUDE	S5	D16	690.0	n/a	good
S5_D17 690	NIRSCWAMPLITUDE	S5	D17	690.0	n/a	good
S6_D6 690	NIRSCWAMPLITUDE	S6	D6	690.0	n/a	good
S6_D7 690	NIRSCWAMPLITUDE	S6	D7	690.0	n/a	good
S6_D12 690	NIRSCWAMPLITUDE	S6	D12	690.0	n/a	good
S6_D17 690	NIRSCWAMPLITUDE	S6	D17	690.0	n/a	good
S6_D18 690	NIRSCWAMPLITUDE	S6	D18	690.0	n/a	good
S7_D7 690	NIRSCWAMPLITUDE	S7	D7	690.0	n/a	good
S7_D8 690	NIRSCWAMPLITUDE	S7	D8	690.0	n/a	good
S7_D13 690	NIRSCWAMPLITUDE	S7	D13	690.0	n/a	good
S7_D18 690	NIRSCWAMPLITUDE	S7	D18	690.0	n/a	good
S7_D19 690	NIRSCWAMPLITUDE	S7	D19	690.0	n/a	good
S8_D8 690	NIRSCWAMPLITUDE	S8	D8	690.0	n/a	good
S8_D9 69
```
## sample sub-33/nirs/sub-33_task-rest_events.tsv
```

```
## sample sub-33/nirs/sub-33_optodes.tsv
```
name	type	x	y	z	template_x	template_y	template_z
S1	source	30.0	-26.0	n/a	n/a	n/a	n/a
S2	source	55.0	-28.3	n/a	n/a	n/a	n/a
S3	source	80.0	-26.0	n/a	n/a	n/a	n/a
S4	source	0.0	26.0	n/a	n/a	n/a	n/a
S5	source	30.0	26.0	n/a	n/a	n/a	n/a
S6	source	55.0	28.3	n/a	n/a	n/a	n/a
S7	source	80.0	26.0	n/a	n/a	n/a	n/a
S8	source	110.0	26.0	n/a	n/a	n/a	n/a
D1	detector	30.0	-18.0	n/a	n/a	n/a	n/a
D2	detector	55.0	-20.3	n/a	n/a	n/a	n/a
D3	detector	80.0	-18.0	n/a	n/a	n/a	n/a
D4	detector	-15.0	0.0	n/a	n/a	n/a	n/a
D5	detector	15.0	0.0	n/a	n/a	n/a	n/a
D6	detector	45.0	0.0	n/a	n/a	n/a	n/a
D7	detector	65.0	0.0	n/a	n/a	n/a	n/a
D8	detector	95.0	0.0	n/a	n/a	n/a	n/a
D9	detector	125.0	0.0	n/a	n/a	n/a	n/a
D10	detector	0.0	34.0	n/a	n/a	n/a	n/a
D11	detector	30.0	34.0	n/a	n/a	n/a	n/a
D12	detector	55.0	36.3	n/a	n/a	n/a	n/a
D13	detector	80.0	34.0	n/a	n/a	n/a	n/a
D14	detector	110.0	34.0	n/a	n/a	n/a	n/a
D15	detector	-15.0	52.0	n/a	n/a	n/a	n/a
D16	detector	15.0	52.0	n/a	n/a	n/a	n/a
D17	detector	40.0	54.3	n/a	n/a	n/a	n/a
D18	detector	70.0	54.3	n/a	n/a	n/a	n/a
D19	detector	95.0	52.0	n/a	n/a	n/a	n/a
D20	detector	125.0	52.0	n/a	n/a	n/a	n/a

```
## sample sub-33/nirs/sub-33_coordsystem.json
```
{
  "NIRSCoordinateSystem": "Other",
  "NIRSCoordinateUnits": "n/a",
  "NIRSCoordinateSystemDescription": "Only a flat 2-D probe layout (x, y; z absent or 0) is stored in the source file; z is n/a. These are layout coordinates, not anatomical positions, so no unit is given."
}

```
