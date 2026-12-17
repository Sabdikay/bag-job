# Cloning the repository

The repository is roughly 690 MB because many binary art and audio assets are
committed directly.

## Full clone (for Godot and gameplay work)

Using the GitHub CLI:

```sh
gh repo clone k1lst1x/bag-job
cd bag-job
```

Or using `git` directly:

```sh
git clone https://github.com/k1lst1x/bag-job.git
cd bag-job
```

## Partial sparse clone (for docs-only work)

If you only need to read or edit documentation without downloading ~690 MB of
binary assets, use a blobless sparse clone:

```sh
git clone --filter=blob:none --sparse https://github.com/k1lst1x/bag-job.git
cd bag-job
git sparse-checkout set --no-cone '/*.md' '/.gitignore' '/.gitattributes' '/.editorconfig' '/docs/'
```

You can add individual files later with `git sparse-checkout add <path>`.

## Branch and commit workflow

Follow [CONTRIBUTING.md](../../CONTRIBUTING.md):

- Pull `main` before starting new work.
- Create short-lived, focused branches such as `feature/player-movement` or
  `fix/carry-desync`.
- Use clear imperative commit messages.
- Never commit `.godot/`, `builds/`, `reports/`, credentials, store keys, or
  export credentials (see [`.gitignore`](../../.gitignore)).
