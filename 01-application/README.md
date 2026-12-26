# Приложение Hostcard

`GET /` возвращает HTML с именем хоста, локальным IP-адресом принятого соединения и полем `Author` из переменной `AUTHOR`. Если она не передана, отображается `unknown`. В контейнере имя и адрес относятся к обслужившему запрос экземпляру. `GET /health` возвращает HTTP 200 и `{"status":"ok"}`.

## Сборка и запуск

Для сборки и проверки нужны Docker Engine, Buildx и curl. Установка Docker и Buildx описана в [задаче 2](../02-ansible/README.md#подготовка). Команды выполняются из корня репозитория в Bash на Ubuntu. Для этой проверки используется порт 18080, поскольку порты 8081–8083 нужны Compose. Процесс в контейнере работает с UID и GID 10001.

~~~bash
sudo docker build --pull -t hostcard:lab-1 ./01-application
sudo docker run -d --rm --name hostcard-check -e AUTHOR=DemoAuthor -p 127.0.0.1:18080:8080 hostcard:lab-1
curl -fsi --retry 8 --retry-delay 1 --retry-all-errors http://127.0.0.1:18080/health
curl -fsS http://127.0.0.1:18080/
sudo docker stop hostcard-check
~~~

Ожидаются код 200 и имя DemoAuthor. Повторный запуск с другим `AUTHOR` не требует пересборки.

## Публикация

Создайте публичный репозиторий `hostcard` в Docker Hub. Введите его владельца по запросу и подтвердите вход в браузере. Для уже опубликованного [образа](https://hub.docker.com/r/mishamu/hostcard/tags) владелец — `mishamu`. Повторная отправка с тем же тегом может обновить его.

~~~bash
read -rp 'Docker Hub username: ' hub
image="$hub/hostcard:lab-1"
sudo docker tag hostcard:lab-1 "$image"
sudo docker login
sudo docker push "$image"
sudo docker logout
sudo docker pull "$image"
~~~

Последний шаг проверяет доступность после выхода из Docker Hub. Docker может повторно использовать локальные слои.
