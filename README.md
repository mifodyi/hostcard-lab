# Hostcard

Веб-приложение на FastAPI показывает, какой экземпляр обслужил HTTP-запрос. На VM Nginx принимает запросы на порту 80 и распределяет их между тремя контейнерами. Каждый контейнер слушает порт 8080.

| Раздел | Содержание |
|---|---|
| [01-application](01-application/README.md) | Исходный код, Dockerfile, сборка, запуск и публикация |
| [02-ansible](02-ansible/README.md) | Установка Docker, запуск через Compose, настройка Nginx, проверка распределения запросов |
| [03-kubernetes](03-kubernetes/README.md) | K3s, Helm, три реплики, ConfigMap, пробы и Ingress через Traefik |
| [04-cicd-observability](04-cicd-observability/README.md) | GitHub Actions, тестовый деплой в kind, Prometheus, Grafana и два правила оповещения |

Образ на [Docker Hub](https://hub.docker.com/r/mishamu/hostcard/tags) — `mishamu/hostcard:lab-1`. Имя образа и значение `AUTHOR` для стенда задаются в [lab.yaml](lab.yaml).
