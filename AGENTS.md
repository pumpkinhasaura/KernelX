# Rules for coding agents

## Bump the app version on every update

Every time you change code in this repo, raise the KernelX app version in
`lara.xcodeproj/project.pbxproj`. Change all four lines of the `lara` target
(Debug and Release):

- `MARKETING_VERSION = 1.0.x;` -> raise `x` by 1 (for example `1.0.32` -> `1.0.33`).
- `CURRENT_PROJECT_VERSION = n;` -> raise `n` by 1 (for example `33` -> `34`).

Do not change the `TweaksKit` target version (`9.0` / `1`).

The app shows this version in Settings (read from `CFBundleShortVersionString`).
Make the bump in the same change as the code edit, and say the new version in
your final message.
