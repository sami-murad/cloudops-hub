#!/usr/bin/env bash
# Installs security tools on a GitHub Actions runner.
#   bash scripts/ci/install-tools.sh trivy gitleaks
#
# Each file must match a checksum stored here. In March 2026, attackers replaced the version
# tags of the official Trivy action with malicious code (CVE-2026-33634). A changed download
# fails this check and never runs.
#
# To update a tool, change its version and copy the new checksum from the project's release page.
set -euo pipefail

target="${RUNNER_TEMP:-/tmp}/tools"
mkdir -p "$target"

install_tool() {
  local name=$1 url=$2 checksum=$3 archive
  archive="$(mktemp)"
  curl --fail --silent --show-error --location --retry 3 --output "$archive" "$url"
  echo "$checksum  $archive" | sha256sum --check --quiet
  tar --extract --gzip --file "$archive" --directory "$target" "$name"
  rm "$archive"
  echo "Installed $name"
}

for tool in "$@"; do
  case "$tool" in
    trivy)
      install_tool trivy \
        https://github.com/aquasecurity/trivy/releases/download/v0.77.0/trivy_0.77.0_Linux-64bit.tar.gz \
        c9504e6ff8184b91e8e7266c84ad8538f76347f1e5488e07cb083855883cd9a6
      ;;
    gitleaks)
      install_tool gitleaks \
        https://github.com/gitleaks/gitleaks/releases/download/v8.30.1/gitleaks_8.30.1_linux_x64.tar.gz \
        551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb
      ;;
    actionlint)
      install_tool actionlint \
        https://github.com/rhysd/actionlint/releases/download/v1.7.12/actionlint_1.7.12_linux_amd64.tar.gz \
        8aca8db96f1b94770f1b0d72b6dddcb1ebb8123cb3712530b08cc387b349a3d8
      ;;
    *)
      echo "Unknown tool: $tool" >&2
      exit 1
      ;;
  esac
done

if [[ -n "${GITHUB_PATH:-}" ]]; then echo "$target" >> "$GITHUB_PATH"; fi
