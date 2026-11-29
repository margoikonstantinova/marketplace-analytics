--Q: Выведите топ-10 категорий с самым большим количеством
-- отменённых заказов (статус 'canceled') за период с '2025-04-01' по '2025-06-30'. 
SELECT ca.category_id,
       ca.name,
       count(DISTINCT o.order_id)
FROM marketplace.orders AS o
JOIN marketplace.order_items AS oi USING (order_id)
JOIN marketplace.products AS p USING (product_id)
JOIN marketplace.categories AS ca USING (category_id)
WHERE status = 'canceled'
  AND order_date >= '2025-04-01'
  AND order_date < '2025-07-01'
GROUP BY ca.category_id,
         ca.name
ORDER BY count(DISTINCT order_id) DESC
LIMIT 10;


--Q: Выведите топ-10 пользователей (email) с самой большой суммарной 
-- выручкой заказов без учёта отменённых за период с '2025-03-01' по '2025-05-31'. 
SELECT u.user_id,
       u.email,
       round(sum(o.total_amount)::numeric, 2) AS total
FROM marketplace.users AS u
JOIN marketplace.orders AS o ON u.user_id = o.buyer_id
WHERE status!='canceled'
  AND order_date >= '2025-03-01'
  AND order_date < '2025-06-01'
GROUP BY u.user_id,
         u.email
ORDER BY sum(o.total_amount) DESC
LIMIT 10;


--Q: Посчитайте для каждого пользователя и каждого месяца сумму заказов
-- (только со статусами 'paid' и 'shipped'), а затем вычислите нарастающий итог по месяцам.
WITH total_amount_per_user_month AS
  (SELECT o.buyer_id,
          DATE_TRUNC('month', o.order_date) AS month,
          sum(o.total_amount) AS monthly_total
   FROM marketplace.orders AS o
   WHERE o.status = 'paid'
     OR o.status = 'shipped'
   GROUP BY o.buyer_id,
            DATE_TRUNC('month', o.order_date))
SELECT buyer_id,
       month,
       monthly_total,
       SUM(monthly_total) OVER (PARTITION BY buyer_id
                                ORDER BY month) AS total
FROM total_amount_per_user_month
ORDER BY buyer_id,
         month;

--Q: Посчитайте конверсию — долю пользователей, которые сделали хотя бы один заказ. 
WITH all_users AS
  (SELECT COUNT(DISTINCT user_id)::NUMERIC AS total_users
   FROM marketplace.users),
     buyer_users AS
  (SELECT COUNT(DISTINCT buyer_id)::NUMERIC AS total_buyers
   FROM marketplace.orders)
SELECT ROUND(
               (SELECT total_buyers
                FROM buyer_users) /
               (SELECT total_users
                FROM all_users), 2) AS conversion_rate;


--Q: Посчитайте средний чек и округлите результат до двух знаков после запятой.
SELECT round((sum(o.total_amount) / count(DISTINCT order_id))::numeric, 2)
FROM marketplace.orders o;


--Q: Посчитайте, сколько товаров покупают в среднем в одном заказе. 
SELECT ROUND(AVG(total_items)::NUMERIC, 2) AS avg_items_per_order
FROM
  (SELECT order_id,
          SUM(quantity) AS total_items
   FROM marketplace.order_items
   GROUP BY order_id) AS order_totals;


--Q: Напишите запрос, который считает Retention Rate первого месяца для каждой когорты — 
-- отношение активных пользователей в первый месяц к количеству зарегистрированных пользователей. 
WITH cohorts AS
  (SELECT user_id,
          DATE_TRUNC('month', registration_date) AS cohort_month
   FROM marketplace.users),
     cohort_sizes AS
  (SELECT cohort_month,
          COUNT(DISTINCT user_id) AS total_users
   FROM cohorts
   GROUP BY cohort_month),
     active_users AS
  (SELECT DATE_TRUNC('month', u.registration_date) AS cohort_month,
          COUNT(DISTINCT o.buyer_id) AS active_users_first_month
   FROM marketplace.users u
   JOIN marketplace.orders o ON u.user_id = o.buyer_id
   WHERE o.order_date >= u.registration_date
     AND o.order_date < u.registration_date + INTERVAL '1 month'
   GROUP BY cohort_month)
