FROM ubuntu:24.04 AS builder


# --- Toolchain and build tools ---
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        gcc-mingw-w64-x86-64 \
        g++-mingw-w64-x86-64 \
        mingw-w64-x86-64-dev \
        mingw-w64-tools \
        python3 \
        python3-pip \
        python3-setuptools \
        python3-tomli \
        meson \
        ninja-build \
        pkg-config \
        autoconf \
        automake \
        libtool \
        bison \
        flex \
        git \
        wget \
        xz-utils \
        ca-certificates


ENV DEBIAN_FRONTEND=noninteractive
ENV HOST=x86_64-w64-mingw32
ENV PREFIX=/opt/mingw64

# --- meson cross file for building dependencies ---
COPY mingw64-cross.txt /opt/mingw64-cross.txt

# --- pkg-config crosswrapper ---
COPY HOST-pkg-config /usr/local/bin/x86_64-w64-mingw32-pkg-config

# --- Build zlib ---
# Origin: https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz
RUN cd /tmp && \
    wget -q https://cl1.gallium-cdn.com/dev/sources/mirror/zlib-1.3.1.tar.gz && \
    echo "9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23  zlib-1.3.1.tar.gz"| sha256sum -c && \
    tar xf zlib-1.3.1.tar.gz && \
    cd zlib-1.3.1 && \
    CHOST=${HOST} CC=${HOST}-gcc AR=${HOST}-ar RANLIB=${HOST}-ranlib \
        ./configure --static --prefix=${PREFIX} && \
    make -j$(nproc) && \
    make install && \
    rm -rf /tmp/zlib-*


# --- Build glib2 (pulls in libffi + pcre2 as subprojects) ---
# Origin: https://download.gnome.org/sources/glib/2.78/glib-2.78.3.tar.xz
RUN cd /tmp && \
    wget -q https://cl1.gallium-cdn.com/dev/sources/mirror/glib-2.78.3.tar.xz && \
    echo "609801dd373796e515972bf95fc0b2daa44545481ee2f465c4f204d224b2bc21  glib-2.78.3.tar.xz" | sha256sum -c && \
    tar xf glib-2.78.3.tar.xz && \
    cd glib-2.78.3 && \
    PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig \
    meson setup build \
        --cross-file=/opt/mingw64-cross.txt \
        --default-library=static \
        --prefix=${PREFIX} \
        -Dtests=false \
        -Dlibmount=disabled \
        -Dnls=disabled \
        -Dlibelf=disabled && \
    meson compile -C build -j$(nproc) && \
    meson install -C build && \
    rm -rf /tmp/glib-*


# --- Build GMP (needed by nettle) ---
# Origin: https://ftp.gnu.org/gnu/gmp/gmp-6.3.0.tar.xz
RUN cd /tmp && \
    wget -q https://cl1.gallium-cdn.com/dev/sources/mirror/gmp-6.3.0.tar.xz && \
    tar xf gmp-6.3.0.tar.xz && \
    echo "a3c2b80201b89e68616f4ad30bc66aee4927c3ce50e33929ca819d5c43538898  gmp-6.3.0.tar.xz" |sha256sum -c && \
    cd gmp-6.3.0 && \
    ./configure --host=${HOST} --prefix=${PREFIX} \
        --enable-static --disable-shared && \
    make -j$(nproc) && \
    make install && \
    rm -rf /tmp/gmp-*

# --- Build nettle (needed by gnutls) ---
# Origin: https://ftp.gnu.org/gnu/nettle/nettle-3.9.1.tar.gz
RUN cd /tmp && \
    wget -q https://cl1.gallium-cdn.com/dev/sources/mirror/nettle-3.9.1.tar.gz && \
    echo "ccfeff981b0ca71bbd6fbcb054f407c60ffb644389a5be80d6716d5b550c6ce3  nettle-3.9.1.tar.gz" | sha256sum -c && \
    tar xf nettle-3.9.1.tar.gz && \
    cd nettle-3.9.1 && \
    PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig \
    LDFLAGS="-L${PREFIX}/lib" CPPFLAGS="-I${PREFIX}/include" \
    ./configure --host=${HOST} --prefix=${PREFIX} \
        --enable-static --disable-shared \
        --disable-documentation && \
    make -j$(nproc) && \
    make install && \
    rm -rf /tmp/nettle-*


# --- Build libtasn1 (needed by gnutls) ---
# Origin: https://ftp.gnu.org/gnu/libtasn1/libtasn1-4.19.0.tar.gz
RUN cd /tmp && \
    wget -q https://cl1.gallium-cdn.com/dev/sources/mirror/libtasn1-4.19.0.tar.gz && \
    echo "1613f0ac1cf484d6ec0ce3b8c06d56263cc7242f1c23b30d82d23de345a63f7a  libtasn1-4.19.0.tar.gz" |sha256sum -c && \
    tar xf libtasn1-4.19.0.tar.gz && \
    cd libtasn1-4.19.0 && \
    ./configure --host=${HOST} --prefix=${PREFIX} \
        --enable-static --disable-shared && \
    make -j$(nproc) && \
    make install && \
    rm -rf /tmp/libtasn1-*


