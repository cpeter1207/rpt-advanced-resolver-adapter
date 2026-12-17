#!/bin/sh
# Build the release source archive's Debian packages and check the actual SDK/runtime.
set -eu
root=$(pwd -P)
test "$#" = 1
source_archive=$1
arch=$(dpkg --print-architecture)
multiarch=$(dpkg-architecture -qDEB_HOST_MULTIARCH)
version=$(dpkg-parsechangelog -S Version)
package_dir="$root/build/debian-source"
mkdir -p "$package_dir"
work=$(mktemp -d "$root/build/package-work.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/source" "$work/runtime" "$work/sdk"
tar -xzf "$source_archive" -C "$work/source" --strip-components=1
# Each platform's required tests ran before packaging. This builds ordinary
# release artifacts and exercises their extracted ABI without repeating the suite.
(
    cd "$work/source"
    export DEB_BUILD_OPTIONS=nocheck
    dpkg-buildpackage -b -us -uc
)
set -- "$work"/*.deb
test "$#" = 3
for package in librptadv-system-resolver1 librptadv-system-resolver-dev librptadv-system-resolver1-dbgsym; do
    file="$work/${package}_${version}_${arch}.deb"
    test -f "$file"
    test "$(dpkg-deb -f "$file" Package)" = "$package"
    test "$(dpkg-deb -f "$file" Version)" = "$version"
    test "$(dpkg-deb -f "$file" Architecture)" = "$arch"
done
runtime="$work/librptadv-system-resolver1_${version}_${arch}.deb"
dev="$work/librptadv-system-resolver-dev_${version}_${arch}.deb"
debug="$work/librptadv-system-resolver1-dbgsym_${version}_${arch}.deb"
for companion in "$dev" "$debug"; do
    dpkg-deb -f "$companion" Depends | grep -F "librptadv-system-resolver1 (= $version)"
done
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
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror \
    -I"$work/sdk/usr/include/rptadv-system-resolver" "$work/source/tests/abi_smoke.c" "$work/source/tests/dns_fixture.c" -Wl,--export-dynamic-symbol=res_query -ldl -o "$work/abi_smoke"
"$work/abi_smoke" "$lib"
cp "$runtime" "$dev" "$debug" "$package_dir/"
(cd "$package_dir" && sha256sum "${runtime##*/}" "${dev##*/}" "${debug##*/}")
