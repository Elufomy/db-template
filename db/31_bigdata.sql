SELECT setseed(0.5);

INSERT INTO orders (
    customer_email,
    restaurant_id,
    courier_id,
    address,
    status,
    created_at,
    min_check
)
SELECT
    'client_big_' || g || '@test.ru',
    r.id,
    NULL,
    CASE
        WHEN g % 100 = 0 THEN 'ул. Космическая, ' || g
        ELSE 'ул. Тестовая, ' || g
    END,
    CASE
        WHEN g % 100 < 70 THEN 'доставлен'
        WHEN g % 100 < 80 THEN 'новый'
        WHEN g % 100 < 90 THEN 'обрабатывается'
        ELSE 'отменён'
    END,
    now() - random() * interval '365 days',
    round((random() * 2000 + 300)::numeric, 2)
FROM generate_series(
    1,
    GREATEST(0, 100000 - (SELECT COUNT(*) FROM orders))
) AS s(g)
CROSS JOIN LATERAL (
    SELECT id
    FROM restaurants
    ORDER BY id
    OFFSET (
        (g - 1) % (SELECT COUNT(*) FROM restaurants)
    )
    LIMIT 1
) AS r;

VACUUM ANALYZE orders;