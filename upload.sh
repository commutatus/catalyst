#!/bin/bash

URL="$2/upload"

USERNAME="$1"
PASSWORD="$1"

GEM_FILE=$(ls *.gem | tail -n 1)

curl -X POST "$URL" \
  -u "$USERNAME:$PASSWORD" \
  -F "file=@$GEM_FILE"
