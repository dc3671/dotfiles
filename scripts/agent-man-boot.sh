#!/bin/bash
#
# Bring the agent-man worker up when the tmux server starts.
#
# Invoked from .tmux.conf via `run-shell -b`. That fires on tmux SERVER START --
# and also on every `prefix + r` (.tmux.conf line 33 is `bind r source-file`),
# so this must NOT be an unconditional `agent-man-worker restart`: a restart
# tears down whatever agent-man session is live, and a config reload is a thing
# you do mid-session. Hence the status check below.
#
# What it does do, from `agent-man-worker list` STATUS (worker script L854-865,
# the four strings are exact):
#     "running"            -> worker is up ON THIS HOST      -> no-op
#     "restarting"         -> wrapper is already restarting  -> no-op
#     "running (<host>)"   -> up on ANOTHER login node       -> restart = migrate here
#     "not running"        -> down                           -> restart = start
#     no such row          -> not configured on this machine -> no-op
# The migrate case is the point: reconnecting to a different login node should
# pull the worker to the node your tmux is actually on.
#
# Worker name: $AGENT_MAN_WORKER if set, else the single configured worker.
# The fallback keeps this file portable across clusters ($HOME is rsynced between
# them) -- on Lyris the one worker is `lyris`, elsewhere it is whatever exists.
# Two or more workers and no env var: it cannot guess, so it logs and stops.
#
# PATH: tmux `run-shell` inherits the tmux server's environment, which on a
# server started outside an interactive shell does NOT carry ~/.local/bin --
# measured: `env -i /bin/sh -c 'command -v agent-man-worker'` finds nothing.
# So resolve the absolute path first, PATH lookup only as a fallback.

LOG="$HOME/.tmp/agent-man-boot.log"
mkdir -p "$HOME/.tmp" 2>/dev/null
log() { printf '%s %s\n' "$(date -Is 2>/dev/null)" "$*" >>"$LOG" 2>/dev/null; }

# Compute node / container: the agent-man worker belongs to the login node. Same
# signals ssh-reconnect.sh uses, minus the slurmstepd case (no tmux there).
[ -n "$SLURM_JOB_ID" ] && exit 0
case "$(hostname -s)" in *login*|*vscode*) ;; *) pgrep -x slurmd &>/dev/null && exit 0 ;; esac  # pgrep: ~1s on a login node
{ [ -n "$ENROOT_PID" ] || [ -n "$PYXIS_CONTAINER_NAME" ] || [ -n "$container" ]; } && exit 0
{ [ -f /.dockerenv ] || [ -f /run/.containerenv ]; } && exit 0

AMW="$HOME/.local/bin/agent-man-worker"
[ -x "$AMW" ] || AMW=$(command -v agent-man-worker 2>/dev/null)
[ -x "$AMW" ] || exit 0          # agent-man not installed on this machine: silent no-op

# Serialize concurrent boots on this host (two wrappers racing overwrote
# wrapper.pid with the killed PID, leaving `list` falsely showing "not running").
# Local /tmp scopes the lock per host (not NFS $HOME); close fd 9 before calling
# $AMW so the detached wrapper does not inherit and hold the lock.
LOCK="/tmp/agent-man-boot-$(id -u).lock"
if command -v flock >/dev/null 2>&1; then
    exec 9>"$LOCK" 2>/dev/null && { flock -n 9 || exit 0; }
fi

listing=$("$AMW" list 9>&- 2>/dev/null) || exit 0

name="${AGENT_MAN_WORKER:-}"
if [ -z "$name" ]; then
    # Data rows only: header is NR 1, the ---- rule NR 2, and "No workers." has NF 2.
    mapfile -t names < <(printf '%s\n' "$listing" | awk 'NR>2 && NF>=3 {print $1}')
    if [ "${#names[@]}" -eq 1 ]; then
        name="${names[0]}"
    else
        log "skip: ${#names[@]} workers configured, set AGENT_MAN_WORKER to pick one"
        exit 0
    fi
fi

row=$(printf '%s\n' "$listing" | grep -E "^${name}[[:space:]]")
case "$row" in
    "")                   log "skip: no worker named '$name' on $(hostname -s)"; exit 0 ;;
    *"not running")       reason="was down" ;;
    *"running ("*)        h="${row##*running (}"; reason="migrating from ${h%)}" ;;
    *running|*restarting) exit 0 ;;                 # already up / mid-restart here: leave it alone
    *)                    log "skip: unparsed status for '$name': $row"; exit 0 ;;
esac

# The worker hands its env to every claude it spawns (claude-backend.js:466);
# a model picked explicitly in the agent-man UI still overrides this default.
export ANTHROPIC_MODEL=claude-opus-5-5

log "restart $name ($reason) on $(hostname -s)"
# --yes: migration prompts for confirmation otherwise, and there is no tty here.
out=$("$AMW" restart --yes "$name" 9>&- 2>&1); rc=$?
log "  rc=$rc ${out//$'\n'/ | }"
# Hold the lock briefly until the detached wrapper writes wrapper.pid so a
# closely staggered boot call sees "running" rather than starting a second one.
if [ "$rc" -eq 0 ]; then
    for _ in 1 2 3 4 5 6; do
        row=$("$AMW" list 9>&- 2>/dev/null | grep -E "^${name}[[:space:]]")
        case "$row" in
            *"not running"|*"running ("*|*restarting) ;;
            *running) break ;;
        esac
        sleep 0.5
    done
fi
