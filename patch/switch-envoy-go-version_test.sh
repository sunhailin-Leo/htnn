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

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work_dir=$(mktemp -d)
trap 'rm -rf "$work_dir"' EXIT

mkdir -p "$work_dir/api" "$work_dir/plugins" "$work_dir/patch"
cp "$repo_root/api/go.mod" "$work_dir/api/go.mod"
cp "$repo_root/plugins/go.mod" "$work_dir/plugins/go.mod"
cp "$repo_root/patch/switch-envoy-go-version.sh" "$work_dir/patch/"

pushd "$work_dir" >/dev/null
./patch/switch-envoy-go-version.sh 1.38.0

for envoy_version in 1.39.0 1.40.0 1.40.2; do
    ./patch/switch-envoy-go-version.sh "$envoy_version"
    ./patch/switch-envoy-go-version.sh "$envoy_version"

    for go_mod in api/go.mod plugins/go.mod; do
        test "$(grep -c '^replace github.com/envoyproxy/envoy ' "$go_mod")" -eq 1
        grep -qxF "replace github.com/envoyproxy/envoy => github.com/envoyproxy/envoy v$envoy_version" "$go_mod"
        test "$(grep -cxF 'require github.com/envoyproxy/go-control-plane/contrib v1.36.0' "$go_mod")" -eq 1
    done
done

./patch/switch-envoy-go-version.sh 1.32.0
for go_mod in api/go.mod plugins/go.mod; do
    test "$(grep -c '^replace github.com/envoyproxy/envoy ' "$go_mod" || true)" -eq 0
    test "$(grep -c '^require github.com/envoyproxy/go-control-plane/contrib ' "$go_mod" || true)" -eq 0
done
popd >/dev/null
