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

ARG GO_BUILD_BASE_IMAGE=golang:1.22-bullseye
ARG PROXY_BASE_IMAGE=envoyproxy/envoy:contrib-v1.32.0
# hadolint ignore=DL3006
FROM ${GO_BUILD_BASE_IMAGE} AS builder
ARG ENVOY_SDK_VERSION=1.32.0
ARG ENVOY_API_VERSION=1.32
ENV GOMODCACHE=/go/pkg/mod

WORKDIR /htnn
COPY go.work common.mk ./
COPY api/ api/
COPY types/ types/
COPY plugins/ plugins/
COPY patch/ patch/

RUN --mount=type=cache,target=/go/pkg/mod --mount=type=cache,target=/root/.cache/go-build \
    go work edit -dropuse=./controller -dropuse=./e2e -dropuse=./site -dropuse=./tools && \
    ./patch/switch-envoy-go-version.sh "$ENVOY_SDK_VERSION" && \
    sdk_version=$(go list -m -f '{{if .Replace}}{{.Replace.Version}}{{else}}{{.Version}}{{end}}' github.com/envoyproxy/envoy) && \
    printf 'Envoy SDK: %s (expected v%s)\n' "$sdk_version" "$ENVOY_SDK_VERSION" && \
    test "$sdk_version" = "v$ENVOY_SDK_VERSION" && \
    if [ "$ENVOY_SDK_VERSION" = 1.29.5 ]; then bash patch/backport-envoy-go-callback-race.sh; fi && \
    go version && \
    make -C plugins build-so-local

# hadolint ignore=DL3006
FROM ${PROXY_BASE_IMAGE}
COPY --from=builder /htnn/plugins/libgolang.so /etc/libgolang.so
COPY etc/demo.yaml /etc/htnn-demo.yaml
CMD ["envoy", "-c", "/etc/htnn-demo.yaml"]
