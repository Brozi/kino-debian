# Debian Package Template

Starter repository for building and publishing Debian packages (`.deb`) via the reusable workflow in [`Brozi/make-deb`](https://github.com/Brozi/make-deb).

Files in this template:

- [`.github/workflows/release-deb.yml`](.github/workflows/release-deb.yml) — thin caller workflow with triggers, package metadata, and optional overrides.
- [`scripts/build-upstream.sh`](scripts/build-upstream.sh) — build and staging script (preconfigured as a template for Rust packages built with Cargo; replace the body for other languages).
- [`README.package.md`](README.package.md) — end-user README template for the finished package repository (swapped into `README.md` in step 7 after setup is complete).

All matrix parsing, container setup, `/etc/os-release` labeling, `build-local-deb.sh` packaging, checksum verification, and GitHub Release publishing live centrally in `Brozi/make-deb`.

## Setup checklist

### 1. Create a repository from this template

Click **Use this template** on GitHub and create a new repository (for example, `<app>-debian`). Do not run the release workflow inside the template repository itself—a guard condition prevents accidental runs there.

Clone your new repository locally:

```bash
git clone [https://github.com/](https://github.com/)<your-user>/<app>-debian.git
cd <app>-debian
```

### 2. Enable GitHub Actions write permissions

In your new repository, go to **Settings > Actions > General**:

- Ensure Actions are enabled.
- Under **Workflow permissions**, select **Read and write permissions** (required so the workflow's `contents: write` job can create releases and upload `.deb` assets).

### 3. Configure `.github/workflows/release-deb.yml`

Open `.github/workflows/release-deb.yml` and update these sections:

1. **Required inputs** (placeholder values intentionally fail until replaced):
   - `upstream_repository`: public GitHub `owner/repo` that publishes upstream releases.
   - `package_name`: valid lowercase Debian package name (for example, `lazyrsync`).
   - `maintainer`: `"Your Name <you@example.com>"`.
   - `description`: concise one-line package description.

2. **Optional overrides** (leave commented out to inherit defaults from `Brozi/make-deb`):
   - `homepage`: project homepage URL.
   - `description_long`: multiline extended description. Safe to leave commented out; it is omitted from `DEBIAN/control` and release notes when empty.
   - `depends`: comma-separated runtime dependencies in Debian syntax, for example `"libssl3t64 | libssl3, curl"`.
   - `recommends`: comma-separated optional runtime packages.
   - `target_distributions`: comma-separated Docker images (e.g. `debian:bookworm-slim,ubuntu:noble`) or `codename=image` overrides (e.g. `noble=ubuntu:24.04` or `noble=ubuntu@sha256:<digest>`). Leave commented to track the central default list.
   - `default_architectures`: defaults to `"amd64,arm64"`. Change to `"amd64"` for private repos without ARM64 runners, or `"all"` for architecture-independent packages.
   - `source_dir`: defaults to `"payload"`.
   - `build_script`: defaults to `"scripts/build-upstream.sh"`.

3. **Optional cleanup:**
   - Remove the `if: github.repository != 'Brozi/deb-template'` line (or leave it—it only skips runs inside the template repo itself).
   - Leave `schedule:` commented out until after your first manual test run passes.

4. **Do not remove:**
   - `permissions: contents: write` on the `release` job.
   - The `|| ''`, `|| '1'`, and `|| false` fallbacks on `release_tag`, `revision`, `architectures`, and `force_build`.

### 4. Configure `scripts/build-upstream.sh`

Ensure the script remains executable (`chmod +x scripts/build-upstream.sh`). The reusable workflow automatically checks out the upstream release tag into `upstream/`, pre-installs `ca-certificates`, `dpkg-dev`, `git`, `xz-utils`, and `curl`, and exports `DEB_PACKAGE_NAME`, `DEB_SOURCE_DIR`, `PACKAGE_VERSION`, `RELEASE_TAG`, `DEB_ARCH`, and `DEB_DISTRO`.

Replace the body of `scripts/build-upstream.sh` while keeping `set -euo pipefail`, checking out/building from `upstream/`, and staging into `${DEB_SOURCE_DIR}`:

```bash
#!/usr/bin/env bash
set -euo pipefail

: "${DEB_PACKAGE_NAME:?Set DEB_PACKAGE_NAME to the Debian package name}"
: "${DEB_SOURCE_DIR:?Set DEB_SOURCE_DIR to the staging directory}"

apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends build-essential

rm -rf "${DEB_SOURCE_DIR}"
(
  cd upstream
  ./configure --prefix=/usr
  make
  make DESTDIR="${GITHUB_WORKSPACE}/${DEB_SOURCE_DIR}" install
)
```

Stage files at their final root-relative paths (for example, `${DEB_SOURCE_DIR}/usr/bin/<name>` installs as `/usr/bin/<name>`). Ensure executables are marked executable, and do not create a `DEBIAN/` directory.

### 5. Commit, push, and run a manual test

```bash
git add .github/workflows/release-deb.yml scripts/build-upstream.sh
git commit -m "Configure packaging for <app>"
git push
```

Then in GitHub:

1. Open the **Actions** tab and select **Build and publish Debian package**.
2. Click **Run workflow**.
   - Leave `release_tag` empty to package the latest published upstream release, or enter a specific tag.
   - Leave `architectures` empty to use `default_architectures`.
   - Check `force_build` only if you want to rebuild and replace assets on an existing release.
3. Wait for all matrix jobs and the `publish` job to pass.
4. Open the created GitHub Release and verify:
   - Every expected `.deb` and `.sha256` asset is attached.
   - The release notes show the expected distribution labels from `/etc/os-release`.
   - Downloading and inspecting a package looks right:

```bash
dpkg-deb --info <app>_<version>-1~<distro>_<arch>.deb
dpkg-deb --contents <app>_<version>-1~<distro>_<arch>.deb
sha256sum --check <app>_<version>-1~<distro>_<arch>.deb.sha256
```

### 6. Enable daily automated checks

Once the manual run succeeds, uncomment the `schedule:` block in `.github/workflows/release-deb.yml` and stagger the cron minute/hour across repositories so they do not all trigger at once:

```yaml
schedule:
  - cron: "15 4 * * *"
```

Commit and push to the default branch. GitHub Actions only runs scheduled workflows from the default branch.

### 7. Swap `README.package.md` into `README.md`

Once setup and testing are finished, replace this setup guide with the package README template:

```bash
git mv -f README.package.md README.md
```

Edit the new `README.md` using this checklist before committing:

- **Find and replace:** `<package-name>`, `<bin-name>`, `<your-github-user>`, `<repo-name>`, `<upstream-owner>/<upstream-repo>`, and `<short-description>`.
- **Trim what doesn't apply:** remove the word "Unofficial" if you also maintain the upstream project; delete or edit the optional bullets under **Package contents**; update **Supported targets** if the package overrides `target_distributions` or uses `default_architectures: "all"` or `"amd64"`.
- **No source patches line:** edit or remove that sentence if `scripts/build-upstream.sh` modifies upstream files before building.
- **Private repo caveat:** remove the release/workflow badges if the package repository is private, as Shields and GitHub workflow badges won't render publicly.

Then commit and push:

```bash
git add README.md
git commit -m "Replace template guide with package README"
git push
```

## Common troubleshooting

- **Workflow fails immediately on `upstream_repository`:** make sure `"<owner>/<repo>"` was replaced with a real public GitHub repository that has at least one published (non-draft, non-prerelease) GitHub Release.
- **No binary found at `upstream/target/release/<name>`:** check the actual binary name under `[[bin]]` or `[package]` in `upstream/Cargo.toml` and set `BIN_NAME` in `scripts/build-upstream.sh`.
- **`cargo build --locked` fails:** upstream likely does not commit an up-to-date `Cargo.lock`; remove `--locked` from `CARGO_ARGS`.
- **`arm64` job hangs or fails on a private repository:** `ubuntu-24.04-arm` is only included on standard public-repo runners. Uncomment `default_architectures: "amd64"` or configure an ARM64 larger runner.
- **Release notes or `DEBIAN/control` after changing `Brozi/make-deb`:** because callers reference `@main`, updates to `Brozi/make-deb` apply automatically on the next workflow run. If you need stability across breaking changes, change `@main` in `.github/workflows/release-deb.yml` to a tagged ref (such as `@v1`).
- **Missing permissions on `publish`:** double-check that **Workflow permissions** is set to **Read and write permissions** in **Settings > Actions > General**.
