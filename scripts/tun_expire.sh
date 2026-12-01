#!/bin/bash
# Match-exec hook in lab:~/.ssh/config (lab-rendezvous-tunnel skill). A *-tun master's
# Kerberos TGT dies at its 7-day renew limit (= master age); new sessions then hang
# silently in mfa_switch_user.sh.
# Past TUN_MAX_AGE, `-O stop` the master (live sessions survive) so this ssh prompts MFA.

# Always exits 1: the Match applies nothing. Guard: the inner `ssh -O` re-runs this hook.
[ -n "$TUN_EXPIRE_GUARD" ] && exit 1
export TUN_EXPIRE_GUARD=1
host=$1 max=${TUN_MAX_AGE:-603900}   # 7d - 15min
pid=$(ssh -O check "$host" 2>&1 | sed -n 's/.*pid=\([0-9]*\).*/\1/p')
[ -n "$pid" ] || exit 1
age=$(ps -o etimes= -p "$pid" | tr -d ' ')
[ -n "$age" ] && [ "$age" -ge "$max" ] || exit 1
echo "$host: MFA master ${age}s old, Kerberos ticket expired; new MFA login" >&2
[ -n "$TUN_EXPIRE_DRYRUN" ] || ssh -O stop "$host" 2>/dev/null
exit 1
