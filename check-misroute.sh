#!/usr/bin/env bash
# Prove the test catches a broken association, without editing the checkout.
set -euo pipefail
scratch=$(mktemp -d)
export TF_DATA_DIR="$PWD/.terraform"
mkdir "$scratch/tests"
cp versions.tf .terraform.lock.hcl "$scratch/"
cp tests/routing.tftest.hcl "$scratch/tests/"
sed 's/tier\[each.value.tier\]\.id/tier["public"].id/' main.tf > "$scratch/main.tf"
if terraform -chdir="$scratch" test -no-color > "$scratch/test.log" 2>&1; then
  echo "Misrouting unexpectedly passed"
  exit 1
fi
grep -F 'A subnet is missing or attached to the wrong route table.' "$scratch/test.log"
echo "PASS: the suite rejected the intentionally misrouted copy"
