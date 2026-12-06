#!/bin/sh
# Both Flutter jobs use Linux-hosted native build hooks.
# clang / lld / llvm: pdfrx の pdfium_dart のビルドフック(native_toolchain_c は Linux で clang を探す、D-844)。
set -eu
install_deps() {
  apt-get -o Acquire::Retries=3 -o Acquire::http::No-Cache=true -o APT::Update::Error-Mode=any update -qq &&
    apt-get -o Acquire::Retries=3 -o Acquire::http::No-Cache=true install -y -qq --no-install-recommends pkg-config libgtk-3-dev clang lld llvm "$@"
}
# A security update can replace a package between fetching its index and .deb.
install_deps "$@" || install_deps "$@"
