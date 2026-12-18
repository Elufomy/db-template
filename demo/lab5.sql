-- 1. в таблице не меньше 100 000 заказов
-- expect: value 100000
SELECT CASE
    WHEN COUNT(*) >= 100000 THEN 100000
    ELSE COUNT(*)
END
FROM orders;

-- 2. поиск заказов ресторана за период без составного индекса
-- expect: plan seq
BEGIN;
DROP INDEX orders_restaurant_created_idx;
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, status, created_at
FROM orders
WHERE restaurant_id = 3
  AND created_at >= now() - interval '30 days'
ORDER BY created_at DESC
LIMIT 100;
ROLLBACK;

-- 3. то же что 2 но с составным покрывающим индексом
-- expect: plan only
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, status, created_at
FROM orders
WHERE restaurant_id = 3
  AND created_at >= now() - interval '30 days'
ORDER BY created_at DESC
LIMIT 100;

-- 4. поиск новых заказов за неделю без индекса по статусу и дате
-- expect: plan seq
BEGIN;
DROP INDEX orders_status_created_idx;
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, customer_email, created_at
FROM orders
WHERE status = 'новый'
  AND created_at >= now() - interval '7 days'
ORDER BY created_at DESC
LIMIT 100;
ROLLBACK;

-- 5. то же что 4 но с составным покрывающим индексом
-- expect: plan only
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, customer_email, created_at
FROM orders
WHERE status = 'новый'
  AND created_at >= now() - interval '7 days'
ORDER BY created_at DESC
LIMIT 100;

-- 6. активные заказы курьера без частичного индекса
-- expect: plan seq
BEGIN;
DROP INDEX orders_active_courier_idx;
DROP INDEX orders_courier_id_idx;
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, customer_email, created_at
FROM orders
WHERE courier_id = 4
  AND status IN ('готовится', 'в пути')
ORDER BY created_at DESC;
ROLLBACK;

-- 7. то же что 6 но с частичным индексом
-- expect: plan orders_active_courier_idx
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, customer_email, created_at
FROM orders
WHERE courier_id = 4
  AND status IN ('готовится', 'в пути')
ORDER BY created_at DESC;

-- 8. покрывающий частичный индекс позволяет читать только индекс
-- expect: plan only
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, customer_email, created_at
FROM orders
WHERE courier_id = 4
  AND status IN ('готовится', 'в пути')
ORDER BY created_at DESC;

-- 9. Индекс по статус есть но он невыгоден для выборки почти всей таблицы
-- expect: plan seq
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM orders
WHERE status IN (
    'новый', 'обрабатывается', 'готовится',
    'в пути', 'отменён', 'доставлен'
);

-- 10. полнотекстовый поиск адреса через гин
-- expect: plan orders_address_fts_gin_idx
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, address
FROM orders
WHERE to_tsvector('russian', address) @@ plainto_tsquery('russian', 'Космическая');

-- 11. лайк(ииииии) ищет подстроку полным сканированием
-- expect: plan seq
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, address
FROM orders
WHERE address LIKE '%Космическая%';

-- 12. размер таблицы, всех её индексов, общий размер
-- expect: rows 1
SELECT
    pg_size_pretty(pg_relation_size('orders')) AS table_size,
    pg_size_pretty(pg_indexes_size('orders')) AS indexes_size,
    pg_size_pretty(pg_total_relation_size('orders')) AS total_size;

-- 13. размеры индексов заказов
-- expect: rows
SELECT
    indexrelname AS index_name,
    pg_size_pretty(pg_relation_size(indexrelid)) AS size
FROM pg_stat_user_indexes
WHERE relname = 'orders'
ORDER BY indexrelname;

-- 14. внешние ключи таблиц с большим числом строк имеют поддерживающие индексы
-- expect: rows
SELECT
    tablename,
    indexname,
    indexdef
FROM pg_indexes
WHERE schemaname = 'public'
  AND indexname IN (
      'orders_restaurant_created_idx',
      'orders_courier_id_idx',
      'dishes_restaurant_id_idx',
      'order_items_pkey',
      'order_items_dish_id_idx'
  )
ORDER BY tablename, indexname;
