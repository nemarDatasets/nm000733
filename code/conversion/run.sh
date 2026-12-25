#!/usr/bin/env bash
# Re-run the BIDS conversion of mendeley_8h3693r3rc from a download of the source release (converter commit 911207ec88).
# usage: bash code/conversion/run.sh <dir holding the downloaded source release> <new output dir> [work dir]
# Needs python 3.12 with code/conversion/requirements.txt. The converter reads the census record of the release
# (code/conversion/inputs/); reproduce.py points it at the downloaded release
# (<WORK_DIR> Archives are staged (extracted) into the work dir. Output is a new BIDS tree; compare with this one.
set -euo pipefail
SRC=$(cd "$1" && pwd); OUT=$2; WORK=${3:-$(mktemp -d)}
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE/scripts"
python "$HERE/reproduce.py" --id mendeley_8h3693r3rc --source "$SRC" --inputs "$HERE/inputs" \
  --out "$OUT" --work "$WORK" --config "nemar_bids/configs/mendeley_8h3693r3rc.json" --commit 911207ec88
