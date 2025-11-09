#!/bin/bash

# Упрощенный скрипт для создания kubeconfig с использованием ServiceAccount токена
# Использование: ./create-user-kubeconfig.sh <serviceaccount-name> <namespace>

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

if [ $# -lt 2 ]; then
    echo -e "${RED}Ошибка: Недостаточно аргументов${NC}"
    echo "Использование: $0 <serviceaccount-name> <namespace>"
    echo "Пример: $0 security-auditor default"
    exit 1
fi

SERVICE_ACCOUNT=$1
NAMESPACE=$2

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KUBECONFIG_DIR="${SCRIPT_DIR}/../kubeconfigs"

# Определение кластера
CLUSTER_NAME=$(kubectl config view --minify -o jsonpath='{.clusters[0].name}' 2>/dev/null || echo "kubernetes")
CLUSTER_SERVER=$(kubectl config view --minify -o jsonpath='{.clusters[0].cluster.server}' 2>/dev/null || echo "https://kubernetes.default.svc:443")
CA_CERT_PATH=$(kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' | base64 -d 2>/dev/null || echo "")

echo -e "${GREEN}Создание kubeconfig для ServiceAccount: ${SERVICE_ACCOUNT}${NC}"
echo -e "${GREEN}Namespace: ${NAMESPACE}${NC}"
echo ""

# Проверка существования ServiceAccount
if ! kubectl get serviceaccount "${SERVICE_ACCOUNT}" -n "${NAMESPACE}" &>/dev/null; then
    echo -e "${RED}Ошибка: ServiceAccount ${SERVICE_ACCOUNT} не найден в namespace ${NAMESPACE}${NC}"
    echo "Сначала примените манифесты пользователей: ./apply-users.sh"
    exit 1
fi

# Создание директории
mkdir -p "${KUBECONFIG_DIR}"

# Получение токена из секрета ServiceAccount
echo -e "${YELLOW}[1/3] Получение токена ServiceAccount...${NC}"

# Попытка использовать kubectl create token (Kubernetes 1.24+)
TOKEN=$(kubectl create token "${SERVICE_ACCOUNT}" -n "${NAMESPACE}" --duration=8760h 2>/dev/null || echo "")

if [ -z "${TOKEN}" ]; then
    # Fallback: попытка получить токен из существующего секрета
    SECRET_NAME=$(kubectl get serviceaccount "${SERVICE_ACCOUNT}" -n "${NAMESPACE}" -o jsonpath='{.secrets[0].name}' 2>/dev/null || echo "")
    
    if [ -n "${SECRET_NAME}" ] && [ "${SECRET_NAME}" != "null" ]; then
        echo -e "${YELLOW}Использование существующего секрета: ${SECRET_NAME}${NC}"
        TOKEN=$(kubectl get secret "${SECRET_NAME}" -n "${NAMESPACE}" -o jsonpath='{.data.token}' 2>/dev/null | base64 -d || echo "")
    fi
    
    # Если токен все еще не получен, создаем секрет с правильными аннотациями
    if [ -z "${TOKEN}" ] || [ "${TOKEN}" = "null" ]; then
        echo -e "${YELLOW}Создание секрета для токена ServiceAccount...${NC}"
        
        # Создаем секрет с правильными аннотациями для автоматического заполнения токена
        cat <<EOF | kubectl apply -f -
apiVersion: v1
kind: Secret
metadata:
  name: ${SERVICE_ACCOUNT}-token
  namespace: ${NAMESPACE}
  annotations:
    kubernetes.io/service-account.name: ${SERVICE_ACCOUNT}
type: kubernetes.io/service-account-token
EOF
        
        SECRET_NAME="${SERVICE_ACCOUNT}-token"
        
        # Ждем создания токена (Kubernetes автоматически заполнит его)
        echo -e "${YELLOW}Ожидание создания токена (это может занять несколько секунд)...${NC}"
        for i in {1..30}; do
            TOKEN=$(kubectl get secret "${SECRET_NAME}" -n "${NAMESPACE}" -o jsonpath='{.data.token}' 2>/dev/null | base64 -d || echo "")
            if [ -n "${TOKEN}" ] && [ "${TOKEN}" != "null" ] && [ "${#TOKEN}" -gt 100 ]; then
                echo -e "${GREEN}Токен успешно создан!${NC}"
                break
            fi
            if [ $i -eq 30 ]; then
                echo -e "${YELLOW}Токен еще не готов, попробуем использовать kubectl create token...${NC}"
                # Последняя попытка через create token
                TOKEN=$(kubectl create token "${SERVICE_ACCOUNT}" -n "${NAMESPACE}" --duration=8760h 2>/dev/null || echo "")
                if [ -n "${TOKEN}" ]; then
                    break
                fi
            fi
            sleep 1
        done
    fi
fi

# Финальная проверка токена
if [ -z "${TOKEN}" ] || [ "${TOKEN}" = "null" ] || [ "${#TOKEN}" -lt 100 ]; then
    echo -e "${RED}Ошибка: Не удалось получить токен для ServiceAccount${NC}"
    echo -e "${YELLOW}Попробуйте выполнить вручную:${NC}"
    echo "  kubectl create token ${SERVICE_ACCOUNT} -n ${NAMESPACE}"
    echo ""
    echo -e "${YELLOW}Или проверьте версию Kubernetes:${NC}"
    echo "  kubectl version --short"
    echo ""
    echo -e "${YELLOW}Для Kubernetes < 1.24 токены создаются автоматически в секретах${NC}"
    exit 1
fi

# Получение CA сертификата
echo -e "${YELLOW}[2/3] Получение CA сертификата кластера...${NC}"

# Попытка получить CA из текущего kubeconfig
CA_CERT_DATA=$(kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' 2>/dev/null || echo "")
CA_CERT_FILE=$(kubectl config view --minify --raw -o jsonpath='{.clusters[0].cluster.certificate-authority}' 2>/dev/null || echo "")

# Создание kubeconfig
echo -e "${YELLOW}[3/3] Создание kubeconfig...${NC}"
KUBECONFIG_FILE="${KUBECONFIG_DIR}/${SERVICE_ACCOUNT}.kubeconfig"

# Создание кластера в kubeconfig
if [ -n "${CA_CERT_DATA}" ]; then
    # Используем certificate-authority-data (base64 закодированный)
    kubectl config set-cluster "${CLUSTER_NAME}" \
        --server="${CLUSTER_SERVER}" \
        --embed-certs=true \
        --kubeconfig="${KUBECONFIG_FILE}" > /dev/null 2>&1 || \
    kubectl config set-cluster "${CLUSTER_NAME}" \
        --server="${CLUSTER_SERVER}" \
        --certificate-authority-data="${CA_CERT_DATA}" \
        --kubeconfig="${KUBECONFIG_FILE}"
elif [ -n "${CA_CERT_FILE}" ] && [ -f "${CA_CERT_FILE}" ]; then
    # Используем путь к файлу CA сертификата
    kubectl config set-cluster "${CLUSTER_NAME}" \
        --server="${CLUSTER_SERVER}" \
        --certificate-authority="${CA_CERT_FILE}" \
        --kubeconfig="${KUBECONFIG_FILE}"
else
    # Для локальных кластеров (minikube, kind) используем insecure-skip-tls-verify
    echo -e "${YELLOW}CA сертификат не найден, используем insecure-skip-tls-verify (для локальных кластеров)${NC}"
    kubectl config set-cluster "${CLUSTER_NAME}" \
        --server="${CLUSTER_SERVER}" \
        --insecure-skip-tls-verify \
        --kubeconfig="${KUBECONFIG_FILE}"
fi

kubectl config set-credentials "${SERVICE_ACCOUNT}" \
    --token="${TOKEN}" \
    --kubeconfig="${KUBECONFIG_FILE}"

kubectl config set-context "${SERVICE_ACCOUNT}-context" \
    --cluster="${CLUSTER_NAME}" \
    --user="${SERVICE_ACCOUNT}" \
    --namespace="${NAMESPACE}" \
    --kubeconfig="${KUBECONFIG_FILE}"

kubectl config use-context "${SERVICE_ACCOUNT}-context" \
    --kubeconfig="${KUBECONFIG_FILE}"

echo ""
echo -e "${GREEN}✓ Kubeconfig для ${SERVICE_ACCOUNT} успешно создан!${NC}"
echo ""
echo "Файл создан:"
echo "  - Kubeconfig: ${KUBECONFIG_FILE}"
echo ""
echo "Использование:"
echo "  export KUBECONFIG=${KUBECONFIG_FILE}"
echo "  kubectl get pods -n ${NAMESPACE}"

