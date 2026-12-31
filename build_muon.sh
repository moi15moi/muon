#!/bin/bash

LIBARCHIVE_VERSION=3.8.12
LIBARCHIVE_SHA256=eee4c0cd98fd69ca77fa1d8aaca8fc5ecbb93551f3f577ab4fa81cee86faa950

CURL_VERSION=8.24.0
CURL_SHA256=fc2186817a3966cc99567da5d7284bcd5ed0538d654a634f666ebeeeebe4b174

download_and_extract() {
    local url="$1"
    local sha256="$2"
    local archive="${url##*/}"

    echo "Downloading and extracting ${archive}..."
    wget -O "$archive" "$url"
    echo "$sha256  $archive" | sha256sum -c -
    tar -xf "$archive"
    rm "$archive"
}

run_configure() {
    if ! ./configure "$@"; then
        echo "configure failed! Showing config.log:"
        cat config.log
        exit 1
    fi
}

build_libarchive() {
    echo "Building libarchive..."
    cd "$BUILD_DIR"

    download_and_extract \
        "https://github.com/libarchive/libarchive/releases/download/v${LIBARCHIVE_VERSION}/libarchive-${LIBARCHIVE_VERSION}.tar.xz" \
        "$LIBARCHIVE_SHA256"

    cd "libarchive-${LIBARCHIVE_VERSION}"

    # muon only extracts archives, so only keep the common decompressors.
    run_configure --prefix="$PREFIX" \
                  --enable-static \
                  --disable-shared \
                  --disable-bsdtar \
                  --disable-bsdcat \
                  --disable-bsdcpio \
                  --disable-bsdunzip \
                  --disable-xattr \
                  --disable-acl \
                  --with-zlib \
                  --with-bz2lib \
                  --with-lzma \
                  --with-zstd \
                  --without-iconv \
                  --without-libb2 \
                  --without-lz4 \
                  --without-lzo2 \
                  --without-cng \
                  --without-mbedtls \
                  --without-nettle \
                  --without-openssl \
                  --without-xml2 \
                  --without-expat

    make
    make install
}

build_libcurl() {
    echo "Building libcurl..."
    cd "$BUILD_DIR"

    download_and_extract \
        "https://github.com/curl/curl/releases/download/curl-${CURL_VERSION//./_}/curl-${CURL_VERSION}.tar.xz" \
        "$CURL_SHA256"

    cd "curl-${CURL_VERSION}"

    run_configure --prefix="$PREFIX" \
                  --enable-static \
                  --disable-shared \
                  --disable-dependency-tracking \
                  --with-schannel \
                  --with-zlib \
                  --without-brotli \
                  --without-zstd \
                  --without-libidn2 \
                  --without-libpsl \
                  --without-libssh2 \
                  --without-nghttp2 \
                  --disable-dict \
                  --disable-docs \
                  --disable-file \
                  --disable-ftp \
                  --disable-gopher \
                  --disable-imap \
                  --disable-ipfs \
                  --disable-ldap \
                  --disable-manual \
                  --disable-mqtt \
                  --disable-pop3 \
                  --disable-rtsp \
                  --disable-smtp \
                  --disable-telnet \
                  --disable-tftp

    make
    make install
}

build_muon() {
    echo "Building muon..."
    cd "$SCRIPT_DIR"

    local build="$BUILD_DIR/muon"

    ./bootstrap.sh "$build"

    "$build/muon-bootstrap" setup \
        -Dprefix="$PREFIX" \
        -Dbuildtype=release \
        -Dstatic=true \
        -Dlibarchive=enabled \
        -Dlibcurl=enabled \
        -Dlibpkgconf=disabled \
        -Dtracy=disabled \
        -Dnative_backtrace=disabled \
        -Ddocs=disabled \
        -Dman-pages=disabled \
        -Dmeson-docs=disabled \
        -Dmeson-tests=disabled \
        -Dwrap_mode=nofallback \
        "$build"
    "$build/muon-bootstrap" -C "$build" samu
    "$build/muon-bootstrap" -C "$build" install
}

main() {
    # If an error occurs, stop the script
    set -eu

    # Base directory (where the script is located)
    SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

    # Build directory
    BUILD_DIR="$SCRIPT_DIR/build_muon"
    rm -rf "$BUILD_DIR"
    mkdir "$BUILD_DIR"

    # Configure dependencies build path
    ABS_BUILD_PATH=$(realpath "$BUILD_DIR")

    # PKG_CONFIG configuration
    export PKG_CONFIG_PATH="$ABS_BUILD_PATH/usr/local/lib/pkgconfig"

    PREFIX="$ABS_BUILD_PATH/usr/local"

    # Configure CC/CXX on msys2 on clang system.
    # Otherwise, it use gcc/g++
    if [ -n "${MSYSTEM-}" ]; then
        case "$MSYSTEM" in
            CLANG64|CLANGARM64)
                export CC=clang
                export CXX=clang++
                ;;
        esac
    fi

    # Build
    echo "--------------------------------------------------------------"
    build_libarchive
    echo "--------------------------------------------------------------"
    build_libcurl
    echo "--------------------------------------------------------------"
    build_muon
}

main
