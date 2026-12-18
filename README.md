
# Доставка еды

Тема № 9: **Доставка еды**. База хранит данные о ресторанах, их меню, курьерах, заказах клиентов и позициях этих заказов. Нужна сервису доставки, чтобы принимать заказы, назначать курьеров и считать стоимость.

| | |
| --- | --- |
| Главная таблица | `orders` |
| Связь N:M | `orders` и `dishes` через `order_items` |
| Бизнес-правило | У курьера не больше 3 активных заказов |
| СУБД | PostgreSQL 17 в Docker |

## Описание предметной области

Система автоматизирует доставку еды из ресторанов. Клиенты оформляют заказы через приложение: выбирают ресторан, блюда и адрес доставки. Рестораны публикуют меню, у каждого блюда указаны категория, состав, КБЖУ, вес и цена. Курьеры привязаны к районам города и перемещаются на разном транспорте — пешком, на велосипеде или на машине. Каждый заказ состоит из нескольких позиций, одна позиция — это блюдо и его количество. У одного заказа один ресторан и один курьер, но курьер может везти много заказов, а ресторан — принимать много заказов. Одно и то же блюдо может входить в разные заказы, поэтому между заказами и блюдами реализована связь «многие ко многим» через таблицу `order_items`.

## Задания курса

Правила курса, установка и порядок сдачи: [docs/README.md](docs/README.md).

| Лаба | Задание |
| --- | --- |
| 1. Модель данных и схема | [docs/lab-1.md](docs/lab-1.md) |
| 2. Запросы | [docs/lab-2.md](docs/lab-2.md) |
| 3. Логика в базе | [docs/lab-3.md](docs/lab-3.md) |
| 4. Транзакции и доступ | [docs/lab-4.md](docs/lab-4.md) |
| 5. Производительность | [docs/lab-5.md](docs/lab-5.md) |
| Витрина к защите | [docs/showcase.md](docs/showcase.md) |

## Как запустить

```bash
cp .env.example .env          # пароли и порт
docker compose up -d          # при первом запуске выполняются скрипты из db/
dbcheck run demo/lab1.sql     # сценарий лабы 1
```

## ER-диаграмма

```mermaid
erDiagram
    restaurants ||--o{ dishes : "готовит"
    restaurants ||--o{ orders : "принимает"
    couriers    ||--o{ orders : "доставляет"
    orders      ||--o{ order_items : "содержит"
    dishes      ||--o{ order_items : "входит в"

    restaurants {
        int id PK
        text name
        text address
        text type
        text phone
        numeric rating
        text area
    }
    dishes {
        int id PK
        int restaurant_id FK
        text name
        text category
        int calories
        int weight_g
        numeric price
    }
    couriers {
        int id PK
        text courier_number
        text full_name
        text transport_type
        text district
        text status
    }
    orders {
        int id PK
        text customer_email
        int restaurant_id FK
        int courier_id FK
        text address
        text status
        timestamptz created_at
    }
    order_items {
        int order_id PK,FK
        int dish_id PK,FK
        int quantity
        numeric price_at_order
    }
```

## Ограничения

| Ограничение | Таблица и колонки | Зачем |
| --- | --- | --- |
| `UNIQUE` | `restaurants.name` | Название ресторана не должно повторяться |
| `UNIQUE` | `couriers.courier_number` | Номер курьера уникален |
| `CHECK` | `dishes.price > 0` | Цена не может быть отрицательной или нулём |
| `CHECK` | `dishes.weight_g > 0` | Вес блюда должен быть положительным |
| `CHECK` | `couriers.transport_type IN (...)` | Только пеший, машина или велосипед |
| `CHECK` | `orders.status IN (...)` | Статус заказа — из фиксированного набора |

## Нормализация

Схема приведена к третьей нормальной форме (3НФ):

- **1НФ:** в каждой ячейке одно значение. Ингредиенты хранятся строкой, а список блюд заказа вынесен в отдельную таблицу `order_items`.
- **2НФ:** в таблице `order_items` составной первичный ключ `(order_id, dish_id)`. Поля `quantity` и `price_at_order` зависят от обоих ключей.
- **3НФ:** транзитивных зависимостей нет. Название ресторана хранится только в таблице `restaurants`, а в `dishes` и `orders` используются внешние ключи (`restaurant_id`).

Сознательная денормализация: в `order_items` хранится `price_at_order`, чтобы зафиксировать историческую цену блюда на момент заказа.


## Производительность

Главная таблица — `orders`. В базе содержится 101 012 заказов.

