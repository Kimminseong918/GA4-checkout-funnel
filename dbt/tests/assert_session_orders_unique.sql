-- 세션 × 주문번호 중복이 없어야 함 (같은 주문 중복 기록 335건을 제거한 결과가 유지되는지 확인)
-- 결과가 한 행이라도 나오면 실패
SELECT
  session_key,
  tx_id,
  COUNT(*) AS row_count
FROM {{ ref('int_session_orders') }}
GROUP BY session_key, tx_id
HAVING COUNT(*) > 1