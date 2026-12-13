TERMUX_PKG_HOMEPAGE=https://github.com/termux
TERMUX_PKG_DESCRIPTION="GPG public key for the FluxShell package repository"
TERMUX_PKG_LICENSE="Apache-2.0"
TERMUX_PKG_MAINTAINER="@termux"
TERMUX_PKG_VERSION=3.15
TERMUX_PKG_REVISION=1
TERMUX_PKG_AUTO_UPDATE=false
TERMUX_PKG_SKIP_SRC_EXTRACT=true
TERMUX_PKG_PLATFORM_INDEPENDENT=true
TERMUX_PKG_ESSENTIAL=true


termux_step_make_install() {
    install -Dm644 \
        "$TERMUX_PKG_BUILDER_DIR/fluxshell-archive-keyring.gpg" \
        "$TERMUX_PREFIX/share/keyrings/fluxshell-archive-keyring.gpg"
}
