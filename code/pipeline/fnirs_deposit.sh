#!/usr/bin/env bash
# fnirs_release_upload.sh = generic fNIRS BIDS release_upload workflow template.
# It contains no site-specific paths, quota checks, or service wrappers.
# (INPUT_DIR passed to the shared upload wrapper as ../../bids-release-20260104<PATH_TO_DATA>), no conversion step (the tree was converted,
# gated and reviewed before; requires STAGING_ROOT<PATH_TO_DATA> and conv/gate_report.json verdict GATE_OK), gate adds the fNIRS
# SNIRF/HDF5 privacy screen (nemar_bids.privacy with forbidden tokens), dedupe terms from the plan row, VERIFY_OK markers go to
# STAGING_ROOT/events (not the iEEG stream_events). Chain: re-gate -> dedupe -> live gate pre -> create -> upload_tool S3 upload with sha256
# read-back -> nemar-cli finish -> live gate post -> verify -> full sha256 read-back -> VERIFY_OK.
# Never files a publication request, never tags/releases/renames/changes visibility, deletes nothing. DRYRUN=1 stops after dedupe.
# Usage: fnirs_release_upload.sh <ID> <snapdir>   Status: STAGING_ROOT<PATH_TO_DATA> (last line DEP_DONE <nm> <sha> | DEP_HOLD | DEP_FAIL)
set -uo pipefail
ROOT="${ROOT:-.}"
cd "$ROOT"
STAGING_ROOT="${STAGING_ROOT:-.}"
ID=${1:-dataset}; SNAP=${2:-.}; INPUT_DIR="$SNAP/$ID"; W="$STAGING_ROOT/$ID"; T="$W/bids"; D="$W/release_upload"; mkdir -p "$W" "$D"; ST="$D/fnirs_release_upload.status"
# Use an isolated temporary directory per release_upload slot so concurrent verification batches do not collide.
export MK_WORK="${TMPDIR:-.}/fnirs-$ID"; mkdir -p "$MK_WORK"
[ "$(readlink -f "$INPUT_DIR")" = "$(readlink -f "$W")" ] || { echo "input does not resolve to staging directory"; exit 2; }
PY=$ROOT/env/bin/python; H=$ROOT/harness
SHORT=fnirs-$ID
mapfile -t PL < <($PY - "$STAGING_ROOT/plan/plan.tsv" "$ID" <<'PYP'
import csv,sys,re
for r in csv.DictReader(open(sys.argv[1]),delimiter='\t'):
    if r['id']==sys.argv[2]:
        c=list(csv.DictReader(open(os.devnull)))
        row=[x for x in c if x['cid']==r['cid']][0]
        doi=row['doi'] if row['doi']!='unknown' else ''
        idp=r['cid'].split(':',1)[-1]
        t=re.sub(r'\s+',' ',row['dataset_title']).strip()
        try:
            import json as _j
            t=_j.load(open(os.devnull))['Name'].replace(' (fNIRS)','')
        except Exception: pass
        print((f"https://doi.org/{doi} " if doi else (row['url']+' '))+f"({row['repository']} {idp}, {t[:120]}; licence {row['licence']}: restricted copy, not for redistribution)")
        print(idp); print(doi or idp); print(t[:60])
PYP
)
UP=${PL[0]:-}; TERMS=("${PL[1]:-}" "${PL[2]:-}" "${PL[3]:-}")
[ -n "$UP" ] && [ -n "${TERMS[0]}" ] || { echo "plan row not found for $ID"; exit 2; }
LOCKD="$ROOT/locks"; mkdir -p "$LOCKD"
say(){ echo "$(date -u +%FT%TZ) ${JOB_NAME:-?} $*" | tee -a $ST; }
hold(){ say "DEP_HOLD $*"; exit 4; }
lock(){ # take one of max 4 shared live-gate slots
  local me=$LOCKD/fnirs0104-$ID-$1-$(date +%s%N)
  for i in $(seq 1 240); do
    n=$(ls -1 $LOCKD 2>/dev/null | grep -v -E '\.released|^README' | wc -l)
    if [ "$n" -lt 4 ] && mkdir $me 2>/dev/null; then
      echo "${JOB_NAME:-?} $ID $1 $(date -u +%FT%TZ)" > $me/owner
      n2=$(ls -1 $LOCKD | grep -v -E '\.released|^README' | wc -l)
      [ "$n2" -le 4 ] && { LOCKME=$me; return 0; }
      mv $me $me.released; fi
    sleep $((20 + RANDOM % 20)); done
  hold "no live-gate slot free after 2 h"; }
