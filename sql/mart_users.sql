WITH ord AS
  (SELECT o.order_id,
          o.order_date,
          o.status,
          o.buyer_id,
          o.total_amount
   FROM marketplace.orders o
   WHERE o.order_date BETWEEN '01-06-2024' AND '31-05-2025'),
     usr AS
  (SELECT u.user_id,
          u.name,
          u.email,
          u.registration_date,
          u.user_type,
          u.is_active
   FROM marketplace.users u
   WHERE u.registration_date <= '31-05-2025'),
     cte AS
  (SELECT u.user_id,
          u.name,
          u.email,
          u.registration_date,
          u.user_type,
          u.is_active,
          o.order_id,
          o.order_date,
          o.total_amount,
          o.status
   FROM usr u
   LEFT JOIN ord o ON o.buyer_id = u.user_id)
   
SELECT user_id,
       name,
       email,
       user_type,
       registration_date,
       is_active,
       order_id,
       order_date,
       status,
       total_amount
FROM cte