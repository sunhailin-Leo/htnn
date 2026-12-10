# HTNN

**Builds**

[![test](https://github.com/mosn/htnn/actions/workflows/test.yml/badge.svg)](https://github.com/mosn/htnn/actions/workflows/test.yml)

**Code quality**

[![coverage](https://codecov.io/gh/mosn/htnn/branch/main/graph/badge.svg)](https://codecov.io/gh/mosn/htnn)
[![go report card](https://goreportcard.com/badge/github.com/mosn/htnn)](https://goreportcard.com/report/github.com/mosn/htnn)

---

HTNN (Hyper Trust-Native Network) is Ant Group's internally developed cloud-native cross-layer networking solution, based on Envoy and Istio, and support extending via Go runtime. HTNN architecturally embraces cloud-native standards, supports multi-cluster management and flexible scalability. As a result, it has an ecosystem that supports high development efficiency. By open sourcing HTNN, Ant Group hopes that the community can share its product capabilities and work together to build advanced network products.

## Documentation

* [Introduction](https://github.com/mosn/htnn/blob/main/site/content/en/docs/getting-started/introduction.md)
* [Quick Start](https://github.com/mosn/htnn/blob/main/site/content/en/docs/getting-started/quick_start.md)
* [Get Involved](https://github.com/mosn/htnn/blob/main/site/content/en/docs/developer-guide/get_involved.md)

If you want to extend Envoy via Go, you can consider using the dataplane of HTNN only. Please read the documentation:

* [Dataplane Support](https://github.com/mosn/htnn/blob/main/site/content/en/docs/developer-guide/dataplane_support.md)

## Multi-Version Envoy & Go Support

HTNN supports multiple Envoy versions through a build tag mechanism. The data plane Go code can be compiled into a shared library targeting different Envoy versions.

### Supported Versions

| Envoy Version | Build Tag | Min Go Version | Envoy SDK (replace in go.mod) |
|---------------|-----------|----------------|-------------------------------|
| dev (fixed snapshot) | `envoydev` | 1.24.6 | `v1.38.0` |
| 1.40 (external data plane only) | `envoy1.40` | 1.25 | `v1.40.2` |
| 1.39 (external data plane only) | `envoy1.39` | 1.25 | `v1.39.0` |
| 1.38          | `envoy1.38` | 1.24.6 | `v1.38.0` |
| 1.37          | `envoy1.37` | 1.24.6 | `v1.37.2` |
| 1.36          | `envoy1.36` | 1.23   | `v1.36.6` |
| 1.35          | `envoy1.35` | 1.22   | `v1.35.3` |
| 1.32 (default)| _(none)_   | 1.22   | `v1.32.0` (already in go.mod) |
| 1.31          | `envoy1.31` | 1.22   | `v1.31.x` |
| 1.29          | `envoy1.29` | 1.22   | `v1.29.x` |

### For External Users (importing HTNN as a module)

Use an HTNN revision that supports the target Envoy version.

#### Step 1: Set the Envoy SDK in your project's `go.mod`

```go.mod
go 1.25.0

require github.com/envoyproxy/go-control-plane/contrib v1.36.0
replace github.com/envoyproxy/envoy => github.com/envoyproxy/envoy v1.40.2
```

#### Step 2: Compile with the corresponding build tag

```bash
# For Envoy 1.40 (Go 1.25 and a glibc-compatible Linux builder)
CGO_ENABLED=1 go build -tags so,envoy1.40 --buildmode=c-shared -o libgolang.so .

# For default version (1.32), no extra tag needed:
CGO_ENABLED=1 go build -tags so --buildmode=c-shared -o libgolang.so .

# For older versions:
CGO_ENABLED=1 go build -tags so,envoy1.29 --buildmode=c-shared -o libgolang.so .
```

### For HTNN Developers (working within this repo)

If you are developing HTNN itself, use the convenience script:

```bash
# Switch SDK version (updates the Envoy replace in api/go.mod and plugins/go.mod)
./patch/switch-envoy-go-version.sh 1.40.2

# Build the shared library in a Linux environment with compatible glibc
ENVOY_API_VERSION=1.40 make -C plugins build-so-local

# Run tests
ENVOY_API_VERSION=1.40 make -C api unit-test
```

> **Note**: `switch-envoy-go-version.sh` is only for use within the HTNN repo. It changes `api/go.mod` and `plugins/go.mod`; use it from a clean worktree. External users should directly edit their own `go.mod`.

### Go Version Requirements

- **Envoy 1.29 ~ 1.35**: Go 1.22+
- **Envoy 1.36.6**: Go 1.23+
- **Envoy 1.37 ~ 1.38**: Go 1.24.6+ (enforced by Envoy's `go.mod`)
- **Envoy 1.39 ~ 1.40**: Go 1.25+ (enforced by Envoy's `go.mod`)

### CI Test Matrix

The CI runs tests across multiple Go and Envoy version combinations:

- **Go versions**: 1.22, 1.23, 1.24, 1.25, 1.26, 1.27
- **Envoy versions**: 1.29, 1.31, 1.32, 1.35, 1.36, 1.37, 1.38, 1.39, 1.40, dev
- Incompatible combinations (e.g., Go 1.22 + Envoy 1.37) are automatically excluded.

The `e2e-test` jobs run the Kubernetes and Helm deployment suite with the bundled Istio 1.21.3 data plane. The `external-envoy-e2e` jobs build the HTNN shared library, load `etc/demo.yaml` in Envoy contrib, and verify the plugin header and body in a real HTTP response. The external matrix pins one SDK and runtime pair per supported Envoy minor. The `dev` row tests the `envoydev` build tag with the fixed Envoy 1.38.0 SDK and runtime.

To run the external Envoy 1.40.2 test from the repository root:

```bash
docker build -t htnn-go1.25-jammy:local -f tools/Dockerfile.go1.25-jammy .
ENVOY_API_VERSION=1.40 ENVOY_SDK_VERSION=1.40.2 \
  BUILD_IMAGE=htnn-go1.25-jammy:local PROXY_IMAGE=envoyproxy/envoy:contrib-v1.40.2 \
  bash e2e/external/run.sh
```

### Adding Support for Future Envoy Versions

When a new Envoy version is released:

1. **Check API compatibility**: Compare `contrib/golang/common/go/api/filter.go` between the new version and the current latest supported version. If the Go SDK API is unchanged, the existing build tag code path can be reused.

2. **Add the build tag** (if API is unchanged, add to existing tag list):
    - `api/pkg/filtermanager/api/api_latest.go`: add the new tag
    - `api/pkg/filtermanager/api_impl_latest.go`: add the new tag
    - `api/pkg/filtermanager/api/api_131_132.go`: exclude the new tag
    - `api/pkg/filtermanager/api_impl_131_132.go`: exclude the new tag
    - Check the version-specific files such as `api_ssl_138.go`, `api_impl_138.go`, and `api_impl_pre138.go`; a newer version must select exactly one implementation.

3. **Update scripts and CI**:
    - `patch/switch-envoy-go-version.sh`: add the released version to the supported version list
    - `.github/workflows/test.yml`: add the version to the integration and external E2E matrices with its required Go builder and runtime image

4. **Update documentation**:
   - `site/content/en/docs/developer-guide/dataplane_support.md`
   - `site/content/zh-hans/docs/developer-guide/dataplane_support.md`
   - This `README.md`

5. **If there ARE breaking API changes**: Create new version-specific files (e.g., `api_impl_135_138.go` with a dedicated build tag range) following the pattern of existing compatibility layers.

### Compatibility Notes

- The **default version** in `go.mod` remains **1.32**. Users targeting other versions must use `replace` + build tags.
- Envoy 1.35 ~ 1.39 share the **same Go SDK API** (confirmed by file-level comparison). They use a common code path.
- Envoy 1.40 uses the existing Go SDK compatibility layer for external data planes. CI pairs SDK `v1.40.2` with `envoyproxy/envoy:contrib-v1.40.2` and a Go 1.25 builder on Ubuntu 22.04. Use matching SDK and runtime patch versions.
- Envoy 1.39 support applies only to an externally managed `envoyproxy/envoy:contrib-v1.39.0` data plane and a shared library built with Go 1.25 in a glibc-compatible environment. The default Istio 1.21.3 data plane image, Helm charts, and controller are not upgraded or validated for Envoy 1.39.
- To diagnose an external 1.39 build, verify the Go version, Envoy SDK replace, `envoy1.39` tag, target architecture, builder glibc version, and Envoy startup logs together. The SDK and runtime image must use the same Envoy patch version.
- Running a newer-Envoy-only interface on an older Envoy will trigger the compatibility layer, which logs an error and returns a null value.


## Thanks

**HTNN** would not be possible without the valuable open-source work of projects in the community. We would like to extend a special thank-you to:

* [Envoy](https://www.envoyproxy.io).
* [Istio](https://istio.io).
