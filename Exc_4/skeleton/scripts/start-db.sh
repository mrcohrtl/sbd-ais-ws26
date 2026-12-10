#!/bin/sh
set -e

docker volume create pg18_data

docker run -d \
  --name postgres18-db \
  -e POSTGRES_DB=order \
  -e POSTGRES_USER=docker \
  -e POSTGRES_PASSWORD=docker \
  -e PGPORT=5432 \
  -e DB_HOST=127.0.0.1 \
  -p 127.0.0.1:5432:5432 \
  -v pg18_data:/var/lib/postgresql/18/docker \
  postgres:18