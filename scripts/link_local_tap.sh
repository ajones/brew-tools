#!/bin/sh
set -eu

ROOT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
TAP_USER="${1:-ajones}"
TAP_REPO="${2:-tools}"
BREW_REPO="$(brew --repository)"
TAP_DIR="${BREW_REPO}/Library/Taps/${TAP_USER}/homebrew-${TAP_REPO}"

mkdir -p "$(dirname "${TAP_DIR}")"
ln -sfn "${ROOT_DIR}" "${TAP_DIR}"

printf 'Linked %s -> %s\n' "${ROOT_DIR}" "${TAP_DIR}"
printf 'You can now run: brew install --cask %s/%s/brew-tools\n' "${TAP_USER}" "${TAP_REPO}"