SELECT cs.cohort_month,
       cs.total_users,
       COALESCE(au.active_users_first_month, 0) AS active_users_first_month,
       ROUND(COALESCE(au.active_users_first_month::NUMERIC, 0) / cs.total_users::NUMERIC, 4) AS retention_rate
FROM cohort_sizes cs
LEFT JOIN active_users au ON cs.cohort_month = au.cohort_month
ORDER BY cs.cohort_month;


--Q: Рассчитайте LTV на пользователя для каждой когорты: 
-- разделите суммарную выручку за 3 месяца на количество зарегистрированных пользователей в когорте. 
-- Если выручки нет, используйте 0.
WITH new_users AS
  (SELECT DISTINCT DATE_TRUNC('month', registration_date) AS cohort_month,
                   user_id,
                   registration_date
   FROM marketplace.users),
     active_users AS
  (SELECT order_date,
          buyer_id AS user_id,
          total_amount
   FROM marketplace.orders),
     monthly_retention AS
  (SELECT n.user_id,
          n.cohort_month,
          n.registration_date,
          a.order_date,
          a.total_amount
   FROM new_users n
   LEFT JOIN active_users a ON n.user_id = a.user_id
   AND a.order_date >= n.registration_date
   AND a.order_date < n.registration_date + INTERVAL '3 months')
SELECT cohort_month,
       COUNT(DISTINCT user_id) AS total_users,
       COALESCE(SUM(total_amount::numeric), 0) AS total_revenue,
       ROUND(COALESCE(SUM(total_amount::numeric), 0) / COUNT(DISTINCT user_id)::numeric, 2) AS ltv
FROM monthly_retention
GROUP BY cohort_month
ORDER BY cohort_month;

--Q: Рассчитайте ARPU — средний доход на одного зарегистрированного покупателя 
-- за период с '2025-01-01' по '2025-05-31'.
WITH revenue AS
  (SELECT SUM(total_amount) AS total
   FROM marketplace.orders
   WHERE status != 'canceled'
     AND order_date >= '2025-01-01'
     AND order_date < '2025-06-01')
SELECT ROUND(
               (SELECT total
                FROM revenue)::NUMERIC /
               (SELECT COUNT(DISTINCT user_id)::NUMERIC
                FROM marketplace.users
                WHERE registration_date <= '2025-05-31'), 0) AS arpu;


--Q: Рассчитайте DAU — количество уникальных активных пользователей по дням за май 2025. 
SELECT order_date::date AS order_day,
       COUNT(DISTINCT buyer_id) AS daily_active_users
FROM marketplace.orders
WHERE order_date >= '2025-05-01'
  AND order_date < '2025-06-01'
GROUP BY order_date::date
ORDER BY order_day;


--Q: Рассчитайте ARPPU — среднюю выручку на одного платящего пользователя за май 2025. 
WITH paying_users AS (
    SELECT 
    DISTINCT buyer_id
    FROM marketplace.orders
    WHERE status <> 'canceled'
      AND order_date >= '2025-05-01' AND order_date < '2025-06-01'
)
SELECT
    SUM(o.total_amount::NUMERIC) AS total_revenue,
    COUNT(DISTINCT pu.buyer_id) AS paying_users_count,
    ROUND(
        SUM(o.total_amount::NUMERIC) /
        NULLIF(COUNT(DISTINCT pu.buyer_id), 0),
        2--0
    ) AS arppu
FROM marketplace.orders o
JOIN paying_users pu
    ON o.buyer_id = pu.buyer_id
WHERE o.status <> 'canceled'
  AND o.order_date >= '2025-05-01' AND o.order_date < '2025-06-01';