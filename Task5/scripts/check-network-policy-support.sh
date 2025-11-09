#!/bin/bash

# Скрипт для проверки поддержки NetworkPolicy в кластере
# Использование: ./check-network-policy-support.sh

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}Проверка поддержки NetworkPolicy в кластере...${NC}"
echo ""

# Проверка 1: API ресурс NetworkPolicy
echo -e "${YELLOW}[1/3] Проверка API ресурса NetworkPolicy...${NC}"
if kubectl api-resources | grep -q networkpolicies; then
    echo -e "${GREEN}✓ NetworkPolicy API доступен${NC}"
else
    echo -e "${RED}✗ NetworkPolicy API недоступен${NC}"
    exit 1
fi

# Проверка 2: CNI плагины
echo -e "${YELLOW}[2/3] Проверка CNI плагинов...${NC}"
CNI_PODS=$(kubectl get pods -n kube-system -o jsonpath='{.items[*].metadata.name}' | grep -E 'calico|cilium|weave|antrea' || echo "")

if [ -n "${CNI_PODS}" ]; then
    echo -e "${GREEN}✓ Найден CNI плагин: ${CNI_PODS}${NC}"
else
    echo -e "${YELLOW}⚠ CNI плагин с поддержкой NetworkPolicy не найден${NC}"
    echo -e "${YELLOW}  Для minikube используйте: minikube start --cni=calico${NC}"
fi

# Проверка 3: Создание тестовой NetworkPolicy
echo -e "${YELLOW}[3/3] Тест создания NetworkPolicy...${NC}"
cat <<EOF | kubectl apply -f - &>/dev/null
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: test-network-policy
  namespace: default
spec:
  podSelector: {}
  policyTypes:
  - Ingress
EOF

if [ $? -eq 0 ]; then
    echo -e "${GREEN}✓ NetworkPolicy успешно создана${NC}"
    # Удалить тестовую политику
    kubectl delete networkpolicy test-network-policy -n default &>/dev/null
    echo ""
    echo -e "${GREEN}✓ Кластер поддерживает NetworkPolicy!${NC}"
else
    echo -e "${RED}✗ Не удалось создать NetworkPolicy${NC}"
    echo -e "${YELLOW}  Убедитесь, что CNI плагин с поддержкой NetworkPolicy установлен${NC}"
    exit 1
fi

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}✓ Проверка завершена успешно!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${YELLOW}Можно применять сетевые политики:${NC}"
echo "  ./apply-network-isolation.sh"
echo ""

