# Сетевая изоляция сервисов в Kubernetes

## Описание задания

Разграничить трафик между сервисами, развернутыми в кластере Kubernetes, используя NetworkPolicy для изоляции подов.

## Требования

1. Создать 4 сервиса (пода) с метками:
   - `front-end` (role=front-end)
   - `back-end-api` (role=back-end-api)
   - `admin-front-end` (role=admin-front-end)
   - `admin-back-end-api` (role=admin-back-end-api)

2. Настроить сетевые политики:
   - Разрешить трафик: `front-end` ↔ `back-end-api`
   - Разрешить трафик: `admin-front-end` ↔ `admin-back-end-api`
   - Запретить остальной трафик

## Структура проекта

```
Task5/
├── manifests/network-policies/
│   ├── namespace.yaml              # Namespace network-isolation
│   ├── pods.yaml                   # 4 пода + сервисы
│   ├── default-deny-all.yaml       # Политика по умолчанию (запрет всего)
│   ├── non-admin-api-allow.yaml    # Разрешение front-end ↔ back-end-api (с egress)
│   └── admin-api-allow.yaml        # Разрешение admin-front-end ↔ admin-back-end-api (с egress)
│
├── scripts/
│   ├── apply-network-isolation.sh        # Применение сетевой изоляции
│   ├── test-network-isolation.sh         # Тестирование изоляции
│   ├── cleanup-network-isolation.sh      # Очистка ресурсов
│   ├── check-network-policy-support.sh   # Проверка поддержки NetworkPolicy
│   └── install-calico-minikube.sh        # Установка Calico в Minikube
│
└── README.md                              # Основная документация
```

## Быстрый старт

### Шаг 1: Проверить поддержку NetworkPolicy

**⚠️ ВАЖНО:** NetworkPolicy требует CNI плагин с поддержкой NetworkPolicy!

```bash
cd Task5/scripts
chmod +x *.sh

# Проверить поддержку
./check-network-policy-support.sh
```

**Для Minikube (если NetworkPolicy не поддерживается):**

**Вариант 1: Автоматическая установка (рекомендуется)**
```bash
cd Task5/scripts
./install-calico-minikube.sh
```

Скрипт предложит:
- Перезапустить Minikube с Calico (рекомендуется)
- Установить Calico в текущий Minikube

**Вариант 2: Ручная установка**
```bash
# Остановить Minikube
minikube stop

# Запустить с Calico
minikube start --cni=calico --network-plugin=cni

# Обновить контекст kubectl (важно!)
minikube update-context

# Подождать готовности (30-60 секунд)
sleep 60

# Проверить установку Calico
kubectl get pods -n kube-system | grep calico

# Проверить поддержку NetworkPolicy
kubectl api-resources | grep networkpolicies
```

**⚠️ Важно:** После запуска Minikube обязательно выполните:
```bash
minikube update-context
```

### Шаг 2: Применить сетевую изоляцию

```bash
./apply-network-isolation.sh
```

Скрипт применяет ресурсы в **правильной последовательности**:
1. ✅ Создает namespace `network-isolation`
2. ✅ **Применяет NetworkPolicy** (на пустой namespace)
3. ✅ Создает 4 пода с сервисами (политики применяются автоматически)

**Почему этот порядок важен:**
- Политики применяются **ДО** создания подов
- Нет "окна уязвимости" когда поды работают без ограничений
- Не нужно пересоздавать поды

### Шаг 3: Проверить изоляцию

```bash
./test-network-isolation.sh
```

## Ручное выполнение

### 1. Создать namespace

```bash
kubectl apply -f manifests/network-policies/namespace.yaml
```

### 2. Применить сетевые политики (ДО создания подов!)

**⚠️ Важно:** Применяйте политики **ДО** создания подов для безопасности!

```bash
# 1. Политика по умолчанию (запрет всего: ingress + egress)
kubectl apply -f manifests/network-policies/default-deny-all.yaml

# 2. Разрешить front-end ↔ back-end-api (ingress + egress)
kubectl apply -f manifests/network-policies/non-admin-api-allow.yaml

# 3. Разрешить admin-front-end ↔ admin-back-end-api (ingress + egress)
kubectl apply -f manifests/network-policies/admin-api-allow.yaml
```

### 3. Создать поды и сервисы (с уже примененными политиками)

```bash
kubectl apply -f manifests/network-policies/pods.yaml

# Подождать готовности
kubectl wait --for=condition=Ready pod --all -n network-isolation --timeout=120s
```

**Проверка:**
```bash
kubectl get pods -n network-isolation --show-labels
kubectl get services -n network-isolation
kubectl get networkpolicies -n network-isolation
```

**Как работает изоляция:**

1. **default-deny-all** - блокирует весь трафик (ingress + egress) по умолчанию
2. **Ingress политики** - разрешают входящие соединения только от определенных подов:
   - `back-end-api` принимает трафик только от `front-end`
   - `admin-back-end-api` принимает трафик только от `admin-front-end`
3. **Egress политики** - разрешают исходящие соединения только к определенным подам:
   - `front-end` может отправлять запросы только к `back-end-api` (+ DNS)
   - `admin-front-end` может отправлять запросы только к `admin-back-end-api` (+ DNS)
4. **Результат:** `front-end` не может подключиться к `admin-back-end-api` и наоборот

## Тестирование

### Автоматическое тестирование (рекомендуется)

```bash
cd Task5/scripts
./test-network-isolation.sh
```

Скрипт проверит:
- ✅ Разрешенные соединения (`front-end` → `back-end-api`, `admin-front-end` → `admin-back-end-api`)
- ❌ Запрещенные соединения (`front-end` → `admin-back-end-api`, и т.д.)

### Ручное тестирование

**Тест разрешенного соединения:**
```bash
FRONTEND_POD=$(kubectl get pod -n network-isolation -l role=front-end -o jsonpath='{.items[0].metadata.name}')

# Должно работать (exit code 0)
kubectl exec -n network-isolation ${FRONTEND_POD} -- curl -s --max-time 2 http://back-end-api-app
```

**Тест запрещенного соединения:**
```bash
# Должен быть timeout (exit code 28)
kubectl exec -n network-isolation ${FRONTEND_POD} -- curl -s --max-time 2 http://admin-back-end-api-app
```

**Примечание:** Используется `curl` вместо `wget`, так как он уже встроен в образ nginx.

## Правила сетевой изоляции

### ✅ Разрешенный трафик

- `front-end` → `back-end-api`
- `back-end-api` → `front-end`
- `admin-front-end` → `admin-back-end-api`
- `admin-back-end-api` → `admin-front-end`

### ❌ Запрещенный трафик

- `front-end` ↔ `admin-back-end-api`
- `admin-front-end` ↔ `back-end-api`
- `front-end` ↔ `admin-front-end`
- `back-end-api` ↔ `admin-back-end-api`

## Очистка

```bash
./cleanup-network-isolation.sh
```

Или вручную:

```bash
kubectl delete namespace network-isolation
```
