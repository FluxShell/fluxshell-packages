#!/data/data/com.fluxshell/files/usr/bin/sh
mode=plain
if [ "${1-}" = "--tmux" ]; then mode=tmux; shift; fi
state_id=
if [ "${1-}" = "--state-id" ]; then
  [ "$#" -ge 3 ] || exit 2
  state_id="$2"
  case "$state_id" in *[!0123456789abcdef-]*) exit 2;; esac
  case "$state_id" in ????????-????-????-????-????????????) ;; *) exit 2;; esac
  shift 2
fi
identity=
if [ "${1-}" = "--identity" ]; then
  [ "$#" -ge 3 ] || exit 2
  identity="$2"
  case "$identity" in /*) ;; *) echo "Identity requires an absolute path"; exit 2;; esac
  [ -f "$identity" ] && [ -r "$identity" ] || { echo "Identity file unavailable"; exit 2; }
  shift 2
fi
jump=
jump_identity=
host_key_alias=
initial_host_check=ask
agent=0
retry_limit=5
keepalive=30
connect_timeout=10
valid_number() {
  case "$1" in 0|[1-9]|[1-9][0-9]|[1-9][0-9][0-9]) ;; *) return 1;; esac
  [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]
}
while [ "$#" -gt 0 ]; do
  case "$1" in
    --agent) agent=1; shift;;
    --retries) [ "$#" -ge 2 ] && valid_number "$2" 0 10 || exit 2; retry_limit="$2"; shift 2;;
    --keepalive) [ "$#" -ge 2 ] && valid_number "$2" 5 120 || exit 2; keepalive="$2"; shift 2;;
    --connect-timeout) [ "$#" -ge 2 ] && valid_number "$2" 3 60 || exit 2; connect_timeout="$2"; shift 2;;
    --jump-identity) [ "$#" -ge 2 ] || exit 2; jump_identity="$2"; shift 2;;
    --jump) [ "$#" -ge 2 ] && [ -n "$2" ] || exit 2; jump="$2"; shift 2;;
    --host-key-alias) [ "$#" -ge 2 ] && [ -n "$2" ] || exit 2; host_key_alias="$2"; shift 2;;
    --strict-host-key) initial_host_check=yes; shift;;
    *) break;;
  esac
done
if [ "$#" -lt 1 ] || [ "$#" -gt 2 ]; then echo "Usage: flux-ssh [--tmux] [--agent] [--identity FILE] [--retries N] [--keepalive SEC] [--connect-timeout SEC] [--jump USER@HOST:PORT] [--jump-identity FILE] [--host-key-alias ALIAS] [--strict-host-key] HOST [PORT]"; exit 2; fi
host="$1"
port="${2-}"
case "$host" in ""|-*) exit 2;; esac
set -- "$host"
if [ -n "$port" ]; then
  case "$port" in *[!0-9]*) exit 2;; esac
  [ "${#port}" -le 5 ] && [ "$port" -ge 1 ] && [ "$port" -le 65535 ] || exit 2
  set -- -p "$port" "$@"
fi
if [ -n "$identity" ]; then set -- -o IdentitiesOnly=yes -i "$identity" "$@"; fi
if [ -n "$host_key_alias" ]; then
  case "$host_key_alias" in *[!A-Za-z0-9_.-]*) exit 2;; esac
  printf "%s\n" "$host_key_alias" | LC_ALL=C grep -Eq "^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}$" || exit 2
  set -- -o "HostKeyAlias=$host_key_alias" "$@"
fi
jump_opts=
if [ -n "$jump_identity" ]; then
  [ -n "$jump" ] || exit 2
  case "$jump_identity" in /*) ;; *) exit 2;; esac
  case "$jump_identity" in *[!A-Za-z0-9_./-]*) exit 2;; esac
  [ -f "$jump_identity" ] && [ -r "$jump_identity" ] || exit 2
  jump_opts="-o IdentitiesOnly=yes -i $jump_identity"
fi
if [ "$agent" -eq 1 ]; then
  agent_socket="${HOME:?}/.ssh/fluxshell-agent/agent.sock"
  case "$agent_socket" in /*) ;; *) exit 2;; esac
  case "$agent_socket" in *[!A-Za-z0-9_./-]*) exit 2;; esac
  set -- -o "IdentityAgent=$agent_socket" "$@"
  jump_opts="$jump_opts -o IdentityAgent=$agent_socket"
fi
set -- -a -o ForwardAgent=no "$@"
if [ -n "$jump" ]; then
  [ -n "$host_key_alias" ] || { echo "Jump requires host key alias"; exit 2; }
  case "$jump" in *[!A-Za-z0-9_.@:-]*) exit 2;; esac
  case "$host" in *[!A-Za-z0-9_.@-]*) exit 2;; esac
  printf "%s\n" "$jump" | LC_ALL=C grep -Eq "^[A-Za-z0-9_][A-Za-z0-9_.-]*@[A-Za-z0-9][A-Za-z0-9.-]*:[0-9]{1,5}$" || exit 2
  printf "%s\n" "$host" | LC_ALL=C grep -Eq "^[A-Za-z0-9_][A-Za-z0-9_.-]*@[A-Za-z0-9][A-Za-z0-9.-]*$" || exit 2
  jump_user=${jump%%@*}
  jump_address=${jump#*@}
  jump_host=${jump_address%:*}
  jump_port=${jump_address##*:}
  [ "$jump_port" -ge 1 ] && [ "$jump_port" -le 65535 ] || exit 2
  proxy="ssh $jump_opts -F /dev/null -a -o ForwardAgent=no -o StrictHostKeyChecking=yes -o PermitLocalCommand=no -o ConnectTimeout=$connect_timeout -o ServerAliveInterval=$keepalive -o ServerAliveCountMax=3 -p $jump_port -l $jump_user -W ${host#*@}:${port:-22} $jump_host"
  set -- -F /dev/null -a -o ForwardAgent=no -o "ProxyCommand=$proxy" "$@"
fi
if [ "$mode" = tmux ]; then set -- "$@" tmux new-session -A -s fluxshell; fi
command -v ssh >/dev/null 2>&1 || { echo "Install openssh first"; exit 127; }
FLUX_SSH_STATUS=
if [ -n "$state_id" ]; then FLUX_SSH_STATUS="${PREFIX:-/data/data/com.fluxshell/files/usr}/tmp/flux-ssh-status-$state_id"; fi
export FLUX_SSH_STATUS
publish_status() (
  [ -n "$FLUX_SSH_STATUS" ] || exit 0
  umask 077
  tmp=$(mktemp "$FLUX_SSH_STATUS.XXXXXX") || exit 0
  printf '%s\n' "$*" > "$tmp" && mv -f -- "$tmp" "$FLUX_SSH_STATUS" || rm -f -- "$tmp"
  exit 0
)
FLUX_SSH_STATE=$(mktemp "${TMPDIR:-${PREFIX:-/data/data/com.fluxshell/files/usr}/tmp}/flux-ssh.XXXXXX") || exit 1
export FLUX_SSH_STATE
trap 'rm -f -- "$FLUX_SSH_STATE"' 0
trap 'publish_status interrupted; exit 130' INT
trap 'publish_status interrupted; exit 143' TERM
trap 'publish_status interrupted; exit 129' HUP
local_command='LocalCommand=date +%%s > "$FLUX_SSH_STATE"'
if [ -n "$FLUX_SSH_STATUS" ]; then
  local_command="$local_command"'; umask 077; tmp=$(mktemp "$FLUX_SSH_STATUS.XXXXXX") && echo connected > "$tmp" && mv -f -- "$tmp" "$FLUX_SSH_STATUS"'
fi
first=1
attempt=0
delay=2
while :; do
  : > "$FLUX_SSH_STATE" || exit 1
  if [ "$first" -eq 1 ]; then
    publish_status connecting
    ssh -t -o StrictHostKeyChecking="$initial_host_check" -o PermitLocalCommand=yes -o "$local_command" -o ServerAliveInterval="$keepalive" -o ServerAliveCountMax=3 -o ConnectTimeout="$connect_timeout" -o ConnectionAttempts=1 "$@"
  else
    publish_status retry_connect "$attempt" "$retry_limit"
    ssh -t -o StrictHostKeyChecking=yes -o BatchMode=no -o NumberOfPasswordPrompts=1 -o PermitLocalCommand=yes -o "$local_command" -o ServerAliveInterval="$keepalive" -o ServerAliveCountMax=3 -o ConnectTimeout="$connect_timeout" -o ConnectionAttempts=1 "$@"
  fi
  rc=$?
  first=0
  if [ "$rc" -ne 255 ]; then
    case "$rc" in 0) publish_status closed;; 130|129|143) publish_status interrupted;; *) publish_status failed "$rc";; esac
    exit "$rc"
  fi
  connected=
  read -r connected < "$FLUX_SSH_STATE" || connected=
  case "$connected" in
    ""|*[!0-9]*) ;;
    *) now=$(date +%s); if [ "$now" -ge "$connected" ] && [ "$((now-connected))" -ge 60 ]; then attempt=0; delay=2; echo "[FluxShell] Reconnect budget renewed"; fi;;
  esac
  [ "$attempt" -lt "$retry_limit" ] || { publish_status exhausted; echo "[FluxShell] Reconnect limit reached"; exit 255; }
  attempt=$((attempt + 1))
  echo "[FluxShell] Reconnecting $attempt/$retry_limit in ${delay}s (Ctrl+C to cancel)"
  publish_status retry_wait "$attempt" "$delay" "$retry_limit"
  sleep "$delay" || { publish_status interrupted; exit 130; }
  if [ "$delay" -lt 32 ]; then delay=$((delay * 2)); fi
done
