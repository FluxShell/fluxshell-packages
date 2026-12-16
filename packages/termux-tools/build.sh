TERMUX_PKG_HOMEPAGE=https://termux.dev/
TERMUX_PKG_DESCRIPTION="Basic system tools for FluxShell"
TERMUX_PKG_LICENSE="GPL-3.0"
TERMUX_PKG_MAINTAINER="@termux"
TERMUX_PKG_GENERATE_REPOLOGY_METADATA=false
TERMUX_PKG_VERSION="1.46.0+really1.45.0"
TERMUX_PKG_REVISION=17
TERMUX_PKG_SRCURL="https://github.com/termux/termux-tools/archive/refs/tags/v1.45.0.tar.gz"
TERMUX_PKG_SHA256=1ae29b1b875d95cc626dae323b45a2ace759969862d96094b2fa6d13bffe20d2
TERMUX_PKG_ESSENTIAL=true
#TERMUX_PKG_AUTO_UPDATE=true
TERMUX_PKG_UPDATE_TAG_TYPE="newest-tag"
TERMUX_PKG_BREAKS="termux-keyring (<< 1.9)"
TERMUX_PKG_CONFLICTS="procps (<< 3.3.15-2)"
TERMUX_PKG_SUGGESTS="termux-api"

# Some of these packages are not dependencies and used only to ensure
# that core packages are installed after upgrading (we removed busybox
# from essentials).
TERMUX_PKG_DEPENDS="bzip2, coreutils, curl, dash, diffutils, findutils, gawk, grep, gzip, less, procps, psmisc, sed, tar, termux-am (>= 0.8.0), termux-am-socket (>= 1.5.0), termux-core, termux-exec, util-linux, xz-utils, dialog"

# Optional packages that are distributed as part of bootstrap archives.
TERMUX_PKG_RECOMMENDS="ed, dos2unix, inetutils, net-tools, patch, unzip"

termux_step_pre_configure() {
    # FluxShell independent Android environment.
    export TERMUX_APP_PACKAGE="com.fluxshell"
    export TERMUX_BASE_DIR="/data/data/com.fluxshell/files"
    export TERMUX_PREFIX="/data/data/com.fluxshell/files/usr"
    export TERMUX_ANDROID_HOME="/data/data/com.fluxshell/files/home"
    export TERMUX_CACHE_DIR="/data/data/com.fluxshell/cache"

    echo "FLUXSHELL CONFIGURE PREFIX: $TERMUX_PREFIX"
	autoreconf -vfi
}

termux_step_post_make_install() {
    # Reject incorrect runtime paths before packaging.
    local file
    for file in         bin/login         bin/chsh         etc/profile.d/init-termux-properties.sh         etc/termux-login.sh         etc/motd.sh
    do
        if [ ! -f "$TERMUX_PREFIX/$file" ]; then
            termux_error_exit "Missing FluxShell runtime file: $file"
        fi

        if grep -Fq '/data/data/com.termux/' "$TERMUX_PREFIX/$file"; then
            termux_error_exit "Legacy Android path detected: $file"
        fi

        echo "FLUXSHELL PATH QA PASSED: $file"
    done


    test "$TERMUX_PREFIX" = "/data/data/com.fluxshell/files/usr" ||
        termux_error_exit "Unexpected prefix"

    install -m755 "$TERMUX_PKG_BUILDER_DIR/fluxshell-pkg.sh" \
        "$TERMUX_PREFIX/bin/pkg"

    install -m755 "$TERMUX_PKG_BUILDER_DIR/fluxshell-change-repo.sh" \
        "$TERMUX_PREFIX/bin/termux-change-repo"

    rm -rf -- "$TERMUX_PREFIX/etc/termux/mirrors"

    TERMUX_PKG_CONFFILES="$(awk \
        '!/(^|\/)etc\/termux\/mirrors(\/|$)/' \
        "$TERMUX_PKG_BUILDDIR/conffiles")"

    sed -i 's|/data/data/com\.termux/|/data/data/com.fluxshell/|g' \
        "$TERMUX_PREFIX/share/examples/termux/termux.properties"

    bash -n "$TERMUX_PREFIX/bin/pkg"
    bash -n "$TERMUX_PREFIX/bin/termux-change-repo"

    install -m755 "$TERMUX_PKG_BUILDER_DIR/fluxshell-ssh.sh" "$TERMUX_PREFIX/bin/flux-ssh"
    sh -n "$TERMUX_PREFIX/bin/flux-ssh"
    echo "FLUX-SSH: READY"

    install -m644 "$TERMUX_PKG_BUILDER_DIR/fluxshell-motd" "$TERMUX_PREFIX/etc/motd"
    install -m755 "$TERMUX_PKG_BUILDER_DIR/fluxshell-motd.sh" "$TERMUX_PREFIX/etc/motd.sh"
    bash -n "$TERMUX_PREFIX/etc/motd.sh"
    echo "FLUXSHELL GREETING: READY"

    echo "FLUXSHELL PKG: READY"
    echo "UPSTREAM MIRRORS: REMOVED"

}

termux_step_create_debscripts() {
    :
}
