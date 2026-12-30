/*
[목적]
- 시즌 → 1월(비시즌) 하락을 KPI별·퍼널 단계별로 나눈 표 (1행 = 묶음 × 구분 × 항목)

[결과 요약]
- KPI 기여(전체): 일 방문 수 14.4% / 세션 전환율 51.5% / 구매 세션당 매출 34.1% (기존 36번과 일치)
- 퍼널 기여(전체): 조회 20.2% / 결제 시작 98.5% / 결제 정보 −22.9% / 구매 4.2% (기존 30번과 일치)

[판단]
- contribution = ln(비시즌 ÷ 시즌) ÷ 같은 묶음 합계. 곱셈 구조라 순서와 관계없이 합계 100%
- 퍼널은 장바구니를 쓰지 않는 4단계 (장바구니 기록 차이 영향 제외, 30번과 같은 구조)

[참고사항]
- Tableau CSV(dash_contribution.csv)의 원천
*/

WITH seg AS (
  SELECT '전체' AS segment, * FROM {{ ref('dash_daily') }}
  UNION ALL
  SELECT user_type AS segment, * FROM {{ ref('dash_daily') }}
),

w AS (  -- 시즌(1)과 비시즌(2)을 한 행에 나란히
  SELECT
    segment,
    COUNT(DISTINCT IF(period = 'season', date, NULL)) AS d1,
    COUNT(DISTINCT IF(period = 'off',    date, NULL)) AS d2,
    SUM(IF(period = 'season', sessions, 0))          AS s1,
    SUM(IF(period = 'off',    sessions, 0))          AS s2,
    SUM(IF(period = 'season', view_sessions, 0))     AS v1,
    SUM(IF(period = 'off',    view_sessions, 0))     AS v2,
    SUM(IF(period = 'season', checkout_sessions, 0)) AS c1,
    SUM(IF(period = 'off',    checkout_sessions, 0)) AS c2,
    SUM(IF(period = 'season', payment_sessions, 0))  AS p1,
    SUM(IF(period = 'off',    payment_sessions, 0))  AS p2,
    SUM(IF(period = 'season', purchase_sessions, 0)) AS b1,
    SUM(IF(period = 'off',    purchase_sessions, 0)) AS b2,
    SUM(IF(period = 'season', revenue, 0))           AS r1,
    SUM(IF(period = 'off',    revenue, 0))           AS r2
  FROM seg
  GROUP BY segment
),

items AS (
  -- KPI 트리: 일 매출 = 일 방문 수 × 방문 구매율 × 구매 방문당 매출
  SELECT segment, 'KPI' AS level, 1 AS item_order, '일 방문 수' AS item,
         s1 / d1 AS season_value, s2 / d2 AS off_value FROM w
  UNION ALL
  SELECT segment, 'KPI', 2, '방문 구매율(세션 전환율)', b1 / s1, b2 / s2 FROM w
  UNION ALL
  SELECT segment, 'KPI', 3, '구매 방문당 매출', r1 / b1, r2 / b2 FROM w
  -- 퍼널: 방문 구매율 = 4개 단계 비율의 곱
  UNION ALL
  SELECT segment, '퍼널', 1, '방문 → 상품 조회', v1 / s1, v2 / s2 FROM w
  UNION ALL
  SELECT segment, '퍼널', 2, '상품 조회 → 결제 시작', c1 / v1, c2 / v2 FROM w
  UNION ALL
  SELECT segment, '퍼널', 3, '결제 시작 → 결제 정보', p1 / c1, p2 / c2 FROM w
  UNION ALL
  SELECT segment, '퍼널', 4, '결제 정보 → 구매', b1 / p1, b2 / p2 FROM w
)

SELECT
  level, segment, item_order, item,
  ROUND(season_value, 4)                 AS season_value,
  ROUND(off_value, 4)                    AS off_value,
  ROUND(off_value / season_value - 1, 4) AS change_rate,   -- 변화율 (-0.48 = 48% 감소)
  ROUND(
    LN(off_value / season_value)
    / SUM(LN(off_value / season_value)) OVER (PARTITION BY level, segment)
  , 4)                                   AS contribution   -- 줄어든 몫 중 이 항목 비율
FROM items