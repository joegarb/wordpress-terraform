#!/bin/bash
# Terraform stops and starts the instance when user data changes; rewriting the compose file from it
# applies config changes without losing site data.
set -euo pipefail

TOKEN=$(curl -s -X PUT -H "X-aws-ec2-metadata-token-ttl-seconds: 300" http://169.254.169.254/latest/api/token)
curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/user-data | python3 -c '
import email, gzip, sys
data = sys.stdin.buffer.read()
if data[:2] == b"\x1f\x8b":
    data = gzip.decompress(data)
for part in email.message_from_bytes(data).walk():
    if part.get_filename() == "docker-compose.yml":
        sys.stdout.buffer.write(part.get_payload(decode=True))
' > /home/ec2-user/docker-compose.yml.new

[ -s /home/ec2-user/docker-compose.yml.new ] || { echo "docker-compose.yml not found in user data" >&2; exit 1; }
mv /home/ec2-user/docker-compose.yml.new /home/ec2-user/docker-compose.yml
chown ec2-user:ec2-user /home/ec2-user/docker-compose.yml

# On first boot docker isn't installed yet; user-data.sh installs it and starts the stack
command -v docker >/dev/null || exit 0
systemctl start docker
cd /home/ec2-user
# Keep sftp running with its new config if it was enabled (it sits behind a compose profile)
profile=()
[ -n "$(docker ps -aq --filter label=com.docker.compose.service=sftp)" ] && profile=(--profile sftp)
docker --config /home/ec2-user/.docker compose "${profile[@]}" up -d
