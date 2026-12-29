#!/usr/bin/env bash
# Asks AWS whether anything billable from the dev environment is left. Changes nothing.
set -uo pipefail

name=cloudops-hub-dev
left=0

# The query must return the number of resources that are left.
check() {
  local label="$1" count; shift
  if ! count="$("$@" --output json)"; then echo "UNKNOWN  $label"; left=$((left + 1)); return; fi
  if [ "$count" = 0 ]; then echo "GONE     $label"; else echo "LEFT     $label: $count"; left=$((left + 1)); fi
}

check 'load balancer' aws elbv2 describe-load-balancers --query "length(LoadBalancers[?LoadBalancerName=='$name'])"
check 'containers' aws ecs describe-clusters --clusters "$name" --query "length(clusters[?status=='ACTIVE'])"
check 'database' aws rds describe-db-instances --query "length(DBInstances[?DBInstanceIdentifier=='$name'])"
check 'database snapshots' aws rds describe-db-snapshots --query "length(DBSnapshots[?DBInstanceIdentifier=='$name'])"
check 'database backups' aws rds describe-db-instance-automated-backups --query "length(DBInstanceAutomatedBackups[?DBInstanceIdentifier=='$name'])"
check 'CloudFront distribution' aws cloudfront list-distributions --query "length(DistributionList.Items[?Comment=='$name'] || \`[]\`)"
check 'network and public addresses' aws ec2 describe-vpcs --filters "Name=tag:Project,Values=cloudops-hub" "Name=tag:Environment,Values=dev" --query 'length(Vpcs)'
check 'NAT Gateways' aws ec2 describe-nat-gateways --filter 'Name=tag:Project,Values=cloudops-hub' 'Name=state,Values=pending,available,deleting' --query 'length(NatGateways)'
check 'reserved public addresses' aws ec2 describe-addresses --filters 'Name=tag:Project,Values=cloudops-hub' --query 'length(Addresses)'

if [ "$left" -eq 0 ]; then
  echo 'RESULT: NOTHING LEFT that is billed by the hour. The stored images and the state file remain.'
else
  echo "RESULT: CHECK AWS - $left item(s) are left or unknown"
  exit 1
fi
