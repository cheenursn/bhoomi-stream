# Bhoomi Stream fork workflow

Bhoomi Stream (github.com/cheenursn/bhoomi-stream) is a fork of `eerimoq/moblin`.

- `custom` is the primary branch. It holds the Bhoomi Stream app.
- `main` mirrors `eerimoq/moblin`. Never commit to it.
- Upstream is not merged or rebased wholesale. Only functional fixes (streaming,
  audio/video, crashes, dependency updates) are cherry-picked. Upstream features
  and UI reworks are left out unless chosen one by one.
- Internal names (`Moblin` targets, folders, module) and the bundle id stay as they
  are, so upstream fixes keep applying cleanly.
- Upstream reviewed up to `7d1c2573d` (2026-11-30).

Take upstream fixes:

```sh
git fetch upstream
git checkout main && git merge --ff-only upstream/main && git push origin main
git log --oneline <last-reviewed>..main      # pick the fixes
git checkout custom && git cherry-pick -x <commit>...
```

`-x` records the upstream commit, so `git log --grep 'cherry picked from'` shows what
has been taken.

Local signing lives in `Config/User.xcconfig` (gitignored).
Build/test on Mac Catalyst or a real device only (see AGENTS.md). Unit tests on Mac
Catalyst need `MACOSX_DEPLOYMENT_TARGET=14.0` when the Mac runs an older macOS than
the SDK.
