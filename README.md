# Мій власний мікросервісний проєкт

Це репозиторій для навчального проєкту в межах курсу "DevOps CI/CD".

## Мета

Навчитися основам роботи з Git і GitHub, а також контейнеризації Django-застосунку за допомогою Docker.

## Lesson 4. Docker

Проєкт містить Django, PostgreSQL і Nginx, зібрані через Docker Compose.

### Запуск

```bash
docker compose up -d
```

Після старту відкрийте [http://localhost](http://localhost).

Зупинка контейнерів:

```bash
docker compose down
```

Щоб видалити дані PostgreSQL разом із контейнерами:

```bash
docker compose down -v
```
