/*
[목적]
- 대시보드 4개 화면의 기본 집계표 (1행 = 날짜 × 신규/재방문 × 기기 × 국가 그룹)

[결과 요약]
- 1,502행, 세션 합계 360,129 (fct_sessions와 같음)
- 시즌 일 매출 7,118 / 1월 1,982, 세션 전환율 1.91% / 0.99% (기존 12·36번과 일치)

[판단]
- 단계 도달은 최대 도달 기준 (그 단계나 뒤 단계 기록이 하나라도 있으면 도달)
- 국가는 미국 / 미국 외 / 미상('(not set)')으로 묶음 (H4 국가 비교 기준)

[참고사항]
- cart_ok = 장바구니가 매일 정상 기록된 11/26 이후. 장바구니가 들어가는 차트는 이 값으로 거름
- is_peak = 성수기(11/26~12/14), A/B 기준값 화면용
- Tableau CSV(dash_daily.csv)의 원천
*/

WITH base AS (
  SELECT
    session_date AS date,
    period,
    session_date BETWEEN DATE '2020-11-26' AND DATE '2020-12-14' AS is_peak,
    session_date >= DATE '2020-11-26' AS cart_ok,
    IF(session_number = 1, '신규', '재방문') AS user_type,
    device,
    CASE
      WHEN country = 'United States' THEN '미국'
      WHEN country IS NULL OR country IN ('', '(not set)') THEN '미상'
      ELSE '미국 외'
    END AS country_group,

    -- 최대 도달 기준: 뒤 단계 기록이 있으면 앞 단계도 도달로 셈
    GREATEST(view_item, add_to_cart, begin_checkout, add_payment_info, purchase) AS reach_view,
    GREATEST(add_to_cart, begin_checkout, add_payment_info, purchase)            AS reach_intent,
    GREATEST(begin_checkout, add_payment_info, purchase)                         AS reach_checkout,
    GREATEST(add_payment_info, purchase)                                         AS reach_payment,
    purchase                                                                     AS reach_purchase,
    add_to_cart                                                                  AS has_cart,
    revenue,
    tx_count
  FROM {{ ref('fct_sessions') }}
)

SELECT
  date, period, is_peak, cart_ok, user_type, device, country_group,
  COUNT(*)               AS sessions,            -- 방문
  SUM(reach_view)        AS view_sessions,       -- 상품 조회
  SUM(reach_intent)      AS intent_sessions,     -- 구매 의도
  SUM(reach_checkout)    AS checkout_sessions,   -- 결제 시작
  SUM(reach_payment)     AS payment_sessions,    -- 결제 정보 입력
  SUM(reach_purchase)    AS purchase_sessions,   -- 구매
  SUM(has_cart)          AS cart_sessions,       -- 장바구니 기록 있는 방문 (기록 점검용)
  ROUND(SUM(revenue), 2) AS revenue,
  SUM(tx_count)          AS orders
FROM base
GROUP BY date, period, is_peak, cart_ok, user_type, device, country_group