/*
[목적]
- 새 화면(최종 금액·도착 예정일)은 장바구니 화면에 표시되는데, A/B 대상인 구매 의도 세션에는 장바구니 기록이 없는 세션도 포함됨
- 장바구니 기록 없는 세션의 비중과 구매 전환율을 확인해, 실험 대상을 장바구니 기록 있는 세션으로 좁힐지 결정
- 판단 기준(결과 확인 전 설정): 신규 구매 의도 세션 중 장바구니 기록 없는 비율 10% 미만이면 대상 유지, 10% 이상이면 대상 축소

[결과 요약] 성수기(11/26~12/14)
- 신규: 구매 의도 4,554세션 중 장바구니 기록 없음 307 (6.7%)
  · 구매 ÷ 구매 의도: 장바구니 기록 없는 세션 39.1% vs 장바구니 기록 있는 세션 12.6%
  · 신규 구매 654건 중 장바구니 기록 없는 세션의 구매 120건 (18.3%)
  · 장바구니 기록 있는 세션의 결제 정보 ÷ 결제 시작 38.6% (신규 전체 42.3%, 40번)
- 재방문: 구매 의도 3,085세션 중 장바구니 기록 없음 455 (14.7%)
  · 구매 ÷ 구매 의도: 장바구니 기록 없는 세션 56.5% vs 장바구니 기록 있는 세션 30.6%
  · 재방문 구매 1,063건 중 257건 (24.2%)

[판단]
- 신규 6.7%로 기준(10%) 미만 → 실험 대상은 구매 의도 세션이 있는 사용자 전체로 유지
- 장바구니 기록 없는 세션은 구매 비중(18.3%)이 세션 비중(6.7%)보다 큼
  → 이 세션들의 구매가 새 화면의 영향을 받지 않는다면, 핵심 지표의 상대 상승률은 장바구니 세션의 상대 상승률보다 작게 측정됨
  예) 장바구니 세션 구매 534 → 641건(+20%), 장바구니 기록 없는 세션 120건 유지 → (641 + 120) ÷ 4,554 = 16.7% (+16%)
- 실험 계획서에 위험으로 기록, 장바구니 기록 있는 세션만 비교하는 보조 분석 추가 (기준값 신규 12.6%, 재방문 30.6%)

[참고사항]
- 구매 의도 세션 = 장바구니 담기·결제 시작·결제 정보 입력·구매 중 하나라도 기록된 세션
- 10% 기준은 20번 쿼리의 기준(구매의 10분의 1 이상이 잘못 분류되면 해석이 흔들림)과 동일
- 신규는 첫 방문이라 이전 방문에서 담아 둔 장바구니로 결제한 경우가 아님
  장바구니를 거치지 않는 결제 경로인지 장바구니 이벤트 누락인지는 로그로 구분 불가
- 검산: 신규 구매 의도 4,554 / 구매 654, 재방문 3,085 / 1,063 (40번과 같음)
*/

WITH intent AS (
  SELECT
    IF(session_number = 1, 'new', 'returning') AS segment,
    SPLIT(session_key, '-')[OFFSET(0)] AS user_id,
    add_to_cart,
    (begin_checkout = 1 OR add_payment_info = 1 OR purchase = 1) AS checkout,   -- 결제 시작 도달
    (add_payment_info = 1 OR purchase = 1)                       AS payment,    -- 결제 정보 도달
    purchase
  FROM `modulabs-project-465602.p1.sessions`
  WHERE session_date BETWEEN '2020-11-26' AND '2020-12-14'
    AND (add_to_cart = 1 OR begin_checkout = 1 OR add_payment_info = 1 OR purchase = 1)  -- 구매 의도 세션
)

SELECT
  segment,

  -- 1) 구매 의도 세션 중 장바구니 기록 없는 비율
  COUNT(*)                                                AS intent_sessions,
  COUNTIF(add_to_cart = 1)                                AS cart_sessions,
  COUNTIF(add_to_cart = 0)                                AS no_cart_sessions,
  ROUND(COUNTIF(add_to_cart = 0) / COUNT(*) * 100, 1)     AS no_cart_pct,

  -- 2) 구매 중 장바구니 기록 없는 세션의 구매 비율
  COUNTIF(purchase = 1)                                   AS purchase_sessions,
  COUNTIF(purchase = 1 AND add_to_cart = 0)               AS no_cart_purchases,
  ROUND(SAFE_DIVIDE(COUNTIF(purchase = 1 AND add_to_cart = 0),
                    COUNTIF(purchase = 1)) * 100, 1)      AS no_cart_purchase_pct,

  -- 3) 장바구니 기록 있는 세션만의 기준값 (보조 분석용)
  ROUND(SAFE_DIVIDE(COUNTIF(purchase = 1 AND add_to_cart = 1),
                    COUNTIF(add_to_cart = 1)) * 100, 1)   AS cart_to_purchase_pct,
  ROUND(SAFE_DIVIDE(COUNTIF(payment AND add_to_cart = 1),
                    COUNTIF(checkout AND add_to_cart = 1)) * 100, 1) AS cart_checkout_to_payment_pct,
  ROUND(COUNTIF(add_to_cart = 1) / 19, 0)                 AS daily_cart_sessions,

  -- 4) 장바구니 기록 없는 세션의 전환율 (비교용)
  ROUND(SAFE_DIVIDE(COUNTIF(purchase = 1 AND add_to_cart = 0),
                    COUNTIF(add_to_cart = 0)) * 100, 1)   AS no_cart_to_purchase_pct,
  ROUND(SAFE_DIVIDE(COUNTIF(payment AND add_to_cart = 0),
                    COUNTIF(checkout AND add_to_cart = 0)) * 100, 1) AS no_cart_checkout_to_payment_pct,

  -- 5) 사용자 수 (배정은 사용자 단위)
  COUNT(DISTINCT user_id)                                 AS users,
  COUNT(DISTINCT IF(add_to_cart = 1, user_id, NULL))      AS users_with_cart
FROM intent
GROUP BY segment
ORDER BY segment;