#!/data/data/com.fluxshell/files/usr/bin/sh
mode=plain
if [ "${1-}" = "--tmux" ]; then mode=tmux; shift; fi
native_token=
if [ "${1-}" = "--native-tmux" ]; then
  [ "$mode" = plain ] && [ "$#" -ge 3 ] || exit 2
  native_token="$2"
  case "$native_token" in ""|*[!0-9a-f]*) exit 2;; esac
  [ "${#native_token}" -eq 32 ] || exit 2
  mode=native
  shift 2
fi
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
target_auth=
jump_auth=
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
    --target-auth) [ "$#" -ge 2 ] || exit 2; target_auth="$2"; shift 2;;
    --jump-auth) [ "$#" -ge 2 ] || exit 2; jump_auth="$2"; shift 2;;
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
# FLUX_NATIVE_ASKPASS_V1
native_helper=${FLUX_NATIVE_HELPER-}
native_target_auth=${FLUX_NATIVE_TARGET-}
native_jump_auth=${FLUX_NATIVE_JUMP-}
unset FLUX_NATIVE_HELPER FLUX_NATIVE_TARGET FLUX_NATIVE_JUMP
native_auto=0
native_valid_socket() {
  [ -z "$1" ] && return 0
  case "$1" in fluxshell-askpass-*) ;; *) return 1;; esac
  token=${1#fluxshell-askpass-}
  case "$token" in *[!0-9a-f]*) return 1;; esac
  [ "${#token}" -eq 32 ]
}
if [ -n "$native_target_auth$native_jump_auth" ]; then
  [ "$mode" = native ] && [ "$agent" -eq 0 ] || exit 2
  case "$native_helper" in /*) ;; *) exit 2;; esac
  case "$native_helper" in *[!A-Za-z0-9_./~+=-]*) exit 2;; esac
  [ -x "$native_helper" ] && native_valid_socket "$native_target_auth" && native_valid_socket "$native_jump_auth" || exit 2
  [ -z "$native_jump_auth" ] || [ -n "$jump" ] || exit 2
  native_auto=1
  unset SSH_ASKPASS SSH_ASKPASS_REQUIRE SSH_ASKPASS_PROMPT FLUX_ASKPASS_SOCKET
fi
# FLUX_INDEPENDENT_AUTH_V1
case "$target_auth" in ""|password|key|agent) ;; *) exit 2;; esac
case "$jump_auth" in ""|password|key|agent) ;; *) exit 2;; esac
[ -z "$target_auth$jump_auth" ] || [ "$agent" -eq 0 ] || exit 2
[ -z "$jump_auth" ] || [ -n "$jump" ] || exit 2
[ "$target_auth" != key ] || [ -n "$identity" ] || exit 2
[ "$target_auth" != password ] || [ -z "$identity" ] || exit 2
[ "$jump_auth" != key ] || [ -n "$jump_identity" ] || exit 2
[ "$jump_auth" != password ] || [ -z "$jump_identity" ] || exit 2
jump_opts=
if [ -n "$jump_identity" ]; then
  [ -n "$jump" ] || exit 2
  case "$jump_identity" in /*) ;; *) exit 2;; esac
  case "$jump_identity" in *[!A-Za-z0-9_./-]*) exit 2;; esac
  [ -f "$jump_identity" ] && [ -r "$jump_identity" ] || exit 2
  jump_opts="-o IdentitiesOnly=yes -i $jump_identity"
fi
if [ "$agent" -eq 1 ] || [ "$target_auth" = agent ] || [ "$jump_auth" = agent ]; then
  agent_socket="${HOME:?}/.ssh/fluxshell-agent/agent.sock"
  case "$agent_socket" in /*) ;; *) exit 2;; esac
  case "$agent_socket" in *[!A-Za-z0-9_./-]*) exit 2;; esac
  if [ "$agent" -eq 1 ] || [ "$target_auth" = agent ]; then set -- -o "IdentityAgent=$agent_socket" "$@"; fi
  if [ "$agent" -eq 1 ] || [ "$jump_auth" = agent ]; then jump_opts="$jump_opts -o IdentityAgent=$agent_socket"; fi
fi
case "$target_auth" in
 password) set -- -F /dev/null -o IdentityAgent=none -o PreferredAuthentications=password,keyboard-interactive -o PubkeyAuthentication=no "$@";;
 key) set -- -F /dev/null -o IdentityAgent=none -o PreferredAuthentications=publickey,keyboard-interactive -o PasswordAuthentication=no "$@";;
 agent) set -- -F /dev/null -o PreferredAuthentications=publickey -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no "$@"; if [ -z "$identity" ]; then set -- -o IdentityFile=none "$@"; fi;;
esac
case "$jump_auth" in
 password) jump_opts="$jump_opts -o IdentityAgent=none -o PreferredAuthentications=password,keyboard-interactive -o PubkeyAuthentication=no";;
 key) jump_opts="$jump_opts -o IdentityAgent=none -o PreferredAuthentications=publickey,keyboard-interactive -o PasswordAuthentication=no";;
 agent) jump_opts="$jump_opts -o PreferredAuthentications=publickey -o PasswordAuthentication=no -o KbdInteractiveAuthentication=no"; if [ -z "$jump_identity" ]; then jump_opts="$jump_opts -o IdentityFile=none"; fi;;
esac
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
  if [ "$native_auto" -eq 1 ]; then
    jump_opts="$jump_opts -o ControlMaster=no -o ControlPath=none"
    if [ -z "$jump_auth" ]; then jump_opts="$jump_opts -o IdentityAgent=none"; fi
    proxy_prefix="env -u SSH_ASKPASS -u SSH_ASKPASS_REQUIRE -u SSH_ASKPASS_PROMPT -u FLUX_ASKPASS_SOCKET"
    if [ -n "$native_jump_auth" ]; then
      proxy_prefix="$proxy_prefix SSH_ASKPASS=$native_helper SSH_ASKPASS_REQUIRE=force FLUX_ASKPASS_SOCKET=$native_jump_auth"
      jump_opts="$jump_opts -o KbdInteractiveAuthentication=no -o NumberOfPasswordPrompts=1"
      if [ -n "$jump_identity" ]; then jump_opts="$jump_opts -o PreferredAuthentications=publickey -o PasswordAuthentication=no"; else jump_opts="$jump_opts -o PreferredAuthentications=password -o PubkeyAuthentication=no"; fi
    fi
  else proxy_prefix=; fi
  proxy="$proxy_prefix ssh $jump_opts -F /dev/null -a -o ForwardAgent=no -o StrictHostKeyChecking=yes -o PermitLocalCommand=no -o ConnectTimeout=$connect_timeout -o ServerAliveInterval=$keepalive -o ServerAliveCountMax=3 -p $jump_port -l $jump_user -W ${host#*@}:${port:-22} $jump_host"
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
native_dir=
native_socket=
native_raw=0
native_active=0
native_marker() { printf "\036FLUXTMUX:%s:%s\037" "$native_token" "$1"; }
native_auth_ctl() (
  [ -z "$1" ] && return 0
  unset SSH_ASKPASS_PROMPT
  export FLUX_ASKPASS_SOCKET="$1"
  "$native_helper" "$2" </dev/null >/dev/null 2>&1
)
native_auth_arm() { native_auth_ctl "$native_target_auth" --flux-arm && native_auth_ctl "$native_jump_auth" --flux-arm; }
native_auth_success() { native_auth_ctl "$native_target_auth" --flux-success && native_auth_ctl "$native_jump_auth" --flux-success; }
native_auth_close() { native_auth_ctl "$native_target_auth" --flux-close || :; native_auth_ctl "$native_jump_auth" --flux-close || :; }
native_master() (
  if [ "$native_auto" -eq 1 ]; then
    unset SSH_ASKPASS SSH_ASKPASS_REQUIRE SSH_ASKPASS_PROMPT FLUX_ASKPASS_SOCKET
    set -- -F /dev/null "$@"
    if [ -z "$target_auth" ]; then set -- -o IdentityAgent=none "$@"; fi
    if [ -n "$native_target_auth" ]; then
      export SSH_ASKPASS="$native_helper" SSH_ASKPASS_REQUIRE=force FLUX_ASKPASS_SOCKET="$native_target_auth"
      set -- -o KbdInteractiveAuthentication=no "$@"
      if [ -n "$identity" ]; then set -- -o PreferredAuthentications=publickey -o PasswordAuthentication=no "$@"; else set -- -o PreferredAuthentications=password -o PubkeyAuthentication=no "$@"; fi
    fi
  fi
  exec ssh "$@"
)
native_cleanup() {
  native_report=${1:-0}
  native_failed=0
  if [ "$native_active" -eq 1 ]; then native_marker END || native_failed=1; fi
  native_active=0
  if [ "$native_raw" -eq 1 ]; then stty "$native_stty" </dev/tty || native_failed=1; fi
  native_raw=0
  if [ -n "$native_dir" ]; then
    if [ -S "$native_socket" ]; then ssh -F /dev/null -S "$native_socket" -O exit "$host" >/dev/null 2>&1 || :; fi
    if [ "$native_report" -ne 0 ]; then
      [ ! -f "$native_dir/master.log" ] || tail -n 6 "$native_dir/master.log" >&2
      [ ! -f "$native_dir/session.log" ] || tail -n 6 "$native_dir/session.log" >&2
    fi
    rm -rf -- "$native_dir"
  fi
  native_dir=
  native_socket=
  return "$native_failed"
}
native_attempt() {
  native_first=$1; shift
  command -v stty >/dev/null 2>&1 && command -v timeout >/dev/null 2>&1 || return 127
  native_stty=$(stty -g </dev/tty) || return 2
  native_dir=$(umask 077; mktemp -d "${TMPDIR:-${PREFIX:-/data/data/com.fluxshell/files/usr}/tmp}/fn.XXXXXX") || return 1
  native_socket="$native_dir/s"
  if [ "${#native_socket}" -gt 84 ]; then native_cleanup; return 2; fi
  native_check=yes
  native_prompts=1
  if [ "$native_first" -eq 1 ]; then native_check="$initial_host_check"; native_prompts=3; fi
  if [ "$native_auto" -eq 1 ]; then
    native_check=yes; native_prompts=1
    if ! native_auth_arm; then native_cleanup; echo "[FluxShell] Saved authentication stopped; reconnect manually" >&2; return 2; fi
  fi
  native_master -M -N -f -T -x -S "$native_socket" -E "$native_dir/master.log" -o ControlPersist=no -o ClearAllForwardings=yes -o PermitLocalCommand=no -o RemoteCommand=none -o StrictHostKeyChecking="$native_check" -o BatchMode=no -o NumberOfPasswordPrompts="$native_prompts" -o ServerAliveInterval="$keepalive" -o ServerAliveCountMax=3 -o ConnectTimeout="$connect_timeout" -o ConnectionAttempts=1 "$@"
  native_rc=$?
  if [ "$native_rc" -ne 0 ]; then native_cleanup "$native_rc" || return 1; return "$native_rc"; fi
  if ! ssh -F /dev/null -S "$native_socket" -O check "$host" >/dev/null 2>&1; then native_cleanup 255 || return 1; return 255; fi
  if [ "$native_auto" -eq 1 ] && ! native_auth_success; then native_cleanup; echo "[FluxShell] Authentication lease expired" >&2; return 2; fi
  native_raw=1
  if ! stty raw -echo </dev/tty; then native_cleanup 2; return 2; fi
  native_active=1
  if ! native_marker BEGIN; then native_cleanup 2; return 2; fi
  if ! timeout --foreground 10 sh -c 'IFS= read -r reply && [ "$reply" = "$1" ]' sh "FLUXTMUX:$native_token:ACK"; then native_cleanup 2; echo "[FluxShell] Native transport handshake failed"; return 2; fi
  date +%s > "$FLUX_SSH_STATE"
  publish_status connected
  (ulimit -f 2048; exec ssh -F /dev/null -S "$native_socket" -o ControlMaster=no -o ProxyCommand=false -o BatchMode=yes -o StrictHostKeyChecking=yes -o ClearAllForwardings=yes -T -a -x -e none -p "${port:-22}" "$host" "exec tmux -C new-session -A -s fluxshell") 2>"$native_dir/session.log"
  native_rc=$?
  native_cleanup "$native_rc" || return 1
  return "$native_rc"
}
if [ "$mode" = native ]; then trap 'native_cleanup; native_auth_close; rm -f -- "$FLUX_SSH_STATE"' 0; fi

first=1
attempt=0
delay=2
while :; do
  : > "$FLUX_SSH_STATE" || exit 1
  if [ "$mode" = native ]; then
    if [ "$first" -eq 1 ]; then publish_status connecting; else publish_status retry_connect "$attempt" "$retry_limit"; fi
    native_attempt "$first" "$@"
  elif [ "$first" -eq 1 ]; then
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
