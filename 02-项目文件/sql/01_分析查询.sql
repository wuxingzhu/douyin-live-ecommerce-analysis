-- 选择数据库
USE douyin_live;

-- ============================================
-- Q1: 整体流量结构和转化效果对比（验证H2）
-- ============================================
-- H2假设：付费流量转化率更高
SELECT 
    '自然流量' as traffic_type,
    ROUND(SUM(total_natural_flow), 0) as total_traffic,
    ROUND(SUM(PAY_UCNT), 0) as total_payers,
    ROUND(SUM(PAY_ORDER_GMV), 0) as total_gmv,
    ROUND(SUM(PAY_UCNT) / NULLIF(SUM(UV_VALUE), 0) * 100, 2) as conversion_rate,
    ROUND(SUM(PAY_ORDER_GMV) / NULLIF(SUM(PAY_UCNT), 0), 2) as avg_order_value
FROM live_flow_data
WHERE UV_VALUE > 0

UNION ALL

SELECT 
    '付费流量' as traffic_type,
    ROUND(SUM(total_pay_flow), 0),
    ROUND(SUM(PAY_UCNT), 0),
    ROUND(SUM(PAY_ORDER_GMV), 0),
    ROUND(SUM(PAY_UCNT) / NULLIF(SUM(UV_VALUE), 0) * 100, 2),
    ROUND(SUM(PAY_ORDER_GMV) / NULLIF(SUM(PAY_UCNT), 0), 2)
FROM live_flow_data
WHERE UV_VALUE > 0;
-- ============================================
-- Q2: 各流量渠道详细对比（细化分析）
-- ============================================
SELECT 
    '直播推荐' as channel_name,
    ROUND(SUM(natural_直播推荐), 0) as traffic,
    ROUND(SUM(PAY_UCNT), 0) as payers,
    ROUND(SUM(PAY_ORDER_GMV), 0) as gmv,
    ROUND(SUM(PAY_UCNT) / NULLIF(SUM(UV_VALUE), 0) * 100, 2) as cvr
FROM live_flow_data
WHERE UV_VALUE > 0

UNION ALL

SELECT 
    '抖音商城推荐',
    ROUND(SUM(natural_抖音商城推荐), 0),
    ROUND(SUM(PAY_UCNT), 0),
    ROUND(SUM(PAY_ORDER_GMV), 0),
    ROUND(SUM(PAY_UCNT) / NULLIF(SUM(UV_VALUE), 0) * 100, 2)
FROM live_flow_data
WHERE UV_VALUE > 0

UNION ALL

SELECT 
    '关注',
    ROUND(SUM(natural_关注), 0),
    ROUND(SUM(PAY_UCNT), 0),
    ROUND(SUM(PAY_ORDER_GMV), 0),
    ROUND(SUM(PAY_UCNT) / NULLIF(SUM(UV_VALUE), 0) * 100, 2)
FROM live_flow_data
WHERE UV_VALUE > 0

UNION ALL

SELECT 
    '千川PC版（付费）',
    ROUND(SUM(pay_千川PC版), 0),
    ROUND(SUM(PAY_UCNT), 0),
    ROUND(SUM(PAY_ORDER_GMV), 0),
    ROUND(SUM(PAY_UCNT) / NULLIF(SUM(UV_VALUE), 0) * 100, 2)
FROM live_flow_data
WHERE UV_VALUE > 0

ORDER BY cvr DESC;
-- ============================================
-- Q3: 双十一当天 vs 预热期对比（验证H3）
-- ============================================
-- H3假设：双十一当天转化率最高
SELECT 
    CASE 
        WHEN is_double11 = 1 THEN '双十一当天(11月11日)'
        ELSE '预热期(11月1-10日)'
    END as period,
    COUNT(DISTINCT date) as days,
    ROUND(SUM(UV_VALUE), 0) as total_visitors,
    ROUND(SUM(PAY_UCNT), 0) as total_payers,
    ROUND(SUM(PAY_ORDER_GMV), 0) as total_gmv,
    ROUND(SUM(PAY_UCNT) / NULLIF(SUM(UV_VALUE), 0) * 100, 2) as cvr,
    ROUND(SUM(total_pay_flow) / NULLIF(SUM(total_natural_flow + total_pay_flow), 0) * 100, 2) as pay_ratio
FROM live_flow_data
WHERE UV_VALUE > 0
GROUP BY is_double11;
-- ============================================
-- Q4: 小时级转化率分析（找最佳投放时段）
-- ============================================
SELECT 
    hour,
    ROUND(SUM(UV_VALUE), 0) as visitors,
    ROUND(SUM(PAY_UCNT), 0) as payers,
    ROUND(SUM(PAY_ORDER_GMV), 0) as gmv,
    ROUND(SUM(PAY_UCNT) / NULLIF(SUM(UV_VALUE), 0) * 100, 2) as cvr,
    ROUND(AVG(COMMENT_CNT), 1) as avg_comments
FROM live_flow_data
WHERE UV_VALUE > 0
GROUP BY hour
ORDER BY cvr DESC
LIMIT 10;
-- ============================================
-- Q5: 互动与转化关系（验证H4）
-- ============================================
-- H4假设：互动量高的时段转化率更高
SELECT 
    CASE 
        WHEN COMMENT_CNT = 0 THEN '无互动'
        WHEN COMMENT_CNT <= 5 THEN '低互动(1-5条)'
        WHEN COMMENT_CNT <= 20 THEN '中互动(6-20条)'
        ELSE '高互动(>20条)'
    END as interaction_level,
    COUNT(*) as timeslot_count,
    ROUND(AVG(UV_VALUE), 1) as avg_visitors,
    ROUND(AVG(PAY_UCNT), 2) as avg_payers,
    ROUND(AVG(PAY_UCNT) / NULLIF(AVG(UV_VALUE), 0) * 100, 2) as avg_cvr,
    ROUND(AVG(PAY_ORDER_GMV), 0) as avg_gmv
FROM live_flow_data
WHERE UV_VALUE > 0
GROUP BY 
    CASE 
        WHEN COMMENT_CNT = 0 THEN '无互动'
        WHEN COMMENT_CNT <= 5 THEN '低互动(1-5条)'
        WHEN COMMENT_CNT <= 20 THEN '中互动(6-20条)'
        ELSE '高互动(>20条)'
    END
ORDER BY avg_cvr DESC;
-- ============================================
-- Q6: 客单价分析（验证H5）
-- ============================================
-- H5假设：付费流量的用户客单价更高
SELECT 
    main_flow_source,
    COUNT(*) as timeslot_count,
    ROUND(AVG(avg_gmv_per_payer), 2) as avg_gmv_per_payer,
    ROUND(AVG(conversion_rate), 2) as avg_conversion_rate,
    ROUND(SUM(PAY_ORDER_GMV), 0) as total_gmv,
    ROUND(SUM(PAY_UCNT), 0) as total_payers
FROM live_flow_data
WHERE UV_VALUE > 0 AND PAY_UCNT > 0  -- 只看有成交的时段
GROUP BY main_flow_source;