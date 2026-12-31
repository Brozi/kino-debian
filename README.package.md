# <package-name> for Debian and Ubuntu

[![Latest Release](https://img.shields.io/github/v/release/<your-github-user>/<repo-name>)](https://github.com/<your-github-user>/<repo-name>/releases/latest)
[![Build Status](https://github.com/<your-github-user>/<repo-name>/actions/workflows/release-deb.yml/badge.svg)](https://github.com/<your-github-user>/<repo-name>/actions/workflows/release-deb.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

Unofficial Debian packages (`.deb`) for [`<upstream-owner>/<upstream-repo>`](https://github.com/<upstream-owner>/<upstream-repo>), built automatically from upstream release tags using [`Brozi/make-deb`](https://github.com/Brozi/make-deb).

<short-description>

## Supported targets

- **Distributions:** Debian (`bookworm`, `trixie`), Ubuntu (`noble`, `resolute`)
- **Architectures:** `amd64`, `arm64`

Check the [latest release](https://github.com/<your-github-user>/<repo-name>/releases/latest) for the exact list of built distribution variants and assets.

## Installation

1. Check your distribution codename and CPU architecture:

   ```bash
   . /etc/os-release && echo "${VERSION_CODENAME}"
   dpkg --print-architecture
   ```

2. Download the matching `.deb` file (and optionally its `.deb.sha256` checksum) from the [Releases](https://github.com/<your-github-user>/<repo-name>/releases) page.

3. Optional: verify the download checksum:

   ```bash
   sha256sum --check <package-name>_<version>-<revision>~<distro>_<arch>.deb.sha256
   ```

4. Install the package (the leading `./` lets `apt` resolve runtime dependencies automatically):

   ```bash
   sudo apt install ./<package-name>_<version>-<revision>~<distro>_<arch>.deb
   ```

   If you prefer `dpkg`:

   ```bash
   sudo dpkg -i <package-name>_<version>-<revision>~<distro>_<arch>.deb
   sudo apt-get install -f
   ```

### Upgrade

Download the newer `.deb` release matching your distribution and architecture and install it with the same `sudo apt install ./<file>.deb` command.

### Uninstall

```bash
sudo apt remove <package-name>
```

## Package contents

- Binary: `/usr/bin/<bin-name>`

<!-- Remove or update any optional lines below that do not apply to this package -->

- Example configuration: `/usr/share/<package-name>/config.example.toml`
- Desktop entry: `/usr/share/applications/<bin-name>.desktop`
- Icon: `/usr/share/icons/hicolor/scalable/apps/<bin-name>.svg`

Inspect any downloaded package before installing with:

```bash
dpkg-deb --info <package-name>_<version>-<revision>~<distro>_<arch>.deb
dpkg-deb --contents <package-name>_<version>-<revision>~<distro>_<arch>.deb
```

## How builds work

GitHub Actions checks `<upstream-owner>/<upstream-repo>` for new published releases daily (and on manual dispatch or `v*` tag pushes). Each variant is compiled natively inside its target distribution container via the reusable workflow in [`Brozi/make-deb`](https://github.com/Brozi/make-deb), packaged with [`scripts/build-upstream.sh`](scripts/build-upstream.sh), verified with `sha256sum`, and published to GitHub Releases.

No source patches are applied to upstream code.

## Issues

- **Packaging, installation, or missing distro/arch builds:** open an issue in this repository.
- **Application bugs or feature requests:** report them upstream at [`<upstream-owner>/<upstream-repo>`](https://github.com/<upstream-owner>/<upstream-repo>/issues).

## License

The packaging scripts and workflow configuration in this repository are released under the [MIT License](LICENSE). The packaged `<package-name>` binary and assets remain under the license of [`<upstream-owner>/<upstream-repo>`](https://github.com/<upstream-owner>/<upstream-repo>).
