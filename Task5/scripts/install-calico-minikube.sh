#!/bin/bash

# Скрипт для установки Calico в Minikube
# NetworkPolicy требует CNI плагин с поддержкой сетевых политик

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Установка Calico в Minikube${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

# Проверка, запущен ли Minikube
if ! minikube status &>/dev/null; then
    echo -e "${RED}Minikube не запущен!${NC}"
    echo ""
    echo -e "${YELLOW}Выберите вариант установки:${NC}"
    echo "  1) Запустить новый Minikube с Calico (рекомендуется)"
    echo "  2) Отмена"
    echo ""
    read -p "Ваш выбор (1-2): " choice
    
    case $choice in
        1)
            echo ""
            echo -e "${GREEN}Запуск Minikube с Calico...${NC}"
            minikube start --cni=calico --network-plugin=cni --memory=4096
            
            echo ""
            echo -e "${YELLOW}Ожидание готовности Calico (это может занять 1-2 минуты)...${NC}"
            sleep 60
            
            echo ""
            echo -e "${GREEN}✓ Minikube запущен с Calico${NC}"
            ;;
        *)
            echo -e "${YELLOW}Установка отменена${NC}"
            exit 0
            ;;
    esac
else
    echo -e "${YELLOW}Minikube уже запущен${NC}"
    echo ""
    echo -e "${YELLOW}Для использования NetworkPolicy нужно:${NC}"
    echo "  1) Перезапустить Minikube с флагом --cni=calico (рекомендуется)"
    echo "  2) Установить Calico в текущий Minikube"
    echo "  3) Отмена"
    echo ""
    read -p "Ваш выбор (1-3): " choice
    
    case $choice in
        1)
            echo ""
            echo -e "${YELLOW}Остановка Minikube...${NC}"
            minikube stop
            
            echo -e "${GREEN}Запуск Minikube с Calico...${NC}"
            minikube start --cni=calico --network-plugin=cni --memory=4096
            
            echo ""
            echo -e "${YELLOW}Ожидание готовности Calico (это может занять 1-2 минуты)...${NC}"
            sleep 60
            
            echo ""
            echo -e "${GREEN}✓ Minikube перезапущен с Calico${NC}"
            ;;
        2)
            echo ""
            echo -e "${GREEN}Установка Calico в текущий Minikube...${NC}"
            echo -e "${YELLOW}Применение манифеста Calico...${NC}"
            
            # Используем упрощенный манифест Calico
            kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.26.1/manifests/calico.yaml
            
            echo ""
            echo -e "${YELLOW}Ожидание готовности подов Calico (1-2 минуты)...${NC}"
            sleep 30
            
            echo -e "${GREEN}✓ Calico установлен${NC}"
            ;;
        *)
            echo -e "${YELLOW}Установка отменена${NC}"
            exit 0
            ;;
    esac
fi

# Обновление контекста kubectl
echo ""
echo -e "${YELLOW}Обновление контекста kubectl...${NC}"
minikube update-context
echo -e "${GREEN}✓ Контекст обновлен${NC}"

# Проверка установки Calico
echo ""
echo -e "${YELLOW}Проверка подов Calico...${NC}"
kubectl get pods -n kube-system -l k8s-app=calico-node

echo ""
echo -e "${YELLOW}Проверка поддержки NetworkPolicy API...${NC}"
if kubectl api-resources | grep -q networkpolicies; then
    echo -e "${GREEN}✓ NetworkPolicy API доступен${NC}"
else
    echo -e "${RED}✗ NetworkPolicy API недоступен${NC}"
    echo -e "${YELLOW}Подождите несколько секунд и проверьте снова${NC}"
fi

echo ""
echo -e "${BLUE}========================================${NC}"
echo -e "${GREEN}✓ Установка завершена!${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""
echo -e "${YELLOW}Следующие шаги:${NC}"
echo "  1. Подождите 30-60 секунд, пока Calico полностью запустится"
echo "  2. Проверьте поддержку: ./check-network-policy-support.sh"
echo "  3. Примените сетевую изоляцию: ./apply-network-isolation.sh"
echo ""

