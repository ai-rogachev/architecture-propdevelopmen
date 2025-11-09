#!/bin/bash

# Скрипт для тестирования сетевой изоляции
# Использование: ./test-network-isolation.sh

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

NAMESPACE="network-isolation"

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Тестирование сетевой изоляции${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Функция для проверки доступности сервиса
test_connection() {
    local from_pod=$1
    local to_service=$2
    local expected=$3  # "allow" или "deny"
    
    echo -e "${YELLOW}Тест: ${from_pod} → ${to_service}${NC}"
    
    # Получить имя пода
    local pod_name=$(kubectl get pod -n ${NAMESPACE} -l role=${from_pod} -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || echo "")
    
    if [ -z "${pod_name}" ]; then
        echo -e "${RED}  ✗ Под с меткой role=${from_pod} не найден${NC}"
        return 1
    fi
    
    # Попытка подключения (используем curl, если wget недоступен)
    if kubectl exec -n ${NAMESPACE} ${pod_name} -- curl -s --max-time 2 http://${to_service} &>/dev/null; then
        if [ "${expected}" = "allow" ]; then
            echo -e "${GREEN}  ✓ Соединение установлено (ожидалось: разрешено)${NC}"
            return 0
        else
            echo -e "${RED}  ✗ Соединение установлено (ожидалось: запрещено)${NC}"
            return 1
        fi
    else
        if [ "${expected}" = "deny" ]; then
            echo -e "${GREEN}  ✓ Соединение запрещено (ожидалось: запрещено)${NC}"
            return 0
        else
            echo -e "${RED}  ✗ Соединение запрещено (ожидалось: разрешено)${NC}"
            return 1
        fi
    fi
}

# Проверка доступности curl в подах
echo -e "${YELLOW}Подготовка подов для тестирования...${NC}"
echo -e "${YELLOW}Используется curl для тестирования соединений${NC}"
echo ""

# Тесты разрешенных соединений
echo -e "${BLUE}Тесты разрешенных соединений:${NC}"
echo ""

test_connection "front-end" "back-end-api-app" "allow"
test_connection "back-end-api" "front-end-app" "allow"
test_connection "admin-front-end" "admin-back-end-api-app" "allow"
test_connection "admin-back-end-api" "admin-front-end-app" "allow"

echo ""

# Тесты запрещенных соединений
echo -e "${BLUE}Тесты запрещенных соединений:${NC}"
echo ""

test_connection "front-end" "admin-back-end-api-app" "deny"
test_connection "admin-front-end" "back-end-api-app" "deny"
test_connection "front-end" "admin-front-end-app" "deny"
test_connection "back-end-api" "admin-back-end-api-app" "deny"

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}✓ Тестирование завершено!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${YELLOW}Альтернативный способ тестирования:${NC}"
echo "  kubectl run test-\$RANDOM --rm -i -t --image=alpine -n ${NAMESPACE} -- sh"
echo "  / # curl -s --max-time 2 http://back-end-api-app"
echo ""
echo -e "${YELLOW}Примечание:${NC}"
echo "  - Exit code 0 = соединение успешно"
echo "  - Exit code 28 = timeout (соединение заблокировано)"
echo ""

