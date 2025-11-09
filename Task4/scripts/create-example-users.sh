#!/bin/bash

# Упрощенный скрипт для создания примеров пользователей через ServiceAccount
# Использование: ./create-example-users.sh

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Создание примеров пользователей${NC}"
echo -e "${BLUE}(Упрощенный вариант через ServiceAccount)${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Проверка наличия необходимых скриптов
if [ ! -f "${SCRIPT_DIR}/apply-roles.sh" ]; then
    echo -e "${RED}Ошибка: Скрипт apply-roles.sh не найден${NC}"
    exit 1
fi

# Шаг 1: Применение ролей
echo -e "${GREEN}[Шаг 1] Применение ролей...${NC}"
"${SCRIPT_DIR}/apply-roles.sh"
echo ""

# Шаг 2: Применение манифестов для security-auditor
echo -e "${GREEN}[Шаг 2] Применение манифестов для security-auditor...${NC}"
echo -e "${YELLOW}ServiceAccount: security-auditor${NC}"
echo -e "${YELLOW}Роль: security-auditor (привилегированный доступ для аудита)${NC}"
echo ""
"${SCRIPT_DIR}/apply-users.sh" "security-auditor"

# Проверка создания ServiceAccount
if ! kubectl get serviceaccount "security-auditor" -n "default" &>/dev/null; then
    echo -e "${RED}Ошибка: ServiceAccount security-auditor не создан!${NC}"
    echo -e "${YELLOW}Проверьте манифесты в manifests/users/security-auditor/${NC}"
    exit 1
fi
echo -e "${GREEN}✓ ServiceAccount security-auditor создан${NC}"
echo ""

# Шаг 3: Создание kubeconfig для security-auditor
echo -e "${GREEN}[Шаг 3] Создание kubeconfig для security-auditor...${NC}"
"${SCRIPT_DIR}/create-user-kubeconfig.sh" "security-auditor" "default"
echo ""

# Шаг 4: Применение манифестов для ivan-ivanov
echo -e "${GREEN}[Шаг 4] Применение манифестов для ivan-ivanov...${NC}"
echo -e "${YELLOW}ServiceAccount: ivan-ivanov${NC}"
echo -e "${YELLOW}Роль: developer${NC}"
echo -e "${YELLOW}Namespace: product-crm${NC}"
echo ""
"${SCRIPT_DIR}/apply-users.sh" "ivan-ivanov"

# Проверка создания ServiceAccount
if ! kubectl get serviceaccount "ivan-ivanov" -n "product-crm" &>/dev/null; then
    echo -e "${RED}Ошибка: ServiceAccount ivan-ivanov не создан!${NC}"
    echo -e "${YELLOW}Проверьте манифесты в manifests/users/ivan-ivanov/${NC}"
    exit 1
fi
echo -e "${GREEN}✓ ServiceAccount ivan-ivanov создан${NC}"
echo ""

# Шаг 5: Создание kubeconfig для ivan-ivanov
echo -e "${GREEN}[Шаг 5] Создание kubeconfig для ivan-ivanov...${NC}"
"${SCRIPT_DIR}/create-user-kubeconfig.sh" "ivan-ivanov" "product-crm"
echo ""

echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}✓ Примеры пользователей созданы!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${YELLOW}Созданные пользователи:${NC}"
echo ""
echo "1. security-auditor (ServiceAccount)"
echo "   - Роль: security-auditor"
echo "   - Доступ: Все namespace (read-only, включая секреты)"
echo "   - Namespace: default"
echo "   - Kubeconfig: ./kubeconfigs/security-auditor.kubeconfig"
echo ""
echo "2. ivan-ivanov (ServiceAccount)"
echo "   - Роль: developer"
echo "   - Доступ: namespace product-crm"
echo "   - Namespace: product-crm"
echo "   - Kubeconfig: ./kubeconfigs/ivan-ivanov.kubeconfig"
echo ""
echo -e "${YELLOW}Тестирование:${NC}"
echo ""
echo "# Тест security-auditor (должен видеть все секреты)"
echo "export KUBECONFIG=./kubeconfigs/security-auditor.kubeconfig"
echo "kubectl get secrets --all-namespaces"
echo ""
echo "# Тест ivan-ivanov (должен видеть только свой namespace)"
echo "export KUBECONFIG=./kubeconfigs/ivan-ivanov.kubeconfig"
echo "kubectl get pods -n product-crm"
echo "kubectl get secrets -n product-crm"
echo ""
echo -e "${GREEN}✓ Готово! Никаких сертификатов не требуется!${NC}"
