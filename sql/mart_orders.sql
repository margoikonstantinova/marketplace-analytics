WITH ord AS
  (SELECT o.order_id,
          o.order_date,
          o.status,
          o.buyer_id,
          o.total_amount
   FROM marketplace.orders o
   WHERE o.order_date >= '2024-06-01' AND o.order_date < '2025-06-01'),
     cte AS
  (SELECT 
-- orders
 o.order_id,
 o.order_date,
 o.status AS order_status,
 o.total_amount AS order_total_amount, 
 -- order_items
 oi.order_item_id,
 oi.quantity,
 oi.price_at_order_time, 
 -- products
 p.product_id,
 p.title AS product_title,
 p.description AS product_description,
 p.price AS product_price,
 p.stock_quantity, 
 -- categories
 c.category_id,
 c.name AS category_name,
 -- buyer
 ub.user_id AS buyer_user_id,
 ub.name AS buyer_name,
 ub.email AS buyer_email, 
 ub.registration_date AS buyer_registration_date,
 ub.is_active AS buyer_is_active, 
 -- seller
 us.user_id AS seller_user_id,
 us.name AS seller_name,
 us.email AS seller_email, 
 us.registration_date AS seller_registration_date,
 us.is_active AS seller_is_active, 
 -- reviews
 r.review_id,
 r.rating,
 r.comment,
 r.review_date
   FROM ord o 
   LEFT JOIN marketplace.users ub ON o.buyer_id = ub.user_id
   LEFT JOIN marketplace.order_items oi ON o.order_id = oi.order_id
   LEFT JOIN marketplace.products p ON oi.product_id = p.product_id 
   LEFT JOIN marketplace.users us ON p.seller_id = us.user_id
   LEFT JOIN marketplace.categories c ON p.category_id = c.category_id
   LEFT JOIN marketplace.reviews r ON r.user_id = ub.user_id
   AND r.product_id = p.product_id)
   
SELECT order_id,
       order_date,
       order_status,
       order_total_amount,
       order_item_id,
       quantity,
       price_at_order_time,
       product_id,
       product_description,
       product_title,
       product_price,
       stock_quantity,
       category_id,
       category_name,
       buyer_user_id,
       buyer_name,
       buyer_email,
       buyer_registration_date,
       buyer_is_active,
       seller_user_id,
       seller_name,
       seller_email,
       seller_registration_date,
       seller_is_active,
       review_id,
       rating,
       comment,
       review_date,
       CASE
           WHEN order_id IS NULL THEN NULL
           ELSE ROW_NUMBER() OVER (PARTITION BY order_id)
       END AS rn_order_id,
       CASE
           WHEN review_id IS NULL THEN NULL
           ELSE ROW_NUMBER() OVER (PARTITION BY review_id)
       END AS rn_review_id,
       SUM(quantity) OVER (PARTITION BY order_id) AS items_per_order,
       AVG(rating) OVER (PARTITION BY product_id) AS avg_product_rating
FROM cte;