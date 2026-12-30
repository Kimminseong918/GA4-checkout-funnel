/*
[목적]
- 구매 이벤트를 주문 단위로 중복 제거 (1행 = 세션 × 주문번호)

[결과 요약]
- 같은 세션에서 같은 주문번호가 여러 번 기록되면 금액 1개만 남김

[판단]
- 같은 주문 중복 기록 335건 확인 (기존 02번) → 세션 × 주문번호 단위로 중복 제거
- 주문 단위 대비 MAX −7.4%, SUM +4.9% 차이 확인 후 주문 단위 채택 (기존 25번)
- 세션 × 주문번호 단위로 남겨 두어 중복 여부를 dbt 테스트로 검사할 수 있게 함

[참고사항]
- 주문번호가 없는 구매(빈 값, '(not set)')도 지우지 않고 같은 세션 안에서 1건으로 묶임
- 세션 키가 없는 이벤트는 제외 (기존 11번과 같은 처리)
*/

SELECT
  session_key,
  tx_id,
  MAX(revenue) AS order_revenue
FROM {{ ref('stg_ga4_events') }}
WHERE event_name = 'purchase'
  AND session_key IS NOT NULL
GROUP BY session_key, tx_id