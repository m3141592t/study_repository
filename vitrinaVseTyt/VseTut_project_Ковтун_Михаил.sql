WITH
calc_order_user_stat AS (
	SELECT user_id, MIN(order_purchase_ts) AS first_order_ts,
	MAX(order_purchase_ts) AS last_order_ts,
	COUNT(order_id) AS total_orders,
	SUM(CASE WHEN order_status = 'Отменено' THEN 1 ELSE 0 END) AS num_canceled_orders
	FROM ds_ecom.users AS u
	JOIN ds_ecom.orders AS o USING (buyer_id)
	WHERE order_status IN ('Доставлено', 'Отменено')
	GROUP BY user_id
),
calc_review_user_stat AS (
SELECT user_id,
AVG(CASE WHEN review_score = 10 THEN 1
WHEN review_score = 20 THEN 2 WHEN review_score = 30 THEN 3
WHEN review_score = 40 THEN 4 WHEN review_score = 50 THEN 5 ELSE review_score END) AS avg_order_rating,
COUNT(order_id) AS num_orders_with_rating
FROM ds_ecom.order_reviews
JOIN ds_ecom.orders USING(order_id)
JOIN ds_ecom.users USING(buyer_id)
WHERE order_status IN ('Доставлено', 'Отменено')
GROUP BY user_id
),
calcul_orders_costs AS(
	SELECT buyer_id, SUM(price + delivery_cost) AS orders_cost
	FROM ds_ecom.orders
	JOIN ds_ecom.order_items USING(order_id)
	WHERE order_status IN ('Доставлено', 'Отменено')
	GROUP BY buyer_id
),
calcul_items_user_stat AS (
	SELECT user_id, SUM(orders_cost) AS total_order_costs,
	AVG(orders_cost) AS avg_order_cost
	FROM calcul_orders_costs
	JOIN ds_ecom.users USING(buyer_id)
	GROUP BY user_id
),
calcul_payments_stat AS(
	SELECT buyer_id, SUM(CASE WHEN payment_installments != 1 THEN 1 ELSE 0 END) AS num_installment,
	SUM(CASE WHEN payment_type = 'промокод' THEN 1 ELSE 0 END) AS num_with_promo
	FROM ds_ecom.order_payments 
	JOIN ds_ecom.orders USING(order_id)
	WHERE order_status IN ('Доставлено', 'Отменено')
	GROUP BY buyer_id
),
calcul_payments_stat_by_users AS(
	SELECT user_id, SUM(num_installment) AS num_installment_orders,
	SUM(num_with_promo) AS num_orders_with_promo
	FROM calcul_payments_stat
	JOIN ds_ecom.users USING(buyer_id)
	GROUP BY user_id
),
baseClientsInfo AS (
SELECT user_id,
region,
first_order_ts,
last_order_ts,
last_order_ts - first_order_ts AS lifetime
FROM ds_ecom.users
JOIN calc_order_user_stat USING(user_id)
ORDER BY lifetime DESC
), 
infAboutClientsOrders AS(
SELECT user_id,
total_orders, 
avg_order_rating, 
num_orders_with_rating,
num_canceled_orders,
num_canceled_orders / total_orders::numeric AS canceled_orders_ratio
FROM calc_review_user_stat
JOIN calc_order_user_stat USING(user_id)
),
infAboutPay AS (
SELECT user_id, total_order_costs, avg_order_cost, num_installment_orders, num_orders_with_promo
FROM calcul_items_user_stat
JOIN calcul_payments_stat_by_users USING(user_id)
),
auxiliary_binary_signs AS (
SELECT user_id,
CASE WHEN num_installment_orders > 0 THEN 1 ELSE 0 END AS used_installments,
CASE WHEN num_canceled_orders > 0 THEN 1 ELSE 0 END AS used_cancel
FROM calc_order_user_stat
JOIN calcul_payments_stat_by_users USING(user_id)
)
SELECT *
FROM baseClientsInfo
JOIN infAboutClientsOrders USING(user_id)
JOIN infAboutPay USING(user_id)
JOIN auxiliary_binary_signs USING(user_id)
WHERE region IN ('Москва', 'Санкт-Петербург', 'Новосибирск')
ORDER BY total_orders DESC


