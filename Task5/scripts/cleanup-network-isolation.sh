#!/bin/bash

# Скрипт для удаления сетевой изоляции
# Использование: ./cleanup-network-isolation.sh

set -e

# Цвета для вывода
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

NAMESPACE="network-isolation"

echo -e "${YELLOW}Удаление сетевой изоляции...${NC}"
echo ""

# Удаление namespace (удалит все ресурсы внутри)
if kubectl get namespace ${NAMESPACE} &>/dev/null; then
    echo -e "${YELLOW}Удаление namespace ${NAMESPACE}...${NC}"
    kubectl delete namespace ${NAMESPACE}
    echo -e "${GREEN}✓ Namespace ${NAMESPACE} удален${NC}"
else
    echo -e "${YELLOW}Namespace ${NAMESPACE} не найден${NC}"
fi

echo ""
echo -e "${GREEN}✓ Очистка завершена${NC}"

