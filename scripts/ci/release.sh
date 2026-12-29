#!/usr/bin/env bash
# Updates the database tables, then switches the API to the new version.
# Needs the file that "terraform output -json deployment" writes.
set -euo pipefail

read_value() { jq -er ".$1" "$file"; }
file="$1"
cluster="$(read_value cluster)"
service="$(read_value service)"
version="$(read_value task_definition)"
logs="$(read_value log_group)"
network="$(jq -c '{awsvpcConfiguration: {subnets, securityGroups: [.security_group], assignPublicIp: .assign_public_ip}}' "$file")"

echo '==> Update the database tables'
answer="$(aws ecs run-task --cluster "$cluster" --task-definition "$version" --launch-type FARGATE \
  --network-configuration "$network" --started-by migration --output json \
  --overrides '{"containerOverrides":[{"name":"api","command":["python","-m","flask","db","upgrade"]}]}')"
task="$(jq -r '.tasks[0].taskArn // empty' <<< "$answer")"
if [ -z "$task" ]; then
  echo "::error::The migration did not start: $(jq -c '.failures' <<< "$answer")"
  exit 1
fi
aws ecs wait tasks-stopped --cluster "$cluster" --tasks "$task"
result="$(aws ecs describe-tasks --cluster "$cluster" --tasks "$task" --output json)"
aws logs get-log-events --log-group-name "$logs" --log-stream-name "api/api/${task##*/}" \
  --start-from-head --query 'events[].message' --output json | jq -r '.[]' || true
if [ "$(jq -r '.tasks[0].containers[] | select(.name == "api") | .exitCode' <<< "$result")" != 0 ]; then
  echo "::error::The migration failed, so the API was not changed: $(jq -r '.tasks[0].stoppedReason' <<< "$result")"
  exit 1
fi

echo '==> Start the new version'
aws ecs update-service --cluster "$cluster" --service "$service" --task-definition "$version" --output json > /dev/null
# ECS goes back to the old version by itself if the new one is unhealthy, and then also counts
# as stable. So the version that really runs must be compared.
state='{}'
for _ in $(seq 1 90); do
  state="$(aws ecs describe-services --cluster "$cluster" --services "$service" --output json)"
  progress="$(jq -r --arg version "$version" '.services[0].deployments
    | if any(.taskDefinition == $version and .rolloutState == "FAILED") then "failed"
      elif length == 1 and .[0].taskDefinition == $version and .[0].rolloutState == "COMPLETED" then "done"
      elif any(.taskDefinition == $version) then "waiting"
      else "failed" end' <<< "$state")"
  if [ "$progress" = done ]; then
    echo "The API runs version ${version##*/}"
    exit 0
  fi
  [ "$progress" = failed ] && break
  sleep "${POLL_SECONDS:-10}"
done
echo '::error::The new version did not become healthy. Last messages from ECS:'
jq -r '.services[0].events[:8][].message' <<< "$state"
exit 1
