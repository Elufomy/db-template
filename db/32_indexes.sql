CREATE INDEX IF NOT EXISTS orders_restaurant_created_idx
    ON orders (restaurant_id, created_at DESC)
    INCLUDE (id, status);

CREATE INDEX IF NOT EXISTS orders_status_created_idx
    ON orders (status, created_at DESC)
    INCLUDE (id, customer_email);

CREATE INDEX IF NOT EXISTS orders_courier_id_idx
    ON orders (courier_id);

CREATE INDEX IF NOT EXISTS orders_active_courier_idx
    ON orders (courier_id, created_at DESC)
    INCLUDE (id, customer_email)
    WHERE courier_id IS NOT NULL
      AND status IN ('готовится', 'в пути');

CREATE INDEX IF NOT EXISTS dishes_restaurant_id_idx
    ON dishes (restaurant_id);

CREATE INDEX IF NOT EXISTS order_items_dish_id_idx
    ON order_items (dish_id);

CREATE INDEX IF NOT EXISTS orders_address_fts_gin_idx
    ON orders USING gin (to_tsvector('russian', address));

VACUUM (ANALYZE) orders;
