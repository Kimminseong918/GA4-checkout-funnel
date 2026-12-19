/*
[목적]
- A/B 테스트 기준값 산출: 신규(성공 판단 대상)와 재방문(가드레일 대상)을 함께 계산
  · 핵심 지표, 진단 지표, 가드레일(주문당 객단가, 재방문 구매 ÷ 구매 의도), 보조 가드레일(구매 의도 세션당 매출), 하루 유입

[결과 요약]
- 신규: 구매 의도 4,554세션(하루 240), 구매 ÷ 구매 의도 14.4%(654 / 4,554), 결제 정보 ÷ 결제 시작 42.3%(906 / 2,143), 주문당 객단가 65.76달러(44,784 / 681)
- 재방문: 구매 의도 3,085세션(하루 162), 구매 ÷ 구매 의도 34.5%(1,063 / 3,085), 결제 정보 ÷ 결제 시작 82.1%(1,411 / 1,718), 주문당 객단가 72.58달러(86,376 / 1,190)
- 구매 의도 세션당 매출: 신규 9.83달러, 재방문 28.00달러, 중앙값은 둘 다 0
- 유의하게 나오는 차이
  · 구매 ÷ 구매 의도: 신규 2.0%p (실험 계획서의 최소 유의 차이), 재방문 3.4%p (재방문 가드레일 기준)
  · 구매 의도 세션당 매출: 신규 22.1% (80% 검출 31.6%)

[판단]
- 핵심 지표는 결제 정보 ÷ 결제 시작이 아닌 구매 ÷ 구매 의도
  → 개선안이 장바구니에 있어 결제를 시작하는 사람이 달라질 수 있음. 결제 시작을 분모로 쓰면 구매가 늘지 않아도 지표가 오를 수 있음 (39번: 12/15 이후 42.0% → 70.5%)
- 성공 판단은 신규, 재방문 구매 ÷ 구매 의도는 가드레일 (3.4%p 이상 하락 시 보류)
- 주문당 객단가 기준은 시즌 전체(69.50, 26번)가 아닌 실험 대상 값(65.76). 허용 범위는 41번에서 결정
- 구매 의도 세션당 매출은 중앙값이 0이라 평균으로만 비교 가능, 22.1% 이상 떨어져야 유의해 방향 확인용 보조 가드레일로 사용

[참고사항]
- 구매 의도 세션 = 장바구니 담기·결제 시작·결제 정보 입력·구매 중 하나라도 기록된 세션
- 성수기 = 11/26~12/14 (19일)
  · 시작: 장바구니 이벤트가 하루 전체 정상 기록된 첫날 (11/25는 일부만 기록, 29번)
  · 끝: 신규 결제 시작이 줄기 시작한 12/15의 전날 (39번)
- 신규 = 방문 순서 1 → 사람당 1세션이라 세션 수 = 사용자 수
- 유의 하락폭은 각 세그먼트를 50:50으로 나눴을 때 기준
  · 비율: 1.96 × √(2 × p × (1 − p) ÷ 그룹당 세션 수)
  · 평균: 1.96 × 표준편차 × √(2 ÷ 그룹당 세션 수) ÷ 평균 (80% 검출은 1.96 대신 2.80)
- 중앙값은 근사 함수(APPROX_QUANTILES) 사용
- 표본 수·최소 검출 효과는 notebooks/p1_stat_tests.ipynb 6절
*/

WITH intent AS (
  SELECT
    IF(session_number = 1, 'new', 'returning') AS segment,
    IF(begin_checkout = 1 OR add_payment_info = 1 OR purchase = 1, 1, 0) AS checkout,   -- 결제 시작 도달
    IF(add_payment_info = 1 OR purchase = 1, 1, 0)                       AS payment,    -- 결제 정보 도달
    purchase,
    IFNULL(tx_count, 0) AS tx_count,
    IFNULL(revenue, 0)  AS revenue_or_zero                                              -- 구매 없는 세션은 매출 0
  FROM `modulabs-project-465602.p1.sessions`
  WHERE session_date BETWEEN '2020-11-26' AND '2020-12-14'
    AND (add_to_cart = 1 OR begin_checkout = 1 OR add_payment_info = 1 OR purchase = 1)  -- 구매 의도 세션
)

SELECT
  segment,

  -- 핵심 지표: 구매 ÷ 구매 의도
  COUNT(*)                                             AS intent_sessions,
  ROUND(COUNT(*) / 19, 0)                              AS daily_intent,
  SUM(purchase)                                        AS purchase_sessions,
  ROUND(SUM(purchase) / COUNT(*) * 100, 1)             AS purchase_rate_pct,

  -- 진단 지표: 결제 정보 ÷ 결제 시작
  SUM(checkout)                                        AS checkout_sessions,
  SUM(payment)                                         AS payment_sessions,
  ROUND(SAFE_DIVIDE(SUM(payment), SUM(checkout)) * 100, 1) AS checkout_to_payment_pct,

  -- 가드레일: 주문당 객단가
  SUM(tx_count)                                        AS orders,
  ROUND(SUM(revenue_or_zero), 0)                       AS revenue,
  ROUND(SAFE_DIVIDE(SUM(revenue_or_zero), SUM(tx_count)), 2) AS aov_per_order,

  -- 가드레일: 구매 ÷ 구매 의도가 유의하게 나오는 하락폭 (%p)
  ROUND(1.96 * SQRT(2 * (SUM(purchase) / COUNT(*)) * (1 - SUM(purchase) / COUNT(*))
        / (COUNT(*) / 2)) * 100, 1)                    AS purchase_rate_sig_drop_pp,

  -- 보조 가드레일: 구매 의도 세션당 매출
  ROUND(AVG(revenue_or_zero), 2)                       AS revenue_per_intent,
  ROUND(STDDEV(revenue_or_zero), 2)                    AS revenue_per_intent_sd,
  APPROX_QUANTILES(revenue_or_zero, 2)[OFFSET(1)]      AS revenue_per_intent_median,
  ROUND(1.96 * STDDEV(revenue_or_zero) * SQRT(2 / (COUNT(*) / 2))
        / AVG(revenue_or_zero) * 100, 1)               AS revenue_per_intent_sig_drop_pct,
  ROUND(2.80 * STDDEV(revenue_or_zero) * SQRT(2 / (COUNT(*) / 2))
        / AVG(revenue_or_zero) * 100, 1)               AS revenue_per_intent_detect80_pct
FROM intent
GROUP BY segment
ORDER BY segment;