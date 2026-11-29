-- ============================================================================
-- Датасеты дашборда (Apache Superset, виртуальные датасеты)
--
-- Два основных датасета дашборда - витрины mart_orders и mart_users
-- (см. mart_orders.sql и mart_users.sql).
-- Ниже - дополнительные датасеты для когортных и рейтинговых метрик,
-- которые нельзя корректно посчитать метрикой поверх витрины.
--
-- Каждый блок - самостоятельный запрос: Superset -> Datasets -> Create ->
-- Paste SQL. Главная временная колонка указана в комментарии к блоку.
-- ============================================================================


-- ----------------------------------------------------------------------------
-- 1. cohorts_ltv - LTV когорт по месяцам регистрации
-- Главная временная колонка: cohort_month
-- Выручка когорты за первые 3 месяца жизни / размер когорты.
-- Окно жизни задано в условии JOIN (не в WHERE): иначе пользователи без
-- покупок выпадут из знаменателя, и LTV завысится.
-- Когорты ограничены периодом анализа: у более ранних окно жизни лежит
-- до начала данных.
-- Когорты марта-мая 2025 неполные: окно обрезано границей периода.
-- ----------------------------------------------------------------------------
WITH cohorts AS (
    SELECT DATE_TRUNC('month', u.registration_date) AS cohort_month,
           COUNT(DISTINCT u.user_id) AS cohort_size,
           COALESCE(SUM(o.total_amount), 0) AS revenue_3m
    FROM marketplace.users u
    LEFT JOIN marketplace.orders o
        ON o.buyer_id = u.user_id
       AND o.order_date >= u.registration_date
       AND o.order_date < u.registration_date + INTERVAL '3 months'
       AND o.order_date < '2025-06-01'
    WHERE u.registration_date >= '2024-06-01'
      AND u.registration_date < '2025-06-01'
    GROUP BY 1
)
SELECT cohort_month,
       cohort_size,
       revenue_3m,
       revenue_3m / cohort_size AS ltv
FROM cohorts;


-- ----------------------------------------------------------------------------
-- 2. rr_cohorts - Retention Rate когорт по месяцам регистрации
-- Главная временная колонка: cohort_month
-- Доля когорты, купившая в первый месяц после регистрации.
-- Окно первого месяца - в CASE, период заказов - в условии JOIN,
-- ::float в числителе обязателен (целочисленное деление в PostgreSQL
-- отбрасывает дробную часть).
-- Майская когорта 2025 неполная: первый месяц жизни обрезан границей периода.
-- ----------------------------------------------------------------------------
WITH rr AS (
    SELECT DATE_TRUNC('month', u.registration_date) AS cohort_month,
           COUNT(DISTINCT u.user_id) AS cohort_size,
           COUNT(DISTINCT CASE WHEN o.order_date >= u.registration_date
                                 AND o.order_date < u.registration_date + INTERVAL '1 month'
                            THEN u.user_id END)::float
             / COUNT(DISTINCT u.user_id) AS retention_rate
    FROM marketplace.users u
    LEFT JOIN marketplace.orders o
           ON o.buyer_id = u.user_id
          AND o.order_date >= '2024-06-01' AND o.order_date < '2025-06-01'
    WHERE u.registration_date >= '2024-06-01'
      AND u.registration_date < '2025-06-01'
    GROUP BY 1
)
SELECT cohort_month,
       cohort_size,
       retention_rate
FROM rr;


-- ----------------------------------------------------------------------------
-- 3. cr_cohorts - Conversion Rate по месяцам регистрации
-- Главная временная колонка: cohort_month
-- Доля зарегистрированных пользователей, совершивших хотя бы одну покупку
-- в отчетном периоде. В отличие от LTV и Retention, окно наблюдения здесь -
-- весь период, одинаковый для всех когорт, поэтому когорты до 01.06.2024
-- включены: у пользователей, зарегистрировавшихся раньше, была возможность
-- купить в периоде.
-- Правая граница (май 2025) занижена: у когорты было несколько недель
-- на покупку, а не полный год.
-- ----------------------------------------------------------------------------
WITH cr AS (
    SELECT DATE_TRUNC('month', u.registration_date) AS cohort_month,
           COUNT(DISTINCT u.user_id) AS cohort_size,
           COUNT(DISTINCT CASE WHEN o.order_id IS NOT NULL THEN u.user_id END) AS buyers,
           COUNT(DISTINCT CASE WHEN o.order_id IS NOT NULL THEN u.user_id END)::float
             / COUNT(DISTINCT u.user_id) AS conversion_rate
    FROM marketplace.users u
    LEFT JOIN marketplace.orders o
           ON o.buyer_id = u.user_id
          AND o.order_date >= '2024-06-01' AND o.order_date < '2025-06-01'
    WHERE u.registration_date < '2025-06-01'
    GROUP BY 1
)
SELECT cohort_month,
       cohort_size,
       buyers,
       conversion_rate
FROM cr;


-- ----------------------------------------------------------------------------
-- 4. reviews_period - отзывы за период анализа
-- Главная временная колонка: review_date
-- Рейтинговые метрики дашборда (средняя оценка, распределение оценок,
-- количество отзывов). В витрине заказов отзыв размножается по строкам
-- позиций, поэтому считаем по исходной таблице отзывов с фильтром периода
-- по дате отзыва.
-- ----------------------------------------------------------------------------
SELECT review_id,
       user_id,
       product_id,
       rating,
       comment,
       review_date
FROM marketplace.reviews
WHERE review_date >= '2024-06-01'
  AND review_date < '2025-06-01';
