# shellcheck shell=bash
# Vendored serpantinum-accel binary (decoupled from iNiR).
# INIR_ACCEL may still override the binary path.
_ACCEL_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd -P)"
INIR_ACCEL="${INIR_ACCEL:-${_ACCEL_ROOT}/bin/serpantinum-accel}"
