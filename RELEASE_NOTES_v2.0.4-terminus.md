# v2.0.4-terminus — MTE aned panic fix

Off-main prerelease on `terminus-only` (main/release untouched).

## Root cause

Two MTE-device panic reports (iPhone19,4 27.1 24A94232 and iPhone18,3 27.0.1
24A446) both panicked in `aned` inside `AppleH16ANEInterface` with a
synchronous MTE tag check fault (`ESR 0x96000011`, corrupted pointer tag `0xf4`
vs memory tag `0xf7`).

Confirmed against `lxreeeeeeeeenz/mte-ane-research` findings: the ANE HWX
parser DMA OOB write on MTE hardware bypasses tag storage and corrupts a
pointer at ANE engine descriptor +0xa0; aned's workloop later dereferences it
and panics. The v2.0.3 beta-4 ANE-direct + persistent-bulk default on MTE made
this worse (every model load/unload is another DMA/teardown path). The socket
carrier itself is MTE-safe because its accesses are CPU-mediated and preserve
tags via `lara_profile_preserve_ptr`.

## Fixes (MTE-related code only)

- MTE hardware default reverted to the beta-5 socket-carrier-only policy;
  `-terminusdirect` / `-terminusbulk` are refused on MTE. MTE profile/geometry
  failures and socket setup failures now fail closed (`-14`) instead of
  falling back to legacy/ANE-direct. Runtime is retained after socket
  activation (no teardown/public ANE model loads).
- Added `krw_mte_patch_ane_object()` in `libkrw.m`: resolves `gConn` via the
  profile's task IPC-space offsets to the `H11ANEInUserClient` kobject, scans
  its 0x1a0-byte class allocation for a validated engine-descriptor pointer
  (page offset 0x18, static vtable, valid +0xa0/+0xb0 pointers, pipe_count in
  1..0x1000 at +0x1fec), then zeroes and verifies pipe_count so the kext's
  `cbz` skips the aned crash block. Runs after proc context, before socket
  setup; fails closed if no candidate is found. Structural ANE layout
  constants only; no per-device kernel offsets.
- Legacy F2 ANE model unloads and `IOServiceClose` are deferred before the
  patch and retained on MTE afterwards (`gKrwMteCarrierOnly` teardown guard).
- MTE selftest uses the socket read-only path (no ANE runtime calls).
- 42-bit aperture check accepts logical tagged aperture pointers
  (`0xfXfffd...`) while still rejecting the 39-bit band on 42-bit.

## Verification

- Release `iphoneos` build (unsigned): **BUILD SUCCEEDED**, version 2.0.4 (52).
- Markers in built binary: `[mte_fix]` = 18, `mte-socket-active` = 1, literal
  `\n` = 0, `darksword` = 0, no kernelcache-download strings.
- Static profile check: both affected lara profiles carry the required
  task/IPC offsets and socket/PTOV fields; `terminus_port` supported.
- Non-MTE regression on 24A435 (iPhone17,5, 39-bit): default classic path ran
  (`carrier=socket`), `terminus selftest rc=0`, `libkrw selftest rc=0`,
  RemoteCall initialized on SpringBoard, exit 0.
- MTE hardware unavailable locally: MTE path is compile/static verified only.

## SHA-256

`944faf2427878e3bcefd4547c8ec4c5ccbfcf08ccfe42248ad0f21313cf10dc4  lara-f2.ipa`
