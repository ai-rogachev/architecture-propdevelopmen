# Скрипты для создания пользователей Kubernetes

Набор скриптов и YAML манифестов для автоматизации создания пользователей Kubernetes с назначением ролей согласно ролевой модели PropDevelopment.

## Структура проекта

```
Task4/
├── manifests/
│   ├── roles/                          # ClusterRole манифесты
│   │   ├── security-auditor-clusterrole.yaml
│   │   ├── developer-clusterrole.yaml
│   │   ├── operator-clusterrole.yaml
│   │   ├── viewer-clusterrole.yaml
│   │   ├── monitor-clusterrole.yaml
│   │   └── namespace-admin-clusterrole.yaml
│   └── users/                          # Манифесты пользователей
│       ├── security-auditor/
│       └── ivan-ivanov/
├── scripts/
│   ├── apply-roles.sh                  # Применение всех ролей
│   ├── create-user-kubeconfig.sh       # Создание kubeconfig с токеном ServiceAccount
│   ├── apply-users.sh                  # Применение манифестов пользователей
│   ├── create-example-users.sh         # Создание примеров пользователей
│   └── cleanup.sh                      # Удаление пользователей и ресурсов
└── kubeconfigs/                        # Kubeconfig файлы (создаются автоматически)
```

## Требования

1. **Доступ к кластеру Kubernetes** с правами cluster-admin
2. **kubectl** настроен и подключен к кластеру
3. **base64** утилита (обычно встроена в систему)

## Быстрый старт для minikube

### Шаг 1: Запустить minikube

```bash
# Запустить minikube (если еще не запущен)
minikube start

# Проверить подключение
kubectl cluster-info
kubectl get nodes
```

### Шаг 2: Перейти в директорию со скриптами

```bash
cd Task4/scripts
chmod +x *.sh
```

### Шаг 3: Создать пользователей

```bash
# Создать все автоматически (роли + пользователи + kubeconfig)
./create-example-users.sh
```

**Готово!** Теперь у вас есть два пользователя с kubeconfig файлами.

## Быстрый старт по шагам

### 1. Применение всех ролей

```bash
cd Task4/scripts
chmod +x *.sh
./apply-roles.sh
```

### 2. Создание примеров пользователей

```bash
./create-example-users.sh
```

Этот скрипт:
- Применяет все роли
- Создает ServiceAccount для пользователей
- Применяет манифесты пользователей
- Создает kubeconfig файлы с токенами

**Созданные пользователи:**
1. **security-auditor** - специалист по ИБ с ролью `security-auditor`
2. **ivan-ivanov** - разработчик с ролью `developer` в namespace `product-crm`

## Использование отдельных скриптов

### Применение ролей

```bash
./apply-roles.sh
```

Применяет все ClusterRole из `manifests/roles/`.

### Применение манифестов пользователей

```bash
# Применить все пользователи
./apply-users.sh

# Применить конкретного пользователя
./apply-users.sh security-auditor
./apply-users.sh ivan-ivanov
```

### Создание kubeconfig для ServiceAccount

```bash
./create-user-kubeconfig.sh <serviceaccount-name> <namespace>
```

**Пример:**
```bash
./create-user-kubeconfig.sh security-auditor default
./create-user-kubeconfig.sh ivan-ivanov product-crm
```

## Доступные роли

| Роль | Описание | Namespace | Манифест |
|------|----------|-----------|----------|
| `cluster-admin` | Полный доступ ко всему кластеру | `all` | Встроенная роль |
| `security-auditor` | Привилегированный доступ для аудита (read-only, включая секреты) | `all` | `security-auditor-clusterrole.yaml` |
| `namespace-admin` | Полный доступ к namespace | конкретный namespace | `namespace-admin-clusterrole.yaml` |
| `developer` | Разработка и развертывание | конкретный namespace | `developer-clusterrole.yaml` |
| `operator` | Операционное управление | конкретный namespace | `operator-clusterrole.yaml` |
| `viewer` | Только просмотр (без доступа к секретам) | конкретный namespace | `viewer-clusterrole.yaml` |
| `monitor` | Централизованный мониторинг | `all` | `monitor-clusterrole.yaml` |

## Использование созданных kubeconfig файлов

### Linux/macOS

```bash
export KUBECONFIG=./kubeconfigs/security-auditor.kubeconfig
kubectl get pods --all-namespaces
```

### Windows PowerShell

```powershell
$env:KUBECONFIG=".\kubeconfigs\security-auditor.kubeconfig"
kubectl get pods --all-namespaces
```

## Тестирование доступа

### Тест security-auditor

```bash
export KUBECONFIG=./kubeconfigs/security-auditor.kubeconfig

# Должен видеть все секреты
kubectl get secrets --all-namespaces

# Должен видеть все поды
kubectl get pods --all-namespaces

# НЕ должен иметь возможность создавать ресурсы
kubectl create deployment test --image=nginx  # Должно вернуть ошибку
```

### Тест developer

```bash
export KUBECONFIG=./kubeconfigs/ivan-ivanov.kubeconfig

# Должен видеть поды в своем namespace
kubectl get pods -n product-crm

# Должен видеть секреты в своем namespace
kubectl get secrets -n product-crm

# Должен иметь возможность создавать ресурсы
kubectl create deployment test --image=nginx -n product-crm

# НЕ должен видеть другие namespace
kubectl get pods -n kube-system  # Должно вернуть ошибку доступа
```

## Удаление пользователей

### Удаление конкретного пользователя

```bash
./cleanup.sh ivan-ivanov
```

### Удаление всех пользователей и ролей

```bash
./cleanup.sh
```

## Безопасность

⚠️ **ВАЖНО:**

1. **Токены ServiceAccount** должны храниться в безопасном месте
2. **Kubeconfig файлы** содержат токены - защищайте их соответствующим образом
3. Используйте **MFA** для пользователей с привилегированными ролями
4. Регулярно **пересматривайте доступ** пользователей
5. **Логируйте** все действия пользователей через Kubernetes Audit Logging
6. Для production рассмотрите использование **внешней системы аутентификации** (OIDC, LDAP)

## Дополнительные ресурсы

- [Kubernetes RBAC Documentation](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- [Managing Service Accounts](https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/)
- [Service Account Tokens](https://kubernetes.io/docs/concepts/security/service-accounts/)
