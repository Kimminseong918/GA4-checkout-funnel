-- 구매 여부와 주문 수가 서로 맞아야 하고, 매출은 음수가 아니어야 함
-- 구매 세션인데 주문이 없거나, 구매가 아닌데 주문이 있거나, 매출이 음수인 행이 나오면 실패
SELECT
  session_key,
  purchase,
  tx_count,
  revenue
FROM {{ ref('fct_sessions') }}
WHERE (purchase = 1 AND tx_count IS NULL)
   OR (purchase = 0 AND tx_count IS NOT NULL)
   OR revenue < 0