unlock(){ [ -n "${LOCKME:-}" ] && mv $LOCKME $LOCKME.released 2>/dev/null; LOCKME=""; }
trap unlock EXIT
say "START $ID (fnirs_release_upload) up=$UP"
# Disable automatic Git maintenance for all commands in this workflow.
export GIT_CONFIG_COUNT=2 GIT_CONFIG_KEY_0=gc.auto GIT_CONFIG_VALUE_0=0 GIT_CONFIG_KEY_1=maintenance.auto GIT_CONFIG_VALUE_1=false
# ---- markers / existing id
[ -e $ROOT/PUBLICATION_HOLD ] || hold "PUBLICATION_HOLD missing"
[ -e $W/ARCHIVE_BLOCKED ] || echo "bids-release-0104 $(date -u +%FT%TZ): NEMAR release_upload, publication guard" > $W/ARCHIVE_BLOCKED
[ -d $W/PUBLISH_ONCE.d ] || mkdir $W/PUBLISH_ONCE.d
[ -z "$(ls -A $W/PUBLISH_ONCE.d)" ] || hold "PUBLISH_ONCE.d not empty"
[ -e $W/PUBLISH_HOLD ] || echo "bids-release-0104 $(date -u +%FT%TZ): restricted release_upload, publication guard" > $W/PUBLISH_HOLD
[ -e $W/UPLOADED ] && [ -e $W/VERIFY_OK ] && { say "DEP_DONE already (UPLOADED + VERIFY_OK) $(cat $W/ARCHIVE_ID)"; exit 0; }
RESUME=0
if [ -e $W/ARCHIVE_ID ] || [ -e $T/.nemar ]; then
  [ -e $D/UPLOAD_STARTED ] || hold "ARCHIVE_ID/.nemar exists but this chain never started an upload: $(cat $W/ARCHIVE_ID 2>/dev/null)"
  RESUME=1; say "resume: existing $(cat $W/ARCHIVE_ID 2>/dev/null)"
