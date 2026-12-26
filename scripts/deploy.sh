#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=${1:?Usage: bash scripts/deploy.sh 1.0.0}
[[ $version =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || exit 2
region=${AWS_REGION:-us-east-1}
cluster=${CLUSTER:?Set CLUSTER to your lab EKS cluster name}
account=$(aws sts get-caller-identity --query Account --output text)
arn="arn:aws:eks:$region:$account:cluster/$cluster"
[[ $(kubectl config current-context) == "$arn" ]] || {
  echo "Expected $arn. Run aws eks update-kubeconfig for this lab cluster." >&2
  exit 1
}
aws ecr describe-images --region "$region" --repository-name coworking \
  --image-ids imageTag="$version" --query 'imageDetails[0].imageDigest' --output text
export IMAGE="$account.dkr.ecr.$region.amazonaws.com/coworking:$version"
kubectl create namespace coworking --dry-run=client -o yaml | kubectl apply -f -
k() { kubectl -n coworking "$@"; }
k apply -f deployment/configmap.yaml
if [[ -z $(k get secret coworking-db --ignore-not-found -o name) ]]; then
  python3 - <<'PY' | k create -f -
from pathlib import Path
from string import Template
import secrets
print(Template(Path('deployment/secrets.yaml').read_text()).substitute(
    ADMIN_PASSWORD=secrets.token_hex(24), READER_PASSWORD=secrets.token_hex(24)))
PY
fi
# Server-side apply avoids copying the large SQL fixtures into annotations.
k create configmap coworking-seed --from-file=db/ --dry-run=client -o yaml |
  k apply --server-side -f -
helm upgrade --install postgres deployment/postgres -n coworking --wait --timeout 5m
k apply -f deployment/service.yaml
python3 - <<'PY' | k apply -f -
import os
from pathlib import Path
from string import Template
print(Template(Path('deployment/coworking.yaml').read_text()).substitute(IMAGE=os.environ['IMAGE']))
PY
k rollout status deployment/coworking --timeout=5m
echo "Ready: $IMAGE"
