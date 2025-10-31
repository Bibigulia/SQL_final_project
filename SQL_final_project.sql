# 1. Клиенты с непрерывной историей за год
# клиенты, у которых транзакции в каждом месяце с 2015-06-01 по 2016-05-31
# средн.чек за весь период
# средн.сумма покупок за месяц 
# кол-во операций 

WITH monthly_ops AS (
    SELECT
        id_client,
        DATE_FORMAT(date_new, '%Y-%m') AS ym,
        COUNT(*) AS ops_month,
        SUM(sum_payment) AS sum_month
    FROM transactions_info
    WHERE date_new BETWEEN '2015-06-01' AND '2016-05-31'
    GROUP BY id_client, ym
),
clients_12m AS (
    SELECT
        id_client
    FROM monthly_ops
    GROUP BY id_client
    HAVING COUNT(DISTINCT ym) = 12
)
SELECT
    c.id_client,
    COUNT(t.id_check) AS total_ops,
    ROUND(AVG(t.sum_payment), 2) AS avg_check,
    ROUND(SUM(t.sum_payment) / 12, 2) AS avg_monthly_sum
FROM transactions_info t
JOIN clients_12m c ON t.id_client = c.id_client
WHERE t.date_new BETWEEN '2015-06-01' AND '2016-05-31'
GROUP BY c.id_client;


# 2. Информация в разрезе месяцев 
#а)средняя сумма чека 
#b) сред.кол-во операций на клиента 
#с) сред.кол-во клиентов, совершавшие операции 
#d) доля операций и доля суммы оо годового итога 


WITH total_year AS (
    SELECT
        COUNT(*) AS total_ops_year,
        SUM(sum_payment) AS total_sum_year
    FROM transactions_info
    WHERE date_new BETWEEN '2015-06-01' AND '2016-05-31'
),
monthly AS (
    SELECT
        DATE_FORMAT(t.date_new, '%Y-%m') AS ym,
        COUNT(*) AS total_ops,
        SUM(t.sum_payment) AS total_sum,
        AVG(t.sum_payment) AS avg_check,
        COUNT(DISTINCT t.id_client) AS unique_clients
    FROM transactions_info t
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-05-31'
    GROUP BY ym
)
SELECT
    m.ym,
    ROUND(m.avg_check, 2) AS avg_check,
    ROUND(m.total_ops / m.unique_clients, 2) AS avg_ops_per_client,
    m.unique_clients,
    ROUND(100 * m.total_ops / y.total_ops_year, 2) AS share_ops_pct,
    ROUND(100 * m.total_sum / y.total_sum_year, 2) AS share_sum_pct
FROM monthly m
CROSS JOIN total_year y
ORDER BY m.ym;

#e) % соотношение M/F/NA в каждом месяце с их долей затрат

WITH month_gender AS (
    SELECT
        DATE_FORMAT(t.date_new, '%Y-%m') AS ym,
        COALESCE(c.gender, 'NA') AS gender,
        COUNT(*) AS ops,
        SUM(t.sum_payment) AS spend
    FROM transactions_info t
    LEFT JOIN customer_info c ON t.id_client = c.id_client
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-05-31'
    GROUP BY ym, gender
),
month_total AS (
    SELECT
        ym,
        SUM(ops) AS total_ops,
        SUM(spend) AS total_spend
    FROM month_gender
    GROUP BY ym
)
SELECT
    g.ym,
    g.gender,
    g.ops,
    g.spend,
    ROUND(100 * g.ops / t.total_ops, 2) AS share_ops_pct,
    ROUND(100 * g.spend / t.total_spend, 2) AS share_spend_pct
FROM month_gender g
JOIN month_total t USING(ym)
ORDER BY g.ym, g.gender;


# Возрастные группы (с шагом 10 лет) 
# группировка по возрасту 
# сумма и кол-во операций за весь период для каждой группы 
# средн.значния и % поквартально 

WITH age_groups AS (
    SELECT
        id_client,
        CASE
            WHEN age IS NULL THEN 'NA'
            WHEN age < 10 THEN '0-9'
            WHEN age < 20 THEN '10-19'
            WHEN age < 30 THEN '20-29'
            WHEN age < 40 THEN '30-39'
            WHEN age < 50 THEN '40-49'
            WHEN age < 60 THEN '50-59'
            ELSE '60+'
        END AS age_group
    FROM customer_info
),
trx AS (
    SELECT
        t.*,
        a.age_group,
        QUARTER(t.date_new) + (YEAR(t.date_new) - 2015) * 4 AS quarter_index
    FROM transactions_info t
    LEFT JOIN age_groups a ON t.id_client = a.id_client
    WHERE t.date_new BETWEEN '2015-06-01' AND '2016-05-31'
)
SELECT
    age_group,
    quarter_index,
    COUNT(*) AS total_ops,
    SUM(sum_payment) AS total_sum,
    ROUND(AVG(sum_payment), 2) AS avg_check,
    ROUND(100 * SUM(sum_payment) /
        (SUM(SUM(sum_payment)) OVER (PARTITION BY quarter_index)), 2) AS share_sum_pct
FROM trx
GROUP BY age_group, quarter_index
ORDER BY quarter_index, age_group;

