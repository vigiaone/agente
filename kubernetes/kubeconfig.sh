#!/usr/bin/env bash
# Run by a PERSON, with their own access to the cluster: writes a kubeconfig for the agent whose
# token ends by itself. Usage: kubeconfig.sh <name> [context] [duration, default 8h]
# The first time: kubectl apply -f kubernetes/agent-read.yaml
set -euo pipefail
NAME=${1:?usage: kubeconfig.sh <name> [context] [duration]}; CTX=${2:-$(kubectl config current-context)}; FOR=${3:-8h}
[[ "$NAME" =~ ^[a-z0-9-]+$ ]] || { echo "a name has lower-case letters, numbers and dashes" >&2; exit 1; }
OUT="${VIGIA_AGENT_HOME:-$HOME/.config/vigia-agent}/kube/$NAME.yaml"
umask 077; mkdir -p "$(dirname "$OUT")"
TOKEN=$(kubectl --context "$CTX" -n agents create token agent-read --duration="$FOR")
kubectl --context "$CTX" config view --raw --minify --flatten -o json |
  TOKEN=$TOKEN jq --arg n "$NAME" '{apiVersion: "v1", kind: "Config", "current-context": $n,
    clusters: [{name: $n, cluster: .clusters[0].cluster}],
    users: [{name: "agent-read", user: {token: env.TOKEN}}],
    contexts: [{name: $n, context: {cluster: $n, user: "agent-read"}}]}' > "$OUT.new"
mv "$OUT.new" "$OUT"
echo "$OUT, for $FOR"
