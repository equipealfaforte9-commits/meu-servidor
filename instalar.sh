#!/usr/bin/env bash
# CrystalServer 4.1.9 - instalação de teste (GitHub Codespaces / Ubuntu 24.04)
# Uso: bash instalar.sh   (pode rodar de novo se parar no meio)
set -euo pipefail

BASE="$HOME/crystalserver"
VCPKG="$HOME/vcpkg"

echo "== 1/5 Instalando dependências"
sudo apt-get update
sudo apt-get install -y cmake git build-essential ca-certificates curl zip unzip tar \
  pkg-config ninja-build autoconf automake libtool linux-libc-dev python3 openssl \
  mariadb-server mariadb-client

echo "== 2/5 Baixando a base"
[ -d "$BASE" ] || git clone --depth 1 --branch 4.1.9 https://github.com/zimbadev/crystalserver.git "$BASE"

echo "== 3/5 Compilando (demora bastante na primeira vez)"
[ -d "$VCPKG" ] || git clone https://github.com/microsoft/vcpkg.git "$VCPKG"
[ -x "$VCPKG/vcpkg" ] || "$VCPKG/bootstrap-vcpkg.sh" -disableMetrics
export VCPKG_ROOT="$VCPKG"
export VCPKG_MAX_CONCURRENCY=3
cd "$BASE"
cmake --preset linux-release
cmake --build --preset linux-release --parallel 3
cp build/linux-release/bin/crystalserver "$BASE/crystalserver"

echo "== 4/5 Preparando o banco de dados"
sudo service mariadb start
if [ ! -f config.lua ]; then
  SENHA=$(openssl rand -hex 16)
  sudo mariadb <<SQL
CREATE DATABASE IF NOT EXISTS crystalserver;
CREATE USER IF NOT EXISTS 'otserver'@'localhost' IDENTIFIED BY '$SENHA';
ALTER USER 'otserver'@'localhost' IDENTIFIED BY '$SENHA';
CREATE USER IF NOT EXISTS 'otserver'@'127.0.0.1' IDENTIFIED BY '$SENHA';
ALTER USER 'otserver'@'127.0.0.1' IDENTIFIED BY '$SENHA';
GRANT ALL PRIVILEGES ON crystalserver.* TO 'otserver'@'localhost';
GRANT ALL PRIVILEGES ON crystalserver.* TO 'otserver'@'127.0.0.1';
SQL
  if [ -z "$(sudo mariadb -N -e "SHOW TABLES LIKE 'server_config'" crystalserver)" ]; then
    sudo mariadb crystalserver < schema.sql
  fi

  echo "== 5/5 Ajustando o config.lua"
  cp config.lua.dist config.lua.tmp
  sed -i \
    -e 's|^mysqlUser = .*|mysqlUser = "otserver"|' \
    -e "s|^mysqlPass = .*|mysqlPass = \"$SENHA\"|" \
    -e 's|^statusProtocolPort = .*|statusProtocolPort = 7171|' \
    -e 's|^serverName = .*|serverName = "Teste"|' \
    config.lua.tmp
  mv config.lua.tmp config.lua
fi

echo
echo "Pronto. Para ligar o servidor:"
echo "  sudo service mariadb start && cd $BASE && ./crystalserver"
