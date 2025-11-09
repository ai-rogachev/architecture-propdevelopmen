#!/bin/bash

# Скрипт для применения манифестов пользователей
# Использование: ./apply-users.sh [user-directory]

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MANIFESTS_DIR="${SCRIPT_DIR}/../manifests/users"

if [ $# -eq 0 ]; then
    # Применение всех пользователей
    echo -e "${BLUE}Применение манифестов всех пользователей...${NC}"
    echo ""
    
    if [ ! -d "${MANIFESTS_DIR}" ]; then
        echo -e "${RED}Ошибка: Директория ${MANIFESTS_DIR} не найдена${NC}"
        exit 1
    fi
    
    # Применение манифестов для каждого пользователя
    for user_dir in "${MANIFESTS_DIR}"/*/; do
        if [ -d "${user_dir}" ]; then
            username=$(basename "${user_dir}")
            echo -e "${GREEN}Применение манифестов для: ${username}${NC}"
            
            # Применение всех YAML файлов в директории пользователя
            for yaml_file in "${user_dir}"*.yaml; do
                if [ -f "${yaml_file}" ]; then
                    filename=$(basename "${yaml_file}")
                    echo -e "${YELLOW}  → ${filename}${NC}"
                    kubectl apply -f "${yaml_file}"
                fi
            done
            echo ""
        fi
    done
    
    echo -e "${GREEN}✓ Все манифесты пользователей применены!${NC}"
else
    # Применение конкретного пользователя
    USER_DIR=$1
    USER_MANIFEST_DIR="${MANIFESTS_DIR}/${USER_DIR}"
    
    if [ ! -d "${USER_MANIFEST_DIR}" ]; then
        echo -e "${RED}Ошибка: Директория ${USER_MANIFEST_DIR} не найдена${NC}"
        exit 1
    fi
    
    echo -e "${GREEN}Применение манифестов для: ${USER_DIR}${NC}"
    echo ""
    
    # Проверка наличия YAML файлов
    yaml_count=$(find "${USER_MANIFEST_DIR}" -name "*.yaml" -type f | wc -l)
    if [ "$yaml_count" -eq 0 ]; then
        echo -e "${RED}Ошибка: Не найдено YAML файлов в ${USER_MANIFEST_DIR}${NC}"
        exit 1
    fi
    
    # Применение манифестов
    for yaml_file in "${USER_MANIFEST_DIR}"/*.yaml; do
        if [ -f "${yaml_file}" ]; then
            filename=$(basename "${yaml_file}")
            echo -e "${YELLOW}  → Применение ${filename}${NC}"
            if kubectl apply -f "${yaml_file}"; then
                echo -e "${GREEN}    ✓ ${filename} применен успешно${NC}"
            else
                echo -e "${RED}    ✗ Ошибка при применении ${filename}${NC}"
                exit 1
            fi
        fi
    done
    
    echo ""
    echo -e "${GREEN}✓ Манифесты для ${USER_DIR} применены!${NC}"
fi

