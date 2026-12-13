#!/data/data/com.fluxshell/files/usr/bin/bash
set -e

if [ "${1:-}" = "--check-mirror" ]; then
    shift
fi

CMD="${1:-help}"
if [ "$#" -gt 0 ]; then
    shift
fi

case "$CMD" in
    install|i|add)
        apt -o APT::Update::Error-Mode=any update
        exec apt install "$@";;
    update|upd)
        exec apt -o APT::Update::Error-Mode=any update "$@";;
    upgrade|up|upg)
        apt -o APT::Update::Error-Mode=any update
        exec apt full-upgrade "$@";;
    reinstall|rei)
        exec apt install --reinstall "$@";;
    uninstall|remove|rm|del)
        exec apt remove "$@";;
    search|se)
        exec apt search "$@";;
    show|info)
        exec apt show "$@";;
    list-all)
        exec apt list "$@";;
    list-installed)
        exec apt list --installed "$@";;
    files|file)
        exec dpkg -L "$@";;
    clean)
        exec apt clean "$@";;
    autoclean)
        exec apt autoclean "$@";;
    help|-h|--help)
        echo "FluxShell Package Manager"
        echo "install, update, upgrade, reinstall"
        echo "remove, search, show, files"
        echo "list-all, list-installed, clean, autoclean"
        echo "Automatic mirror switching: disabled";;
    *)
        echo "Unknown command: $CMD" >&2
        exit 1;;
esac
