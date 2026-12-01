#!/usr/bin/env bash
# Checks every deployment description without starting anything:
#   - both compose files parse and interpolate (dummy values for .env);
#   - the Helm charts lint and render;
#   - the rendered charts and the k8s/ manifests are valid Kubernetes objects.
# Uses helm and kubeconform from containers when they are not installed.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$(mktemp -d)"; trap 'rm -rf "$OUT"' EXIT

helm() {
  if type -P helm >/dev/null; then command helm "$@"
  else docker run --rm -v "$PWD:/w" -w /w alpine/helm:3.16.4 "$@"; fi
}
kubeconform() {
  docker run --rm -i ghcr.io/yannh/kubeconform:v0.6.7 "$@"
}

echo "== compose"
sed -E 's/=$/=validate-only/' .env.example > "$OUT/env"
for f in compose/docker-compose.*.yml; do
  docker compose -f "$f" --env-file "$OUT/env" config -q
  echo "ok  $f ($(docker compose -f "$f" --env-file "$OUT/env" config --services | wc -l | tr -d ' ') services)"
done

echo "== helm"
for c in helm/charts/*/; do helm dependency build "$c" >/dev/null; done
helm dependency build helm/larkspan >/dev/null
helm lint helm/larkspan -f helm/larkspan/values-prod.yaml | tail -1
helm template larkspan helm/larkspan -n larkspan -f helm/larkspan/values-prod.yaml > "$OUT/rendered.yaml"
echo "ok  helm/larkspan renders $(grep -c '^kind:' "$OUT/rendered.yaml") objects"

echo "== kubernetes schemas"
# The Strimzi and RabbitMQ resources are CRDs, checked against the community
# CRD catalog; built-in kinds against Kubernetes 1.30.
kubeconform -strict -summary -kubernetes-version 1.30.0 \
  -schema-location default \
  -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' \
  < "$OUT/rendered.yaml"
kubectl kustomize k8s > "$OUT/k8s.yaml"
kubeconform -strict -summary -kubernetes-version 1.30.0 \
  -schema-location default \
  -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' \
  < "$OUT/k8s.yaml"
