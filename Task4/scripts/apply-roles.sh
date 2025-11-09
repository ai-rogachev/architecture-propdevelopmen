#!/bin/bash

# Скрипт для применения всех ролей Kubernetes
# Использование: ./apply-roles.sh

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests/roles"

echo -e "${GREEN}Применение ролей Kubernetes для PropDevelopment...${NC}"
echo ""

# Проверка существования директории
if [ ! -d "${MANIFESTS_DIR}" ]; then
    echo -e "${RED}Ошибка: Директория ${MANIFESTS_DIR} не найдена${NC}"
    exit 1
fi

# Применение всех YAML файлов с ролями
for yaml_file in "${MANIFESTS_DIR}"/*.yaml; do
    if [ -f "${yaml_file}" ]; then
        filename=$(basename "${yaml_file}")
        echo -e "${YELLOW}Применение: ${filename}${NC}"
        kubectl apply -f "${yaml_file}"
    fi
done

echo ""
echo -e "${GREEN}✓ Все роли успешно применены!${NC}"
echo ""
echo "Созданные роли:"
kubectl get clusterroles -l app=propdevelopment-rbac
echo ""
echo -e "${YELLOW}Примечание:${NC}"
echo "  - cluster-admin - встроенная роль Kubernetes (уже существует)"
echo "  - admin - встроенная роль Kubernetes (может использоваться для namespace-admin)"

