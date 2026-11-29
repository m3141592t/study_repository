WITH
most_popular_region AS 
( -- Расчет трех городов с наибольшим количеством заказов
SELECT
	region,
	COUNT(*) AS total_orders_in_reg
	FROM ds_ecom.users
	JOIN ds_ecom.orders USING(buyer_id)
	WHERE order_status IN ('Доставлено', 'Отменено')
	GROUP BY region
	ORDER BY total_orders_in_reg DESC
	LIMIT 3
),
orders_with_paym_info AS
( --Расчет количества покупок по промокоду и покупок с использованием рассрочки в заказах
	SELECT order_id, 
	SUM(CASE WHEN payment_type = 'промокод' THEN 1 ELSE 0 END) AS numb_of_used_promo,
	SUM(CASE WHEN payment_installments > 1 THEN 1 ELSE 0 END) AS numb_of_used_installments
	FROM ds_ecom.orders
	JOIN ds_ecom.order_payments USING(order_id)
	WHERE order_status IN ('Доставлено', 'Отменено')
	GROUP BY order_id
),
orders_cost AS 
( --Расчет стоимости заказа
	SELECT order_id, 
	SUM(price + delivery_cost) AS orders_cost
	FROM ds_ecom.orders
	JOIN ds_ecom.order_items USING(order_id)
	WHERE order_status IN ('Доставлено', 'Отменено')
	GROUP BY order_id
),
orders_review AS 
( -- Расчет среднего рейтинга заказов и пометка заказов с рейтингом
	SELECT order_id, 
	AVG(CASE WHEN review_score = 10 THEN 1
	WHEN review_score = 20 THEN 2 WHEN review_score = 30 THEN 3
	WHEN review_score = 40 THEN 4 WHEN review_score = 50 THEN 5 ELSE review_score END) AS avg_rating,
	1 AS with_rating --Заказы у которых есть рейтинг это значение будет единичным
	FROM ds_ecom.order_reviews
	JOIN ds_ecom.orders USING(order_id)
	WHERE order_status IN ('Доставлено', 'Отменено')
	GROUP BY order_id
),
calc_order_user_stat AS 
( -- Расчет данных для пользователей
	SELECT user_id, region, 
	MIN(order_purchase_ts) AS first_order_ts,
	MAX(order_purchase_ts) AS last_order_ts,
	COUNT(order_id) AS total_orders,
	SUM(CASE WHEN order_status = 'Отменено' THEN 1 ELSE 0 END) AS num_canceled_orders,
	SUM(with_rating) AS num_orders_with_rating,
	ROUND(AVG(avg_rating), 3) AS avg_order_rating,
	SUM(orders_cost) AS total_order_costs,
	ROUND(AVG(orders_cost), 3) AS avg_order_cost,
	SUM(numb_of_used_promo) AS num_orders_with_promo,
	SUM(numb_of_used_installments) AS num_installment_orders
	FROM ds_ecom.users AS u
	JOIN ds_ecom.orders AS o USING (buyer_id)
	LEFT JOIN orders_review USING(order_id)
	LEFT JOIN orders_cost USING(order_id)
	LEFT JOIN orders_with_paym_info USING(order_id)
	WHERE order_status IN ('Доставлено', 'Отменено') AND region IN (SELECT region FROM most_popular_region)
	GROUP BY user_id, region
),
baseClientsInfo AS 
( --Базовая информация о клиенте и времени его активности
SELECT user_id,
region,
first_order_ts,
last_order_ts,
last_order_ts - first_order_ts AS lifetime
FROM calc_order_user_stat 
), 
infAboutClientsOrders AS
( -- Информация о заказах клиента
SELECT user_id,
total_orders, 
avg_order_rating, 
num_orders_with_rating,
num_canceled_orders,
num_canceled_orders / total_orders::numeric AS canceled_orders_ratio
FROM calc_order_user_stat
),
infAboutPay AS 
( -- Информация о платежах
SELECT user_id, total_order_costs, avg_order_cost, num_installment_orders, num_orders_with_promo
FROM calc_order_user_stat
),
auxiliary_binary_signs AS 
( -- Вспомогательные бинарные признаки
SELECT user_id,
CASE WHEN num_installment_orders > 0 THEN 1 ELSE 0 END AS used_installments,
CASE WHEN num_canceled_orders > 0 THEN 1 ELSE 0 END AS used_cancel
FROM calc_order_user_stat
)
SELECT *
FROM baseClientsInfo
JOIN infAboutClientsOrders USING(user_id)
JOIN infAboutPay USING(user_id)
JOIN auxiliary_binary_signs USING(user_id)
ORDER BY total_orders DESC


