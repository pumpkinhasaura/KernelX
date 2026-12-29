# v2.0.3-terminus — hybrid smart port (audit 190)

Off-main prerelease on `terminus-only` (main/release untouched).

## What changed

### 39-bit classic path restored (lara main v1.1.3 proven primitive)
- Restored F2 sel0/23-op templates + profile-driven socket carrier + H12/H13
  clone transport (`f2leak_tpl*.hwx`, `leak23*.hwx`, `terminus_backend.*`).
- Clone architecture is profile-driven (`clone_architecture` preferred, subtype
  fallback); direct remains preferred when available.
- Terminus runtime is reserved for 42-bit/MTE and explicit
  `-terminusdirect` / `-terminusbulk` on 39-bit.

### 42-bit/MTE path — Cyanide-terminus beta-4 policy + selected beta-5 fixes
- Default is ANE-direct with a persistent acknowledged bulk session kept open
  for the session (no close-after-init). Socket carrier is opt-in
  (`-terminussocket`) only, and `socket_compatible=false` is accepted.
- Kept safe beta-5 fixes: 42-bit MTE tag preservation, H18 freeze-pointer MTE
  repair, S9 carrier proof, live RemoteCall layout resolver, XNU
  exception-handler teardown / machine-flag restore.
- Audit 190 P0/P1: aperture `0xfffffd...` accepted only on 42-bit while the
  39-bit band is rejected on 42-bit; bulk `restorePending` state retains the
  context until both caches verify restored; bounded cleanup ordering restores
  socket queue/close before ANE drain; template catalog hash cached;
  `-terminusdirect`/`-terminusbulk` wired; no-readback/blocked exact writes
  (`kwrite64_exact_noreadback`/`kwrite64_exact_blocked`,
  `tr_write64_exact_noreadback`/`tr_write64_exact_blocked`) wired into
  RemoteCall TRO/mutex/guard/AST handoffs; exact-write scratch deferred on
  socket paths; MTE selftest read-only safe mode; dead legacy Duo overlay
  files (`terminus_remote_call.*`, `terminus_worker_io.*`, `terminus_stub.h`)
  removed.
- `laramgr.swift`: foreground resume always routed off-main via
  `resumeAfterBackground()`/`cleanupQueue`; background suspend restores the
  socket queue first with a bounded ANE drain (3s).

## Verification (24A435, iPhone17,5, 39-bit, non-MTE)

Default 39-bit classic path (`-slideclear -lifetest -lifetestnsbar -terminusselftest`):
- cold pin 1469 ms, proc anchor 41 ms, init 1885 ms, socket carrier active,
  queue_restored=1, selftest rc=0, RemoteCall getpid=529, NSBar apply/update/stop
  1/1/1, no panic, exit 0.
- clone transport available `subtype=9 arch=h17 token=h17g (direct preferred)`;
  native templates `f2leak_tpl/leak23` selected.

Forced `-terminusbulk` (ANE-direct + persistent bulk on 24A435):
- runtime direct=1 bulk=1 carrier=ane-direct, selftest rc=0, libkrw selftest
  rc=0, lifecycle foreground resume off-main preserved context, exit 0.

## Caveats / not verified on hardware
- **No 42-bit/MTE hardware available (A19 Pro / iPhone18,x/19,x)**. The
  42-bit/MTE beta-4 ANE-direct + persistent bulk path, aperture branch, MTE tag
  preservation, H18 freeze-pointer repair, bulk restorePending and blocked
  writes were verified by static/offline review and compile only, not on
  device.
- Forced `-terminusdirect` on 24A435 (39-bit redirect) reached
  `direct=1 bulk=0 carrier=ane-direct` but the test process ended with
  signal 9; treat forced direct on 39-bit as experimental. Default 39-bit and
  forced `-terminusbulk` passed.
- H13/24A446 pre-init benign KASLR helper still uses its existing path; clone
  transport is wired for the runtime/classic path and profile-driven.

## SHA-256
`09ba09d4851863244eb30cf246d33254373c2d0b7b399775c820b31c45de06c2  lara-f2.ipa`
