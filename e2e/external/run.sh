#!/usr/bin/env bash
# Copyright The HTNN Authors.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

set -euo pipefail

: "${ENVOY_API_VERSION:?Set the Envoy build tag suffix}"
: "${ENVOY_SDK_VERSION:?Set the full Envoy SDK version}"
: "${BUILD_IMAGE:?Set the Linux Go builder image}"
: "${PROXY_IMAGE:?Set the Envoy runtime image}"

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
scratch=$(mktemp -d)
container=
cleanup() {
    local status=$?
    if [[ -n $container ]]; then
        if ((status != 0)); then docker logs "$container" >&2 || true; fi
        docker rm -f "$container" >/dev/null || true
    fi
    rm -rf "$scratch"
}
trap cleanup EXIT

docker build --file e2e/external/Dockerfile --iidfile "$scratch/image" \
    --build-arg "GO_BUILD_BASE_IMAGE=$BUILD_IMAGE" --build-arg "PROXY_BASE_IMAGE=$PROXY_IMAGE" \
    --build-arg "ENVOY_API_VERSION=$ENVOY_API_VERSION" --build-arg "ENVOY_SDK_VERSION=$ENVOY_SDK_VERSION" .
image=$(cat "$scratch/image")
envoy_version=$(docker run --rm --entrypoint envoy "$image" --version)
printf '%s\n' "$envoy_version"
if [[ $ENVOY_API_VERSION != dev && $envoy_version != */"$ENVOY_SDK_VERSION"/* &&
    $envoy_version != */"$ENVOY_SDK_VERSION"-contrib/* ]]; then
    echo "Expected the Envoy runtime to match SDK $ENVOY_SDK_VERSION" >&2
    exit 1
fi
container=$(docker run -d -p 127.0.0.1::10000 -p 127.0.0.1::9998 "$image")
admin=$(docker port "$container" 9998/tcp)
listener=$(docker port "$container" 10000/tcp)

# Docker can publish the port before Envoy binds it, causing a refused or reset connection.
echo "Waiting for the Envoy admin endpoint"
curl --fail --silent --show-error --max-time 3 --retry 15 --retry-all-errors --retry-delay 1 --retry-max-time 30 \
    "http://$admin/ready" >/dev/null

# The Lua filter echoes the request only after the Go plugin has added the configured header.
echo "Checking the HTTP response from the HTNN demo plugin"
body='HTNN external Envoy E2E'
status=$(curl --silent --show-error --max-time 5 --data-binary "$body" \
    --dump-header "$scratch/headers" --output "$scratch/body" --write-out '%{http_code}' "http://$listener/")
if [[ $status != 200 ]] || ! printf '%s' "$body" | cmp -s - "$scratch/body" || \
    ! tr -d '\r' < "$scratch/headers" | grep -Eix 'resp-tom: hello,[[:blank:]]*'; then
    echo "Unexpected response from HTNN on Envoy $ENVOY_SDK_VERSION" >&2
    cat "$scratch/headers" "$scratch/body" >&2
    exit 1
fi
