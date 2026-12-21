#!@shell@
# shellcheck shell=bash
set -eu
BIN=@out@/libexec/geopulse/geopulse-backend

# Loopback unless the deployment says otherwise, in both modes below.
export QUARKUS_HTTP_HOST="${QUARKUS_HTTP_HOST:-127.0.0.1}"

if [ "$#" -eq 0 ]; then
  # Match upstream's default native-image GC tuning; NATIVE_IMAGE_OPTS
  # replaces the defaults, while NATIVE_IMAGE_OPTS_EXTRA appends to them.
  # Both hold flag lists, so word splitting is intended.
  GEOPULSE_BACKEND_NATIVE_IMAGE_OPTS_DEFAULT="${GEOPULSE_BACKEND_NATIVE_IMAGE_OPTS_DEFAULT:--XX:MaximumHeapSizePercent=70 -XX:MaxNewSize=33554432 -XX:MaxHeapFree=8388608 -XX:+ExitOnOutOfMemoryError}"
  # shellcheck disable=SC2086
  exec "$BIN" ${NATIVE_IMAGE_OPTS:-$GEOPULSE_BACKEND_NATIVE_IMAGE_OPTS_DEFAULT} ${NATIVE_IMAGE_OPTS_EXTRA:-}
fi

# With arguments the binary runs a one-off command, typically next to a running
# service; an ephemeral port keeps it off the service's listener.
exec "$BIN" -Dquarkus.http.port=0 "$@"
