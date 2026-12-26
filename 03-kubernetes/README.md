# Hostcard в Kubernetes

Стенд рассчитан на одну Ubuntu VM с архитектурой amd64. K3s запускает Traefik на порту `30080` через NodePort. Системный Nginx продолжает слушать порт `80`. В пространстве имён `card` Ingress направляет запросы в Service типа ClusterIP, за которым работают три реплики Hostcard.

## Развёртывание из корня проекта

```bash
bash 03-kubernetes/deploy.sh
```

Для первого запуска нужны sudo, curl, tar, Python 3 и доступ к сети. Скрипт ставит K3s без ServiceLB на чистую VM, настраивает встроенный Traefik и выполняет Helm upgrade с установкой при первом запуске. Образ и автор берутся из [lab.yaml](../lab.yaml). Значение `AUTHOR` передаётся через ConfigMap. При изменении автора повторный запуск обновляет Pod через изменение аннотации шаблона.

## Проверка

```bash
bash 03-kubernetes/check.sh
sudo k3s kubectl -n card get deploy,pods,svc,ingress
```

Ожидаются `3/3` готовых реплики и ответ `{"status":"ok"}` на `/health`. Итоговая строка содержит адрес приложения. Если на этой же VM развёрнута задача 2, отдельно проверьте Nginx и Docker Compose командой `bash 02-ansible/check.sh` из корня репозитория. Все реплики зависят от одной VM.