### Сравнение производительности запросов

Результаты `EXPLAIN ANALYZE` до и после создания индексов:

| Запрос | План до индекса | Время до | План после индекса | Время после |
| --- | --- | ---: | --- | ---: |
| Заказы ресторана за последние 30 дней | `Seq Scan` | 38.57 мс | `Index Only Scan` | 0.15 мс |
| Новые заказы за последние 7 дней | `Seq Scan` | 16.76 мс | `Index Only Scan` | 0.33 мс |
| Активные заказы курьера | `Seq Scan` | 14.85 мс | `Index Only Scan` | 0.09 мс |

Время выполнения зависит от состояния кеша и окружения. Указаны результаты конкретного запуска `dbcheck`.

### Использованные индексы

- `orders_restaurant_created_idx` — составной индекс по ресторану и дате создания заказа.
- `orders_status_created_idx` — составной индекс по статусу и дате создания заказа.
- `orders_courier_id_idx` — индекс внешнего ключа курьера.
- `orders_active_courier_idx` — частичный покрывающий индекс активных заказов курьеров.
- `dishes_restaurant_id_idx` — индекс внешнего ключа ресторана в таблице блюд.
- `order_items_dish_id_idx` — индекс внешнего ключа блюда.
- `orders_address_fts_gin_idx` — GIN-индекс для полнотекстового поиска по адресу.

### Когда индекс не используется

При выборке заказов по всем статусам PostgreSQL выбирает `Seq Scan`, поскольку запрос возвращает почти всю таблицу. Последовательное чтение в этом случае выгоднее использования индекса.

При поиске подстроки через `LIKE '%Космическая%'` также выполняется `Seq Scan`. Обычный B-tree и полнотекстовый GIN-индекс не предназначены для поиска произвольной подстроки таким способом.

Для полнотекстового поиска используется GIN-индекс с `to_tsvector('russian', address)`.

### Размеры таблицы и индексов

Результаты `pg_size_pretty`:

| Объект | Размер |
| --- | ---: |
| Таблица `orders` | 14 MB |
| Индексы таблицы `orders` | 22 MB |
| Таблица и индексы вместе | 37 MB |

### Размеры отдельных индексов

| Индекс | Размер |
| --- | ---: |
| `orders_active_courier_idx` | 48 kB |
| `orders_address_fts_gin_idx` | 5 760 kB |
| `orders_courier_id_idx` | 712 kB |
| `orders_pkey` | 2 224 kB |
| `orders_restaurant_created_idx` | 5 816 kB |
| `orders_status_created_idx` | 8 208 kB |

### Индексы внешних ключей

- `orders(restaurant_id)` — `orders_restaurant_created_idx`;
- `orders(courier_id)` — `orders_courier_id_idx`;
- `dishes(restaurant_id)` — `dishes_restaurant_id_idx`;
- `order_items(order_id)` — первичный ключ `order_items_pkey`;
- `order_items(dish_id)` — `order_items_dish_id_idx`.

После создания индексов выполняется `VACUUM (ANALYZE) orders`, чтобы обновить статистику и обеспечить возможность использования `Index Only Scan`.


## Что сделано по лабам

| Лаба | Что сделано | Сценарий |
| --- | --- | --- |
| 1 | Схема (5 таблиц, N:M, ограничения), данные, три плохие вставки, генератор на 1000+ строк | `demo/lab1.sql`, `db/03_generate.sql` |
| 2 | 16 запросов (JOIN, GROUP BY, подзапросы, DML, CTE) | `demo/lab2.sql` |
| 3 | Представления, функции, процедура, триггеры (правило 3-х заказов, updated_at, журнал jsonb) | `demo/lab3.sql`, `db/10_views.sql`, `db/11_functions.sql`, `db/12_triggers.sql` |
| 4 | Транзакции и откат при ошибках, конкурентный доступ, защита от гонок, уровни изоляции, взаимные блокировки, роли пользователей, RLS и резервное копирование | `demo/lab4.sql`, `demo/race.sql`, `demo/race_fixed.sql`, `demo/isolation_rc.sql`, `demo/isolation_rr.sql`, `demo/deadlock.sql`, `db/30_rls.sql`, `demo/rls.sql`, `scripts/backup.ps1` |
| 5 | 100 000+ заказов, планы запросов до/после, составные и частичный покрывающий индексы, индексы внешних ключей, полнотекстовый поиск | `db/31_bigdata.sql`, `db/32_indexes.sql`, `demo/lab5.sql` |
