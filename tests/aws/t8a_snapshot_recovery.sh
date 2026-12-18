#!/usr/bin/env bash
set -euo pipefail
# Purpose : T8-A EBS snapshot recovery. Thin wrapper that calls Nour's runbook scripts in order,
#           stage by stage (they run on different machines). It never re-implements restore logic.
# Stages  : snapshot   (operator machine)  create-ebs-snapshot.sh   -> save DATA_SNAPSHOT_ID in infra.env
#           restore    (operator machine)  restore-ebs-snapshot.sh  -> save RESTORED_VOLUME_ID in infra.env
#           verify     (ON EC2, sudo)      mount-restored-ebs-volume.sh, verify-restored-postgres.sh, umount
#           cleanup    (operator machine)  cleanup-restored-ebs-volume.sh --unmounted
# Needs   : infra.env (operator stages). verify stage: RESTORED_VOLUME_ID and EXPECT_REPORT_ID in the
#           environment, scripts copied to the instance (STORAGE_SCRIPTS=<dir>, default scripts/aws/storage).
# Usage   : bash tests/aws/t8a_snapshot_recovery.sh snapshot|restore|verify|cleanup
#           (create marker data with t_seed_marker_data.sh BEFORE the snapshot; use one ID as EXPECT_REPORT_ID)
# Expected: restore may be BLOCKED by the Learner Lab: exit 3, never reported as PASS.
# Must NOT: mount anything at /mnt/data, reboot while the restored volume is attached.
# shellcheck source=lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
SD="${STORAGE_SCRIPTS:-$REPO_ROOT/scripts/aws/storage}"
STAGE="${1:-}"
start_log "t8a_${STAGE:-none}"
iso() { date -u +%Y-%m-%dT%H:%M:%SZ; }
STATE="$TMP_DIR/t8a_restore_start_epoch"

case "$STAGE" in
  snapshot)
    step "create encrypted snapshot"
    out="$(bash "$SD/create-ebs-snapshot.sh" 2>&1)" && rc=0 || rc=$?
    echo "$out"
    [[ $rc -eq 0 ]] && ok "snapshot created: put the printed DATA_SNAPSHOT_ID into infra.env" || err "snapshot script failed (rc=$rc)"
    ;;
  restore)
    step "restore snapshot to a NEW volume (original untouched)"
    date +%s > "$STATE"; info "restore start $(iso)"
    out="$(bash "$SD/restore-ebs-snapshot.sh" 2>&1)" && rc=0 || rc=$?
    echo "$out"
    if [[ $rc -ne 0 ]] && grep -qiE 'UnauthorizedOperation|AccessDenied|not authorized|explicit deny' <<< "$out"; then
      echo "[error] RESULT: BLOCKED by Learner Lab permissions. Do not retry repeatedly; capture exact error, command and time (runbook section 8)." >&2
      sleep 0.3; exit 3
    elif [[ $rc -ne 0 ]]; then err "restore failed (rc=$rc), not a permissions error"
    else ok "restored volume attached: put the printed volume id into infra.env as RESTORED_VOLUME_ID"; fi
    ;;
  verify)
    need_var RESTORED_VOLUME_ID; need_var EXPECT_REPORT_ID
    [[ "$EUID" -eq 0 ]] || { echo "[error] run with sudo (and keep env: sudo -E bash ...)" >&2; exit 2; }
    step "mount restored volume read-only at /mnt/data-restore"
    bash "$SD/mount-restored-ebs-volume.sh" "$RESTORED_VOLUME_ID" && ok "mounted" || err "mount failed"
    MOPTS=",$(findmnt -no OPTIONS --mountpoint /mnt/data-restore),"
    if [[ "$MOPTS" == *,ro,* ]]; then ok "mount is read-only"; else err "mount is NOT read-only"; fi
    step "start throwaway PostgreSQL on a copy and query reports"
    vout="$(EXPECT_REPORT_ID="$EXPECT_REPORT_ID" bash "$SD/verify-restored-postgres.sh" 2>&1)" && vrc=0 || vrc=$?
    echo "$vout"
    if [[ $vrc -eq 0 ]] && grep -q 'RESULT: PASS' <<< "$vout"; then ok "verify-restored-postgres.sh RESULT: PASS"; else err "verify-restored-postgres.sh did not pass"; fi
    if [[ -f "$STATE" ]]; then info "duration restore start -> verify end: $(( $(date +%s) - $(cat "$STATE") )) s"; fi
    step "unmount (do not reboot while the restored volume is attached)"
    umount /mnt/data-restore && ok "unmounted" || err "umount failed"
    info "next: stage cleanup from the operator machine"
    ;;
  cleanup)
    step "detach and delete the restored volume"
    bash "$SD/cleanup-restored-ebs-volume.sh" --unmounted && ok "cleanup done: remove RESTORED_VOLUME_ID from infra.env" || err "cleanup failed"
    ;;
  *) echo "usage: $0 snapshot|restore|verify|cleanup" >&2; exit 2 ;;
esac
finish