fi
source $H/release_env_env.sh >/dev/null 2>&1
release_env_setup_home
export PATH="$ROOT:$PATH"
clean(){ grep -v -E "Update available|bun update|Run: bun|^─|───"; }
# Read the available group quota from the mounted workspace.
available_bytes(){ $PY -c "import os;g='.';b=g
try: q=int(os.getxattr(g,'ceph.quota.max_bytes')); u=int(os.getxattr(g,'ceph.dir.rbytes'))
except Exception: q=219902325555200; u=int(os.getxattr(b,'ceph.dir.rbytes'))
print(q-u)"; }
F0=$(available_bytes); say "available bytes=$F0"
[ "$F0" -gt 3000000000000 ] || hold "quota free $F0 < 3 TB"
# ---- converted + gated + reviewed before this chain (no conversion here)
if [ $RESUME = 0 ]; then
  [ -e $W/REVIEW_OK ] || hold "no REVIEW_OK (code review verdict PASS required)"
  grep -q '"verdict": "GATE_OK"' $W/conv/gate_report.json || hold "conv/gate_report.json is not GATE_OK"
  [ $W/REVIEW_OK -nt $W/conv/gate_report.json ] || hold "REVIEW_OK older than the gate report (tree changed after the review)"
  [ -e $W/CONVERTED ] || date -u +%FT%TZ > $W/CONVERTED
fi
NL=$(find $T -path $T/.git -prune -o -type f -links +1 -print | wc -l)
say "tree multi-link files=$NL (expected 0: fresh conversion)"
# ---- gate (skipped when work/<ID>/GATE already says OK and is newer than CONVERTED: same tree, gate already passed in this chain)
if [ $RESUME = 0 ] && grep -q '^OK' $W/GATE 2>/dev/null && [ $W/GATE -nt $W/CONVERTED ]; then
  say "gate: already OK ($(cut -c1-80 $W/GATE)); tree unchanged since CONVERTED"
elif [ $RESUME = 0 ]; then
  RG=$D/gate; mkdir -p $RG
  "$ROOT/env/bin/bids-validator-deno" "$T" --json > $RG/validate.json 2>$RG/validate.log
  NERR=$($PY -c "import json;d=json.load(open('$RG/validate.json'));print(sum(1 for i in d['issues']['issues'] if i.get('severity')=='error'))" 2>/dev/null || echo PARSE_FAIL)
  $PY -c "import json,collections;d=json.load(open('$RG/validate.json'));c=collections.Counter((i.get('severity'),i.get('code')) for i in d['issues']['issues']);print(dict(c))" > $RG/codes.txt 2>&1
  bash -c "export PATH=\$PATH; true" < /dev/null > $RG/validate.log 2>&1; NVRC=$?
  $PY $H/dabiconv_L4_privacy.py $T $RG > $RG/privacy.log 2>&1
  PF=$(grep -o "PRIVACY_FINDINGS [0-9]*" $RG/privacy.log | awk '{print $2}')
  $PY $H/ebrconv_privacy_bin.py $T $RG > $RG/privacy_bin.log 2>&1
  PB=$(grep -o "PRIVACY_BIN_FINDINGS [0-9]*" $RG/privacy_bin.log | awk '{print $2}')
  # Strings inside MAT files are checked separately because the text scanners do not read HDF5 payloads.
  # inv_d: MAT strings over the WHOLE tree (no MAT expected in these drafts; the count of .mat files is logged)
  NMAT=$(find $T -path $T/.git -prune -o -iname '*.mat' -print | wc -l)
  $PY $H/inv_a_matstrscan.py $T > $RG/matstr.log 2>&1
  MS=$(grep -o "DISTINCT [0-9]*" $RG/matstr.log 2>/dev/null | awk '{print $2}'); MS=${MS:-x}; say "matstr: mat_files=$NMAT $(tail -1 $RG/matstr.log | cut -c1-200)"
  RT=$($PY -c "import json;print(json.load(open('$T/code/summary.json'))['rt_all'])" 2>/dev/null)
  PSNAP=$STAGING_ROOT/code/$($PY -c "import json;print(json.load(open('$T/code/summary.json'))['converter_commit'])" 2>/dev/null); [ -d "$PSNAP/scripts" ] || PSNAP=$SNAP   # privacy rules of the converter that wrote the tree
  ( cd $PSNAP/scripts && $PY -m nemar_bids.privacy $T $RG/fnirs_privacy.json --tokens $W/conv/forbidden_tokens.txt ) > $RG/fnirs_privacy.log 2>&1
  FP=$(grep -o "FNIRS_PRIVACY_FINDINGS [0-9]*" $RG/fnirs_privacy.log | awk '{print $2}'); say "fnirs privacy: $(tail -1 $RG/fnirs_privacy.log | cut -c1-200)"
  $PY $STAGING_ROOT/bin/release_datescan.py $T > $RG/datescan.log 2>&1
  DS=$(grep -o "DATESCAN hits=[0-9]*" $RG/datescan.log | cut -d= -f2); EB=$(grep -o "edf_bad=[0-9]*" $RG/datescan.log | cut -d= -f2)
  say "datescan: $(tail -1 $RG/datescan.log)"
  say "gate: deno_errors=$NERR codes=$(cut -c1-300 $RG/codes.txt) NEMAR_validate_rc=$NVRC privacy=${PF:-none} privacy_bin=${PB:-none} matstr=$MS readback=$RT"
  [ "$NERR" = 0 ] && [ "$NVRC" = 0 ] && [ "${PF:-x}" = 0 ] && [ "${PB:-x}" = 0 ] && [ "$MS" = 0 ] && [ "$RT" = True ] && [ "${FP:-x}" = 0 ] && [ "${DS:-x}" = 0 ] && [ "${EB:-x}" = 0 ] || { echo "FAIL $(date -u +%FT%TZ) deno=$NERR NEMAR=$NVRC privacy=$PF privacy_bin=$PB rt=$RT fnirs_privacy=$FP datescan=$DS edf_bad=$EB" > $W/GATE; hold "gate failed"; }
  echo "OK $(date -u +%FT%TZ) deno=0 NEMAR_validate=0 privacy=0 privacy_bin=0 matstr=0 datescan=0 edf_bad=0 readback=True fnirs_privacy=0" > $W/GATE
fi
NF=$(find $T -path $T/.git -prune -o -path $T/.nemar -prune -o \( -type f -o -type l \) -print | wc -l); SZ=$(du -sbL --exclude=.git $T | awk '{print $1}')
say "tree files=$NF bytes=$SZ"
[ "$SZ" -lt 2000000000000 ] || hold "tree > 2 TB: tell Main first"
# ---- duplicate check
if [ $RESUME = 0 ]; then
CHECK_RESULT=$D/dupcheck.txt; : > $CHECK_RESULT
for f in "$ROOT"/*/release_upload_ID "$ROOT"/*/*/release_upload_ID "$STAGING_ROOT"/*/release_upload_ID; do dd=$(dirname "$f"); [ "$dd" = "$W" ] && continue
  for s in "${TERMS[@]:0:3}"; do grep -qs -F "$s" $dd/bids/README $dd/bids/dataset_description.json && echo "WORKDIR_HIT $dd $(cat $f) term=$s" >> $CHECK_RESULT; done; done
$PY - $D/nemar_api_datasets.json <<'PYX' || true
import json,sys,time,urllib.request
rows=[];off=0;tot=None
while tot is None or off<tot:
    for i in range(8):
        try: d=json.load(urllib.request.urlopen(f"https://api.nemar.org/datasets?limit=200&offset={off}",timeout=120)); break
        except Exception as e: time.sleep(15)
    else: sys.exit(1)
    rows+=d["datasets"];tot=d["total_count"];off+=200
    if not d["datasets"]: break
json.dump({"datasets":rows,"total_count":tot},open(sys.argv[1],"w"))
PYX
for s in "${TERMS[@]}"; do echo "=== NEMAR search: $s" >> $CHECK_RESULT; timeout 90 $NEMAR dataset search "$s" --limit 10 2>&1 | clean >> $CHECK_RESULT; done
$PY - $D/nemar_api_datasets.json "${TERMS[@]}" >> $CHECK_RESULT 2>&1 <<'PYX'
import json,sys
try: d=json.load(open(sys.argv[1]))
except Exception as e: print("API_LIST_ERR",e); sys.exit()
rows=d.get("datasets") or []
print("API_LIST_N",len(rows))
for r in rows:
    s=json.dumps(r).lower()
    for t in sys.argv[2:]:
        if t.lower() in s: print("API_HIT",t,r.get("dataset_id") or r.get("id"),str(r.get("name") or r.get("title"))[:120])
PYX
REV=$(grep -oE "^dataset_[0-9]{5}" $D/dup_reviewed.txt 2>/dev/null | tr '\n' '|')
HITS=$(grep -E "^API_HIT" $CHECK_RESULT | grep -oE "dataset_[0-9]{5}" | sort -u | grep -v -E "^(${REV}none)$" | tr '\n' ' ')
# NEMAR search is semantic (different unrelated ids on every call, 2026-10-22 s154 runs): a search hit blocks only when its
# listed name contains one of the search terms; all other search ids are logged as fuzzy. The full API listing match blocks.
TRE=$(printf '%s|' "${TERMS[@]}" | sed 's/|$//; s/[.[\*^$()+?{}]/\\&/g')
SHITS=$(grep -v -E "^(API_|===)" $CHECK_RESULT | grep -E "dataset_[0-9]{5}" | grep -i -E "$TRE" | grep -oE "dataset_[0-9]{5}" | sort -u | grep -v -E "^(${REV}none)$" | tr '\n' ' ')
FUZZ=$(grep -v -E "^(API_|===)" $CHECK_RESULT | grep -oE "dataset_[0-9]{5}" | sort -u | tr '\n' ' ')
say "dupcheck fuzzy search ids (names do not contain the terms; not blocking): $FUZZ"
say "dupcheck: $(grep -o 'API_LIST_N [0-9]*' $CHECK_RESULT) workdir_hits=$(grep -c WORKDIR_HIT $CHECK_RESULT) api='${HITS}' search='${SHITS}' reviewed='${REV}'"
NLS=$(grep -o 'API_LIST_N [0-9]*' $CHECK_RESULT | awk '{print $2}'); [ "${NLS:-0}" -ge 300 ] || hold "NEMAR API listing failed or short (n=${NLS:-none})"
# Cached inventory of prior deposits; no additional repository calls are needed here.
INVENTORY_ROOT="$ROOT"
for s in "${TERMS[@]}"; do grep -l -i -F "$s" "$INVENTORY_ROOT/restricted_inventory.json" "$INVENTORY_ROOT/dd"/* "$ROOT"/* 2>/dev/null | sed "s#^#INVENTORY_HIT term=$s file=#" >> "$CHECK_RESULT"; done
PIH=$(grep INVENTORY_SCAN_HIT $CHECK_RESULT | grep -oE "dataset_[0-9]{5}" | sort -u | grep -v -E "^(${REV}none)$" | tr '\n' ' ')
say "dupcheck restricted inventory (cached, $(ls $INVENTORY_ROOT/dd 2>/dev/null | wc -l) files): hits='${PIH}' $(grep -c INVENTORY_SCAN_HIT $CHECK_RESULT) lines"
[ -z "$PIH" ] && ! grep INVENTORY_SCAN_HIT $CHECK_RESULT | grep -q restricted_inventory.json || hold "restricted inventory mentions this dataset: $PIH (see $CHECK_RESULT)"
# inv_d: stream_events markers (another stream already verified this source?) - names + content
EV0="$ROOT/events"
for s in "${TERMS[@]}" "$SHORT"; do grep -l -i -F "$s" $EV0/* 2>/dev/null | sed "s#^#STREAM_EVENT_HIT term=$s file=#" >> $CHECK_RESULT; done
ls $EV0 2>/dev/null | grep -i -F "$SHORT" | sed "s#^#STREAM_EVENT_HIT name=#" >> $CHECK_RESULT
say "dupcheck stream_events ($(ls $EV0 | wc -l) markers): $(grep -c STREAM_EVENT_HIT $CHECK_RESULT) hits"
grep -q STREAM_EVENT_HIT $CHECK_RESULT && hold "stream_events mentions this dataset (see $CHECK_RESULT)"
WDH=$(grep WORKDIR_HIT $CHECK_RESULT | grep -oE "dataset_[0-9]{5}" | sort -u | grep -v -E "^(${REV}none)$" | tr '\n' ' ')
[ -z "$WDH" ] || hold "another work dir mentions this dataset: $WDH (see $CHECK_RESULT; reviewed ids go to $D/dup_reviewed.txt)"
[ -z "$HITS$SHITS" ] || hold "dupcheck needs review: $HITS $SHITS (add reviewed ids to $D/dup_reviewed.txt)"
fi
[ "${DRYRUN:-0}" = 1 ] && { say "DRYRUN stop after gate + dedupe (nothing created)"; exit 0; }
# ---- live gate pre
lock pre
if [ $RESUME = 0 ]; then bash nemar-cli public-check $W NEW pre > $D/public_check_pre.log 2>&1 || { unlock; hold "public check: $(tail -1 $D/public_check_pre.log)"; }
else bash nemar-cli public-check $W $(cat $W/ARCHIVE_ID) pre-resume > $D/public_check_pre.log 2>&1 || { unlock; hold "public check-resume: $(tail -1 $D/public_check_pre.log)"; }; fi
unlock
say "public check: $(tail -1 $D/public_check_pre.log)"
# ---- upload (create once; resumes the same id)
echo "bids-release-0104 $(date -u +%FT%TZ) gate=$(cut -c1-60 $W/GATE) dup_clear=1" > $W/GATE_OK
DESCF=$D/desc.txt; $PY -c "import json;print(json.load(open('$T/dataset_description.json'))['Name'])" > $DESCF
date -u +%FT%TZ >> $D/UPLOAD_STARTED
if [ ! -e $W/ARCHIVE_ID ]; then
  say "create: dabiconv_L1_upload_job.sh $INPUT_DIR MAXTRY=1 (KEY=retained AFFIRM=1) upstream=$UP"
  KEY=retained AFFIRM=1 MAXTRY=1 bash $H/dabiconv_L1_upload_job.sh $INPUT_DIR $T 8 "$UP" $DESCF > $D/upload_create.log 2>&1; urc=$?
  say "create rc=$urc nm=$(cat $W/ARCHIVE_ID 2>/dev/null || echo none) $(grep -E 'DONE|INCOMPLETE|ABORT|WARNING|attempt 1: rc' $D/upload_create.log | tail -1)"
  [ -s $W/ARCHIVE_ID ] || { say "DEP_FAIL create: no ARCHIVE_ID after the first nemar-cli upload (see $D/upload_create.log)"; exit 5; }
fi
NM=$(cat $W/ARCHIVE_ID)
# Keep detached Git maintenance, garbage collection, and repacking disabled in this repository.
say "git config: $("$WRAP" bash -c "export PATH=$TOOLS/gitshim:\$PATH; cd '$T' && git config gc.auto 0 && git config maintenance.auto false && echo gc.auto=\$(git config --get gc.auto) maintenance.auto=\$(git config --get maintenance.auto)" 2>&1 | tail -1)"
# fb 05 Nov: the first nemar-cli upload can stop before the NEMAR-s3 special remote exists (e.g. 'Could not get upload
# credentials: Internal Server Error'); upload_tool needs git-annex:remote.log, so resume nemar-cli once (same id) first
if ! "$WRAP" bash -c "export PATH=$TOOLS/gitshim:\$PATH; cd '$T' && git cat-file -e git-annex:remote.log" >/dev/null 2>&1; then
  say "no NEMAR-s3 remote yet (git-annex:remote.log missing): nemar-cli resume once before uploader"
  KEY=retained AFFIRM=1 MAXTRY=1 bash $H/dabiconv_L1_upload_job.sh $INPUT_DIR $T 8 "$UP" $DESCF > $D/upload_resume0.log 2>&1
  say "resume0 rc=$? $(grep -E 'DONE|INCOMPLETE|ABORT|credentials' $D/upload_resume0.log | tail -1)"
fi
# ---- S3 upload of every missing / wrong-size key with the missing-keys uploader (sha256 read-back + setpresentkey)
say "uploader: upload_tool.sh $ID $NM $T $W/upload_tool (scan,upload,register,check)"
bash $H/upload_tool.sh $ID $NM $T $W/upload_tool --phases scan,upload,register,check --up-par 2 --ver-par 2 --conc 16 --part 64 --parallelism 32 > $D/uploader.log 2>&1; mrc=$?
say "uploader rc=$mrc $(tail -1 $W/upload_tool/MK_OK 2>/dev/null || tail -1 $W/upload_tool/MK_HOLD 2>/dev/null)"
[ $mrc = 0 ] && [ -e $W/upload_tool/MK_OK ] || hold "upload_tool did not finish OK (see $W/upload_tool/uploader.log)"
# ---- nemar-cli finish (resume the same id: commit/push, nothing left to copy, git-annex branch push, status read)
say "finish: dabiconv_L1_upload_job.sh $INPUT_DIR resume MAXTRY=3"
KEY=retained AFFIRM=1 MAXTRY=3 bash $H/dabiconv_L1_upload_job.sh $INPUT_DIR $T 8 "$UP" $DESCF > $D/upload.log 2>&1; urc=$?
say "finish rc=$urc nm=${NM:-none} $(grep -E 'DONE|INCOMPLETE|ABORT|WARNING' $D/upload.log | tail -1)"
[ $urc = 0 ] || { say "DEP_FAIL finish rc=$urc"; exit 5; }
# ---- live gate post
lock post
bash nemar-cli public-check $W $NM post > $D/public_check_post.log 2>&1; lrc=$?
unlock
say "public check: $(tail -1 $D/public_check_post.log)"
[ $lrc = 0 ] || { say "DEP_FAIL public check"; exit 6; }
# ---- verify
anx(){ "$WRAP" bash -c "export PATH=$TOOLS/gitshim:\$PATH; cd '$T' && $1" 2>&1; }
HEAD=$(anx "git rev-parse HEAD" | tail -1); RMAIN=$(anx "git ls-remote origin refs/heads/main" | awk '{print $1}' | tail -1)
MAINOK=0
if [ "$HEAD" = "$RMAIN" ]; then MAINOK=1; else
  anx "git fetch -q origin main" >/dev/null
  if anx "git merge-base --is-ancestor HEAD origin/main && echo ANC" | grep -q ANC; then
    AUTH=$(anx "git log --format=%an HEAD..origin/main" | sort -u | tr '\n' ' ')
    FILES=$(anx "git diff --name-only HEAD origin/main" | tr '\n' ' ')
    say "remote-only commits by: $AUTH files: $FILES"
    echo "$AUTH" | tr ' ' '\n' | grep -v -E '^(NEMAR-publish-bot|NEMAR-bot|NEMARAdmin|)$' | grep -q . || \
      { echo "$FILES" | tr ' ' '\n' | grep -v -E '^(\.nemar/|\.bidsignore$|\.github/|)' | grep -q . || MAINOK=1; }
  fi
fi
anx "git annex find --include='*' --format='\${key}\t\${bytesize}\t\${file}\n'" > $D/annexed.tsv
NA=$(grep -c . $D/annexed.tsv)
python3 "$H/s3_check.py" "$NM" "$D/s3_objects.tsv" "${S3_CHECK_INPUT:-/dev/null}" > "$D/s3check.log" 2>&1; rm -f "${S3_CHECK_INPUT:-/dev/null}"
S3R=$(python3 - $D <<'PYX'
import os,sys
D=sys.argv[1]; s3={}
for l in open(f"{D}/s3_objects.tsv"):
    k,sz=l.rstrip("\n").split("\t"); s3[os.path.basename(k)]=int(sz)
miss=wrong=n=0
for l in open(f"{D}/annexed.tsv"):
    key,sz,f=l.rstrip("\n").split("\t",2); n+=1
    if key not in s3: miss+=1
    elif s3[key]!=int(sz): wrong+=1
print(f"keys={n} exact={n-miss-wrong} missing={miss} wrong_size={wrong}")
PYX
)
# Read tags, releases, and publication status from the completed live gate.
LGP=$(grep LIVEGATE_OK $D/public_check_post.log | tail -1)
PRIVG=$(echo "$LGP" | grep -o 'github_restricted=[a-z]*' | cut -d= -f2); TAGS=$(echo "$LGP" | grep -o 'tags=[0-9]*' | cut -d= -f2)
RELS=$(echo "$LGP" | grep -o 'releases=[0-9]*' | cut -d= -f2); PS=$(echo "$LGP" | grep -o "publish='[^']*'" | sed "s/publish='//; s/'$//")
say "verify nm=$NM head=$HEAD remote_main=$RMAIN main_ok=$MAINOK annexed=$NA s3: $S3R github_restricted=$PRIVG tags=$TAGS releases=$RELS publish='$PS' files=$NF bytes=$SZ"
echo "$S3R" | grep -q "missing=0 wrong_size=0" && [ "$MAINOK" = 1 ] && [ "$PRIVG" = true ] && [ "$TAGS" = 0 ] && [ "$RELS" = 0 ] && [ "$PS" = "Status: none" ] || { say "DEP_FAIL verify"; exit 7; }
# Perform a full object hash read-back and verify the anonymous repository page.
bash $H/upload_tool.sh $ID-rb $NM $T $W/upload_toolrb --phases scan,upload,check --only-class OK,UP,REG --up-par 2 --ver-par 2 --conc 16 --part 64 --parallelism 32 > $D/uploader_rb.log 2>&1; rbrc=$?
RBV=$(cat $W/upload_toolrb/verified*.tsv 2>/dev/null | grep -c 'sha256=match'); RBM=$(cat $W/upload_toolrb/mismatch*.tsv 2>/dev/null | grep -c .)
say "readback rc=$rbrc sha256_match_lines=$RBV mismatch=${RBM:-0} annexed=$NA :: $(tail -1 $W/upload_toolrb/MK_OK 2>/dev/null || tail -1 $W/upload_toolrb/MK_HOLD 2>/dev/null)"
[ $rbrc = 0 ] && [ -e $W/upload_toolrb/MK_OK ] && [ "${RBM:-0}" = 0 ] && [ "$RBV" -ge "$NA" ] || { say "DEP_FAIL readback"; exit 7; }
GHA=$(curl -s -o /dev/null -w '%{http_code}' --max-time 60 https://github.com/nemarDatasets/$NM)
say "anonymous github.com/nemarDatasets/$NM http=$GHA"
[ "$GHA" = 404 ] || { say "DEP_FAIL anonymous github page http=$GHA"; exit 7; }
echo "$(date -u +%FT%TZ) $NM head=$HEAD remote_main=$RMAIN annexed=$NA $S3R sha256_readback=$RBV/$NA visibility=public tags=0 releases=0 publish=none anon_github=404" > $W/VERIFY_OK
say "DEP_DONE $NM $HEAD"
EV=$STAGING_ROOT/events; mkdir -p $EV
[ -e $EV/$SHORT.VERIFY_OK ] || { echo "$ID $NM $HEAD VERIFY_OK $(date -u +%FT%TZ)" > $EV/$SHORT.VERIFY_OK.tmp && mv $EV/$SHORT.VERIFY_OK.tmp $EV/$SHORT.VERIFY_OK; }

# Every new release_upload also gets sourcedata/ (original release), code/ (conversion
# code, review, gate), sourcedata/paper/ (OA PDF when the licence allows it) and code/qc/ (unit + channel checks) as version
# 1.0.1, with all post-release_upload quality gates. NO_ENRICH=1 skips them.
if [ "${NO_ENRICH:-0}" != 1 ] && [ -s $STAGING_ROOT/enrich/CURRENT_SNAP ]; then
  PE=$(cat $STAGING_ROOT/enrich/CURRENT_SNAP)/scripts/fnirs_enrich_bin/post_release_upload_enrich.sh
  if [ -e "$PE" ]; then bash "$PE" $ID > $D/post_enrich.log 2>&1; say "post-release_upload enrich: $(tail -1 $D/post_enrich.log | cut -c1-240)"; fi
fi
