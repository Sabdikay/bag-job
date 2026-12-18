# Git LFS and large assets

## Current repository status

[README.md](../../README.md) recommends Git LFS before committing approved large
binary art or audio. However, [`.gitattributes`](../../.gitattributes) currently
has **no `filter=lfs` rules**: it only marks `*.bin`, `*.glb`, `*.dll`, and
`*.dylib` as binary, plus `* text=auto`. Existing binary assets are stored as
regular Git objects.

Enabling Git LFS tracking is a team decision for a separate change—do not add
`git lfs track` rules to `.gitattributes` without coordinating first.

## Installing Git LFS

Download Git LFS from <https://git-lfs.com>, or on macOS install via Homebrew:

```sh
brew install git-lfs
git lfs install
```

## Recording asset sources and licenses

When adding approved third-party or generated binary assets:

- Record the asset's source and license in
  [`docs/asset_register.md`](../asset_register.md).
- Update [`THIRD_PARTY_NOTICES.md`](../../THIRD_PARTY_NOTICES.md) when adding a
  new third-party dependency or asset pack.
