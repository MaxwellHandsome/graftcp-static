#!/usr/bin/env bash
set -euo pipefail

version="${1:?usage: scripts/build-release-packages.sh VERSION TARGET PACKAGE_ARCH [CROSS_COMPILE]}"
target="${2:?usage: scripts/build-release-packages.sh VERSION TARGET PACKAGE_ARCH [CROSS_COMPILE]}"
package_arch="${3:?usage: scripts/build-release-packages.sh VERSION TARGET PACKAGE_ARCH [CROSS_COMPILE]}"
cross_compile="${4:-}"

package_version="${version#v}"
dist_dir="${DIST_DIR:-dist}"
pkgroot="build/package-root"
package_formats="${PACKAGE_FORMATS:-tar.gz,deb,rpm}"
build_static="${STATIC:-0}"

rm -rf "$pkgroot" "$dist_dir"
mkdir -p "$pkgroot/usr/bin" "$pkgroot/usr/share/doc/graftcp/doc" "$pkgroot/usr/share/doc/graftcp/examples" "$dist_dir"

make clean
make_args=(VERSION="$version")
if [[ -n "$cross_compile" ]]; then
	make_args+=(CROSS_COMPILE="$cross_compile")
fi
if [[ -n "${CC:-}" ]]; then
	make_args+=(CC="$CC")
fi
if [[ -n "${CXX:-}" ]]; then
	make_args+=(CXX="$CXX")
fi
if [[ -n "${AR:-}" ]]; then
	make_args+=(AR="$AR")
fi
if [[ -n "${TARGET_GOOS:-}" ]]; then
	make_args+=(TARGET_GOOS="$TARGET_GOOS")
fi
if [[ "$build_static" == "1" ]]; then
	make_args+=(GO_LDFLAGS='-s -w -linkmode external -extldflags "-static"')
fi
make "${make_args[@]}" all

install -m 0755 local/graftcp "$pkgroot/usr/bin/graftcp"
ln -s graftcp "$pkgroot/usr/bin/mgraftcp"
install -m 0644 COPYING README.md README.zh-CN.md CHANGELOG.md "$pkgroot/usr/share/doc/graftcp/"
install -m 0644 doc/*.md "$pkgroot/usr/share/doc/graftcp/doc/"
install -m 0644 example-graftcp.conf "$pkgroot/usr/share/doc/graftcp/examples/graftcp.conf"
install -m 0644 example-mgraftcp.conf "$pkgroot/usr/share/doc/graftcp/examples/mgraftcp.conf"
install -m 0644 example-blacklist-ip.txt "$pkgroot/usr/share/doc/graftcp/examples/blacklist-ip.txt"
install -m 0644 example-whitelist-ip.txt "$pkgroot/usr/share/doc/graftcp/examples/whitelist-ip.txt"

IFS=',' read -r -a formats <<< "$package_formats"
for fmt in "${formats[@]}"; do
	case "$fmt" in
		tar.gz)
			tar -C "$pkgroot" -czf "$dist_dir/graftcp_${version}_${target}.tar.gz" .
			;;
		deb)
			PACKAGE_VERSION="$package_version" PACKAGE_ARCH="$package_arch" \
				nfpm package --config packaging/nfpm.yaml --packager deb \
				--target "$dist_dir/graftcp_${version}_${target}.deb"
			;;
		rpm)
			PACKAGE_VERSION="$package_version" PACKAGE_ARCH="$package_arch" \
				nfpm package --config packaging/nfpm.yaml --packager rpm \
				--target "$dist_dir/graftcp_${version}_${target}.rpm"
			;;
		*)
			echo "unsupported package format: $fmt" >&2
			exit 1
			;;
	esac
done
