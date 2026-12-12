# Releasing commons (Rule 13, owner decision 2026-12-12)

- One repo-wide version = one git tag `vX.Y.Z`. The root `pubspec.yaml` and every `packages/*/pubspec.yaml` carry the SAME version as the tag. (Before 2026-12-12 they drifted: root 0.10.0, house_ai 0.1.0, tag v0.15.0.)
- Release: bump all pubspec versions to the new X.Y.Z, merge, then `git tag vX.Y.Z && git push origin vX.Y.Z`.
- Consumers (the apps) depend by git tag, never by path, and stay at most ONE MINOR behind the latest tag.
- Check drift any time (read-only): `python3 scripts/check_tag_pins.py` (exit 1 on drift).
- After a release, bump every consumer in one pass; the checker lists who is behind.
- `house_module` and `house_ai` are packages inside this repo: consume them with `git: {url, ref: vX.Y.Z, path: packages/<name>}`. The path dependencies in the root pubspec are dev-only.
- Money rooms (revenue, ledgerose) must not depend on auth or sync packages.
