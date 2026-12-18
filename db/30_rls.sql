ALTER TABLE orders ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_sees_own ON orders;
CREATE POLICY user_sees_own ON orders
    FOR SELECT
    USING (customer_email = current_user);
