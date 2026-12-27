# CI/CD и мониторинг Hostcard

[Workflow](../.github/workflows/hostcard.yml) срабатывает на push в `main`, pull request в `main` и ручной запуск. Он проверяет Helm, собирает один образ, тестирует `/` и `/health`, затем поднимает временный кластер kind на GitHub runner. Helm разворачивает три реплики проверенного образа. Проверка обращается к Service через Kubernetes API. Временный кластер удаляется после теста. Постоянный K3s на VM остаётся на `mishamu/hostcard:lab-1`.

После успешных проверок push и ручной запуск из `main` публикуют `mishamu/hostcard:<полный SHA коммита>` и `mishamu/hostcard:latest`. Для PR публикация отключена. Нужны [GitHub Actions secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets) `DOCKERHUB_USER` и `DOCKERHUB_TOKEN` с [доступом Docker Hub Read & Write](https://docs.docker.com/security/access-tokens/). Путь `IMAGE` задан в YAML. Дополнительные repository variables не нужны.

## Локальная проверка

Для локальной сборки и HTTP-теста через `ci.sh` нужны Docker Engine, curl, Python 3 и Helm. Docker можно установить по [инструкции из задачи 2](../02-ansible/README.md#подготовка). Скрипт [задачи 3](../03-kubernetes/README.md) скачивает Helm. Запускайте команды из корня репозитория.

```bash
bash 04-cicd-observability/ci.sh
```

Для установки мониторинга нужен работающий K3s из задачи 3. Скрипт развёртывания сам вызывает `check.py` в конце.

```bash
bash 04-cicd-observability/deploy.sh
```

На уже развёрнутом стенде можно отдельно проверить шесть панелей, два правила и три реплики. Повторная установка не требуется.

```bash
python3 04-cicd-observability/check.py
```

Для одноузлового K3s выбран kube-prometheus-stack 96.10.0. В namespace `obs` работают Prometheus, Grafana и kube-state-metrics. История хранится до 6 часов без постоянного тома. Алерты видны в Prometheus. Доставка уведомлений во внешние системы отключена.

## Что измеряет дашборд

[Экспорт Grafana](dashboard.json) загружается через ConfigMap. [ServiceMonitor](monitor.yaml) читает [метрики Traefik](https://doc.traefik.io/traefik/reference/install-configuration/observability/metrics/) только для Hostcard. При прямых запросах к Docker через Nginx эти счётчики не меняются.

| Сигнал | Измерение |
|---|---|
| Latency | Оценка p95 по корзинам времени ответа сервиса за 2 минуты. При отсутствии трафика возможны пропуски. |
| Traffic | Прирост счётчика запросов за секунду. |
| Errors | Доля ответов 4xx и 5xx в процентах. |
| Saturation | Рабочий набор памяти каждого контейнера web по отношению к его лимиту. |

Ещё две панели показывают результат HTTP-пробы и число готовых реплик. [Правила](rules.yaml) срабатывают через минуту при сбое проверки `/health` через ClusterIP, нехватке готовых реплик или пропаже соответствующих метрик. Проверка `check.py` создаёт короткий поток запросов через порт 30080, читает реальные результаты всех шести запросов PromQL, проверяет два правила и файл дашборда в томе Grafana.

Для просмотра Grafana на самой VM доступен локальный порт.

```bash
sudo k3s kubectl -n obs port-forward --address 127.0.0.1 svc/obs-grafana 3000:80
```

Дашборд расположен по [локальному адресу](http://127.0.0.1:3000/d/hostcard-overview). Из Windows для доступа к этому адресу нужен локальный SSH-туннель на порт 3000 VM.

После успешной публикации команда `python3 04-cicd-observability/evidence.py` добавляет ниже фактический журнал шагов текущего коммита из [GitHub Actions API](https://docs.github.com/en/rest/actions/workflow-jobs).

<!-- github-job-log -->
## Журнал GitHub Actions

[Запуск №5, попытка 1](https://github.com/mifodyi/hostcard-lab/actions/runs/52099312454/job/161096236511)

Коммит `aeb6853d5e7fd9afc86295b1bd5f6e667f20bf28`, событие `push`.

```text
UTC                  Result    Step
2026-12-27T11:07:34Z success   Set up job
2026-12-27T11:07:36Z success   Run actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
2026-12-27T11:07:37Z success   Install verified Helm and kind
2026-12-27T11:07:47Z success   Validate Helm, build once and test HTTP
2026-12-27T11:08:39Z success   Deploy to a disposable Kubernetes cluster
2026-12-27T11:08:39Z success   Log in to Docker Hub
2026-12-27T11:08:45Z success   Publish tested image by commit and latest
2026-12-27T11:08:45Z success   Post Log in to Docker Hub
2026-12-27T11:08:45Z success   Post Run actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1
2026-12-27T11:08:45Z success   Complete job
```
