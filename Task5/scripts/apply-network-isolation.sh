#!/bin/bash

# Скрипт для применения сетевой изоляции сервисов
# Использование: ./apply-network-isolation.sh

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests/network-policies"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Настройка сетевой изоляции сервисов${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Проверка поддержки NetworkPolicy
echo -e "${YELLOW}Проверка поддержки NetworkPolicy...${NC}"
if ! kubectl api-resources | grep -q networkpolicies; then
    echo -e "${RED}Ошибка: NetworkPolicy API недоступен${NC}"
    echo -e "${YELLOW}Для minikube используйте: minikube start --cni=calico${NC}"
    echo -e "${YELLOW}Или запустите скрипт установки: ./install-calico-minikube.sh${NC}"
    exit 1
fi
echo -e "${GREEN}✓ NetworkPolicy поддерживается${NC}"
echo ""

# Шаг 1: Создание namespace
echo -e "${GREEN}[Шаг 1/3] Создание namespace...${NC}"
kubectl apply -f "${MANIFESTS_DIR}/namespace.yaml"
echo -e "${GREEN}✓ Namespace network-isolation создан${NC}"
echo ""

# Шаг 2: Применение сетевых политик (ДО создания подов!)
echo -e "${GREEN}[Шаг 2/3] Применение сетевых политик (до создания подов)...${NC}"
echo -e "${YELLOW}ВАЖНО: Политики применяются ПЕРЕД созданием подов для безопасности${NC}"

# Сначала применяем политику по умолчанию (запрет всего: ingress + egress)
echo -e "${YELLOW}  → Применение default-deny-all (запрет всего входящего и исходящего трафика)${NC}"
kubectl apply -f "${MANIFESTS_DIR}/default-deny-all.yaml"

# Затем применяем политики разрешения (ingress + egress)
echo -e "${YELLOW}  → Применение non-admin-api-allow (front-end ↔ back-end-api + egress)${NC}"
kubectl apply -f "${MANIFESTS_DIR}/non-admin-api-allow.yaml"

echo -e "${YELLOW}  → Применение admin-api-allow (admin-front-end ↔ admin-back-end-api + egress)${NC}"
kubectl apply -f "${MANIFESTS_DIR}/admin-api-allow.yaml"

echo -e "${GREEN}✓ Сетевые политики применены${NC}"
echo ""

# Шаг 3: Создание подов и сервисов (с уже примененными политиками)
echo -e "${GREEN}[Шаг 3/3] Создание подов и сервисов (политики применятся автоматически)...${NC}"
kubectl apply -f "${MANIFESTS_DIR}/pods.yaml"

# Ждем готовности подов
echo -e "${YELLOW}Ожидание готовности подов...${NC}"
kubectl wait --for=condition=Ready pod -l role=front-end -n network-isolation --timeout=60s || true
kubectl wait --for=condition=Ready pod -l role=back-end-api -n network-isolation --timeout=60s || true
kubectl wait --for=condition=Ready pod -l role=admin-front-end -n network-isolation --timeout=60s || true
kubectl wait --for=condition=Ready pod -l role=admin-back-end-api -n network-isolation --timeout=60s || true

echo -e "${GREEN}✓ Поды и сервисы созданы${NC}"
echo ""

# Шаг 4: Проверка созданных ресурсов
echo -e "${GREEN}[Шаг 4] Проверка созданных ресурсов...${NC}"
echo ""
echo -e "${YELLOW}Поды:${NC}"
kubectl get pods -n network-isolation -o wide
echo ""
echo -e "${YELLOW}Сервисы:${NC}"
kubectl get services -n network-isolation
echo ""
echo -e "${YELLOW}Сетевые политики:${NC}"
kubectl get networkpolicies -n network-isolation
echo ""

echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}✓ Сетевая изоляция настроена!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${YELLOW}Последовательность применения:${NC}"
echo "  1. ✅ Namespace создан"
echo "  2. ✅ NetworkPolicy применены (на пустой namespace)"
echo "  3. ✅ Поды созданы (политики применились автоматически)"
echo ""
echo -e "${YELLOW}Разрешенный трафик:${NC}"
echo "  ✅ front-end ↔ back-end-api"
echo "  ✅ admin-front-end ↔ admin-back-end-api"
echo ""
echo -e "${YELLOW}Запрещенный трафик:${NC}"
echo "  ❌ front-end ↔ admin-back-end-api"
echo "  ❌ admin-front-end ↔ back-end-api"
echo "  ❌ front-end ↔ admin-front-end"
echo "  ❌ back-end-api ↔ admin-back-end-api"
echo ""
echo -e "${YELLOW}Для проверки используйте скрипт:${NC}"
echo "  ./test-network-isolation.sh"
echo ""

