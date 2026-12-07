-- ======================================================================
-- 5. RETAIL_EDW.MART.DIM_CUSTOMER
-- ======================================================================
WITH sat_erp AS (
    SELECT *
    FROM RETAIL_EDW.RAW_VAULT.SAT_CUSTOMER_ERP
    QUALIFY ROW_NUMBER() OVER (PARTITION BY CUSTOMER_HASH_KEY ORDER BY LOAD_DT DESC) = 1
),
sat_tier AS (
    SELECT *
    FROM RETAIL_EDW.BUSINESS_VAULT.SAT_CUSTOMER_BUSINESS
    QUALIFY ROW_NUMBER() OVER (PARTITION BY CUSTOMER_HASH_KEY ORDER BY LOAD_DT DESC) = 1
)
SELECT
    hub.CUSTOMER_HASH_KEY,
    hub.CUSTKEY,
    sat_erp.NM,
    sat_erp.ADDR,
    sat_erp.PHONE,
    sat_erp.ACCTBAL,
    sat_erp.MKTSEGMENT,
    sat_tier.CUSTOMER_TIER,
    sat_erp.RECORD_SOURCE
FROM RETAIL_EDW.RAW_VAULT.HUB_CUSTOMER AS hub
LEFT JOIN sat_erp  ON sat_erp.CUSTOMER_HASH_KEY  = hub.CUSTOMER_HASH_KEY
LEFT JOIN sat_tier ON sat_tier.CUSTOMER_HASH_KEY = hub.CUSTOMER_HASH_KEY;

-- ======================================================================
-- 6. RETAIL_EDW.MART.FACT_ORDER_LINE
-- ======================================================================
WITH line_sat AS (
    SELECT *
    FROM RETAIL_EDW.RAW_VAULT.SAT_ORDER_LINE_ERP
    QUALIFY ROW_NUMBER() OVER (PARTITION BY LNK_ORDER_LINE_HASH_KEY ORDER BY LOAD_DT DESC) = 1
),
order_sat AS (
    SELECT *
    FROM RETAIL_EDW.RAW_VAULT.SAT_ORDER_ERP
    QUALIFY ROW_NUMBER() OVER (PARTITION BY LNK_ORDER_HASH_KEY ORDER BY LOAD_DT DESC) = 1
)
SELECT
    lol.LNK_ORDER_LINE_HASH_KEY,
    lo.LNK_ORDER_HASH_KEY,
    lo.CUSTOMER_HASH_KEY,
    lol.PRODUCT_HASH_KEY,
    lol.SUPPLIER_HASH_KEY,
    os.ORDERDT                                         AS ORDER_DT,
    ls.SHIPDT                                          AS SHIP_DT,
    ls.COMMITDT                                        AS COMMIT_DT,
    ls.RECEIPTDT                                       AS RECEIPT_DT,
    ho.ORDERKEY,
    lol.LINENUM,
    ls.QTY,
    ls.EXTENDEDPRICE                                   AS EXTENDED_PRICE,
    ls.DISCOUNT                                        AS DISCOUNT_PCT,
    ls.TAX                                             AS TAX_PCT,
    ROUND(ls.EXTENDEDPRICE * (1 - ls.DISCOUNT), 2)     AS NET_REVENUE,
    ps.SUPPLY_COST                                     AS UNIT_COST,
    ROUND(ls.QTY * ps.SUPPLY_COST, 2)                  AS LINE_COST,
    DATEDIFF('day', os.ORDERDT, ls.SHIPDT)             AS SHIP_DAYS,
    ls.RECEIPTDT > ls.COMMITDT                         AS IS_LATE,
    ls.RETURNFLAG                                      AS RETURN_FLAG,
    ls.LINESTAT                                        AS LINE_STAT,
    ls.SHIPMODE                                        AS SHIP_MODE
FROM RETAIL_EDW.RAW_VAULT.LNK_ORDER_LINE AS lol
JOIN line_sat AS ls             ON ls.LNK_ORDER_LINE_HASH_KEY = lol.LNK_ORDER_LINE_HASH_KEY
JOIN RETAIL_EDW.RAW_VAULT.HUB_ORDER AS ho       ON ho.ORDER_HASH_KEY = lol.ORDER_HASH_KEY
JOIN RETAIL_EDW.RAW_VAULT.LNK_ORDER AS lo       ON lo.ORDER_HASH_KEY = lol.ORDER_HASH_KEY
JOIN order_sat AS os            ON os.LNK_ORDER_HASH_KEY = lo.LNK_ORDER_HASH_KEY
-- Cost is snapshotted from the current supply position
LEFT JOIN RETAIL_EDW.MART.FACT_PRODUCT_SUPPLY AS ps
       ON ps.PRODUCT_HASH_KEY  = lol.PRODUCT_HASH_KEY
      AND ps.SUPPLIER_HASH_KEY = lol.SUPPLIER_HASH_KEY;

-- Also: LNK_SALE is missing its table comment. Paste this into its Comment:
-- Link: a retail sale ties a sale ticket to a loyalty customer (optional) and a store. Insert-only.