#!/usr/bin/env bash
# The agent's account in a throwaway cluster. Needs Docker and k3d.
# shellcheck disable=SC2181,SC2319 # each check reads $? on purpose
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1; T=$(mktemp -d); N="agent-test-$$"; bad=0
trap 'k3d cluster delete "$N" >/dev/null 2>&1; rm -rf "$T"' EXIT
ok() { if [ "$1" = 0 ]; then echo "ok    $2"; else echo "FAIL  $2"; bad=1; fi; }
# never the person's own kubeconfig
export KUBECONFIG="$T/admin.yaml" VIGIA_AGENT_HOME="$T/home"
k3d cluster create "$N" --no-lb --k3s-arg '--disable=traefik,metrics-server@server:0' --kubeconfig-update-default=false --wait --timeout 90s >/dev/null 2>&1
k3d kubeconfig get "$N" > "$KUBECONFIG"; ok $? "a throwaway cluster"
kubectl apply -f kubernetes/agent-read.yaml >/dev/null; ok $? "applies"
kubernetes/kubeconfig.sh lab "$(kubectl config current-context)" 1h >/dev/null; ok $? "writes the kubeconfig"
K="$VIGIA_AGENT_HOME/kube/lab.yaml"; k() { kubectl --kubeconfig "$K" "$@"; }
# a new cluster fills the view role in some seconds after it starts
for _ in $(seq 30); do kubectl get clusterrole view -o yaml | grep -c namespaces >/dev/null && k get namespaces >/dev/null 2>&1 && break; sleep 1; done
[ "$(find "$K" -perm 600)" = "$K" ]; ok $? "only the person reads the file"
! grep -q client-key "$K"; ok $? "without the person's own credentials"
k get namespaces >/dev/null && k get pods -A >/dev/null; ok $? "reads namespaces and pods"
! k get secrets -A >/dev/null 2>&1; ok $? "can't read Secrets"
! k create namespace x >/dev/null 2>&1; ok $? "can't change anything"
! k get nodes >/dev/null 2>&1; ok $? "the view role does not show the nodes (as the guide says)"
out=$(VIGIA_SSH_CONFIG=/none bin/check); grep -Eq '^ok +lab +[0-9]+ namespaces' <<< "$out"; ok $? "bin/check sees it"
exit $bad
