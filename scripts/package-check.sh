#!/bin/sh
# Ordinary Debian build and a separate exact extracted SDK/runtime smoke.
set -eu
root=$(pwd -P)
arch=$(dpkg --print-architecture)
multiarch=$(dpkg-architecture -qDEB_HOST_MULTIARCH)
package_dir="$root/build/packages"
mkdir -p "$package_dir"
work=$(mktemp -d "$package_dir/work.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/source" "$work/runtime" "$work/sdk"
cp -R Cargo.lock Cargo.toml COPYING debian rust tests "$work/source/"
# platform-verify has already tested these exact inputs. Keep the package
# build's normal dependency checks and verify the result from both split .debs.
(
    cd "$work/source"
    export DEB_BUILD_OPTIONS=nocheck
    dpkg-buildpackage -b -us -uc
)
set -- "$work"/librptadv-system-resolver1_*_"$arch".deb
test "$#" = 1 && test -f "$1"
runtime="$1"
set -- "$work"/librptadv-system-resolver-dev_*_"$arch".deb
test "$#" = 1 && test -f "$1"
dev="$1"
version=$(dpkg-deb -f "$runtime" Version)
test "$(dpkg-deb -f "$dev" Version)" = "$version"
dpkg-deb -f "$dev" Depends | grep -F "librptadv-system-resolver1 (= $version)"
dpkg-deb -x "$runtime" "$work/runtime"
dpkg-deb -x "$runtime" "$work/sdk"
dpkg-deb -x "$dev" "$work/sdk"
path="usr/lib/$multiarch"
lib="$work/sdk/$path/librptadv_resolver_adapter.so.1"
test -f "$lib" && test ! -L "$lib"
test ! -e "$work/runtime/$path/librptadv_resolver_adapter.so"
test "$(readlink "$work/sdk/$path/librptadv_resolver_adapter.so")" = librptadv_resolver_adapter.so.1
readelf -d "$lib" | grep -F 'Library soname: [librptadv_resolver_adapter.so.1]'
test "$(nm -D --defined-only "$lib" | awk '$2 == "T" {print $3}')" = rptadv_resolver_adapter_descriptor_v1
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror -I"$work/sdk/usr/include/rptadv-system-resolver" tests/abi_smoke.c tests/dns_fixture.c -Wl,--export-dynamic-symbol=res_query -ldl -o "$work/abi_smoke"
"$work/abi_smoke" "$lib"
cp "$runtime" "$dev" "$package_dir/"
sha256sum "$package_dir/${runtime##*/}" "$package_dir/${dev##*/}"
