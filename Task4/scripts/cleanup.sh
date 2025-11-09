#!/bin/bash

# Скрипт для удаления пользователей и ресурсов
# Использование: ./cleanup.sh [user-directory]

set -e

# Цвета для вывода
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests"

if [ $# -eq 0 ]; then
    echo -e "${RED}ВНИМАНИЕ: Вы собираетесь удалить ВСЕ созданные пользователи и роли!${NC}"
    read -p "Продолжить? (yes/no): " confirm
    if [ "$confirm" != "yes" ]; then
        echo "Отменено"
        exit 0
    fi
    
    echo -e "${YELLOW}Удаление всех пользователей...${NC}"
    # Удаление через манифесты (в обратном порядке)
    for user_dir in "${MANIFESTS_DIR}/users"/*/; do
        if [ -d "${user_dir}" ]; then
            for yaml_file in "${user_dir}"*.yaml; do
                if [ -f "${yaml_file}" ]; then
                    kubectl delete -f "${yaml_file}" --ignore-not-found=true
                fi
            done
        fi
    done
    
    echo -e "${YELLOW}Удаление всех ролей...${NC}"
    for yaml_file in "${MANIFESTS_DIR}/roles"/*.yaml; do
        if [ -f "${yaml_file}" ]; then
            kubectl delete -f "${yaml_file}" --ignore-not-found=true
        fi
    done
    
    echo -e "${YELLOW}Удаление файлов...${NC}"
    rm -rf "${SCRIPT_DIR}/../kubeconfigs"
    
    echo -e "${GREEN}✓ Все ресурсы удалены${NC}"
else
    USER_DIR=$1
    USER_MANIFEST_DIR="${MANIFESTS_DIR}/users/${USER_DIR}"
    
    if [ ! -d "${USER_MANIFEST_DIR}" ]; then
        echo -e "${RED}Ошибка: Директория ${USER_MANIFEST_DIR} не найдена${NC}"
        exit 1
    fi
    
    echo -e "${YELLOW}Удаление пользователя: ${USER_DIR}${NC}"
    
    # Удаление через манифесты (в обратном порядке)
    for yaml_file in "${USER_MANIFEST_DIR}"/*.yaml; do
        if [ -f "${yaml_file}" ]; then
            kubectl delete -f "${yaml_file}" --ignore-not-found=true
        fi
    done
    
    # Определение имени ServiceAccount из манифестов
    SERVICE_ACCOUNT=$(grep -h "name:" "${USER_MANIFEST_DIR}"/*.yaml | grep -A 5 "kind: ServiceAccount" | grep "name:" | head -1 | awk '{print $2}' | tr -d '"' || echo "")
    
    if [ -n "${SERVICE_ACCOUNT}" ]; then
        # Удаление kubeconfig файлов
        rm -f "${SCRIPT_DIR}/../kubeconfigs/${SERVICE_ACCOUNT}.kubeconfig"
    fi
    
    echo -e "${GREEN}✓ Пользователь ${USER_DIR} удален${NC}"
fi