# --- Build static GnuTLS ---
# Origin: https://www.gnupg.org/ftp/gcrypt/gnutls/v3.8/gnutls-3.8.3.tar.xz
RUN cd /tmp && \
    wget -q https://cl1.gallium-cdn.com/dev/sources/mirror/gnutls-3.8.3.tar.xz && \
    echo "f74fc5954b27d4ec6dfbb11dea987888b5b124289a3703afcada0ee520f4173e  gnutls-3.8.3.tar.xz" | sha256sum -c && \
    tar xf gnutls-3.8.3.tar.xz && \
    cd gnutls-3.8.3 && \
    PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig \
    LDFLAGS="-L${PREFIX}/lib" CPPFLAGS="-I${PREFIX}/include" \
    ./configure --host=${HOST} --prefix=${PREFIX} \
        --enable-static --disable-shared \
        --with-included-unistring \
        --without-p11-kit \
        --without-idn \
        --without-tpm \
        --disable-tests \
        --disable-doc \
        --disable-tools \
        --disable-cxx \
        --disable-guile && \
    make -j$(nproc) && \
    make install && \
    rm -rf /tmp/gnutls-*



# --- Build curl ---
# Origin: https://curl.se/download/curl-8.7.1.tar.xz
RUN cd /tmp && \
    wget -q https://cl1.gallium-cdn.com/dev/sources/mirror/curl-8.7.1.tar.xz && \
    echo "6fea2aac6a4610fbd0400afb0bcddbe7258a64c63f1f68e5855ebc0c659710cd  curl-8.7.1.tar.xz" | sha256sum -c && \
    tar xf curl-8.7.1.tar.xz && \
    cd curl-8.7.1 && \
    PKG_CONFIG_PATH=${PREFIX}/lib/pkgconfig \
    LDFLAGS="-L${PREFIX}/lib" CPPFLAGS="-I${PREFIX}/include" \
    ./configure --host=${HOST} --prefix=${PREFIX} \
        --enable-static --disable-shared \
        --with-gnutls=${PREFIX} \
        --without-ssl \
        --without-libpsl \
        --without-brotli \
        --without-zstd \
        --without-libidn2 \
        --without-nghttp2 \
        --disable-ldap && \
    make -j$(nproc) && \
    make install && \
    rm -rf /tmp/curl-*


# --- Clone qemu ---
WORKDIR /build
RUN git clone --no-checkout https://github.com/qemu/qemu.git


# --- Pull patches for windows ---
WORKDIR /build/qemu
RUN git remote add ar7 https://cl1.gallium-cdn.com/dev/git/mirror/ar7.git
RUN git fetch ar7
RUN git checkout b2a62013938cc2dda33f6b04a3942950c6e1e392 # Stefan Weil's fork, v10.2.0-rc4
# Git expects a user email to perform a merge, even with --no-commit
RUN git config --global user.email "noreply@gallium.cloud"
RUN git merge --no-commit 2d3df8abca265c9bcc9e438d691d561592060998 # qemu v10.2.1

# --- Configure QEMU ---
WORKDIR /build/qemu/build
RUN ../configure \
        --cross-prefix=${HOST}- \
        --static \
        --target-list= \
        --disable-system \
        --disable-docs \
        --disable-guest-agent \
        --disable-guest-agent-msi \
        --disable-werror \
        --enable-strip \
        -Dtools=enabled \
        -Dgnutls=enabled \
        -Dnettle=enabled \
        -Dgcrypt=disabled \
        -Dsdl=disabled \
        -Dgtk=disabled \
        -Dcurl=enabled \
        -Dpixman=disabled \
        -Dzstd=disabled \
        -Dvnc=disabled \
        -Dusb_redir=disabled \
        -Dlibusb=disabled \
        -Dlibnfs=disabled \
        -Dlibssh=disabled \
        -Dbzip2=disabled \
        -Dlzfse=disabled \
        -Dlzo=disabled \
        -Dsnappy=disabled \
        -Drbd=disabled \
        -Dglusterfs=disabled \
        -Dcurses=disabled \
        -Diconv=disabled \
        -Dvirglrenderer=disabled \
        -Dxkbcommon=disabled \
        -Dcapstone=disabled \
        -Dslirp=disabled \
        -Dspice=disabled \
        -Dspice_protocol=disabled \
        --extra-cflags="-I${PREFIX}/include" \
        --extra-ldflags="-L${PREFIX}/lib"

# --- Build qemu-img ---
RUN ninja qemu-img.exe

FROM scratch

COPY --from=builder /build/qemu/build/qemu-img.exe /qemu-img.exe

