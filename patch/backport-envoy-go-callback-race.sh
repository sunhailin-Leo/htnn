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

# Run from the workspace root after selecting the v1.29.5 SDK.
sdk=github.com/envoyproxy/envoy
version=v1.29.5
if [[ $(go list -m -f '{{with .Replace}}{{.Version}}{{end}}' "$sdk") != "$version" ]]; then
    echo "The callback race backport requires the $version SDK replacement" >&2
    exit 1
fi

go mod download "$sdk@$version"
patched_sdk=$(mktemp -d)
cp -R "$(go env GOMODCACHE)/$sdk@$version/." "$patched_sdk"
chmod -R u+w "$patched_sdk"
git -C "$patched_sdk" apply "$PWD/patch/envoy/1.29.5/fix-go-http-callback-race.patch"
go work edit -replace "$sdk=$patched_sdk"
