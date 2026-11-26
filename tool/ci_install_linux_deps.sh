#!/bin/sh
# Both Flutter jobs use Linux-hosted native build hooks.
set -eu
install_deps() {
  apt-get -o Acquire::Retries=3 -o Acquire::http::No-Cache=true -o APT::Update::Error-Mode=any update -qq &&
    apt-get -o Acquire::Retries=3 -o Acquire::http::No-Cache=true install -y -qq --no-install-recommends pkg-config libgtk-3-dev "$@"
}
# A security update can replace a package between fetching its index and .deb.
install_deps "$@" || install_deps "$@"
