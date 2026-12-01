#!/usr/bin/env bash
# 构建 folio 镜像、导出 tar，并部署到本机 Docker Compose。
# 基于 build-image.sh 的构建/导出流程；不修改 build-image.sh。
# Usage: ./build-and-deploy.sh
#        ./build-and-deploy.sh 0.1.0   # skip tag prompt
#
# 依赖：仓库根目录的 docker-compose.yml；可选 .env（片库路径等）。

set -u
cd "$(cd "$(dirname "$0")" && pwd)" || exit 1

DEFAULT_TAG="0.1.0"
TAG="${1:-}"

prompt_tag() {
  local input=
  printf "Build tag [%s]: " "$DEFAULT_TAG"
  read -r input || true
  if [ -z "${input}" ]; then
    TAG="$DEFAULT_TAG"
  else
    TAG="$input"
  fi
}

do_build() {
  echo
  echo "Building folio:${TAG} ..."
  echo "Ctrl+C stops this build; then press Enter to retry."
  (
    trap 'exit 130' INT
    docker build -t "folio:${TAG}" .
  )
}

do_save() {
  mkdir -p .build
  echo "Exporting .build/folio-${TAG}.tar ..."
  (
    trap 'exit 130' INT
    docker save "folio:${TAG}" -o ".build/folio-${TAG}.tar"
  )
}

do_deploy() {
  echo
  echo "Removing container folio (if any) ..."
  docker rm -f folio >/dev/null 2>&1 || true

  echo "Starting compose (image folio:${TAG}) ..."
  (
    trap 'exit 130' INT
    FOLIO_TAG="${TAG}" docker compose up -d --no-build
  ) || return $?

  echo
  docker ps --filter 'name=^folio$' --format 'table {{.Names}}\t{{.Status}}\t{{.Image}}\t{{.Ports}}'
  echo
  echo "Done: folio:${TAG} is up. Open http://localhost:${SERVER_PORT:-32700}"
  echo "Image archive: .build/folio-${TAG}.tar"
}

if [ -z "${TAG}" ]; then
  prompt_tag
fi

while true; do
  if do_build; then
    if do_save; then
      if do_deploy; then
        :
      else
        echo "Deploy failed (image tar was still saved)."
      fi
    fi
  fi

  echo
  again=
  printf "Press Enter to build & deploy again (n to quit): "
  read -r again || true
  case "${again}" in
    [nN]|[nN][oO]) break ;;
  esac
done

exit 0
