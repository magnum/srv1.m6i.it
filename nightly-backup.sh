#!/usr/bin/env bash
set -uo pipefail

/root/pg-backups.sh

/usr/bin/rclone sync \
  --exclude "var/**" \
  --exclude "**/postgresql/data/**" \
  /data/ googledrive1:/backup/srv1/data/ \
  --config /root/.config/rclone/rclone.conf \
  --log-file /var/log/rclone-srv1.log --log-level INFO
