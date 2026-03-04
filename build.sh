#!/usr/bin/env bash

set -euo pipefail

docker build . --output "type=local,dest=./target" 
