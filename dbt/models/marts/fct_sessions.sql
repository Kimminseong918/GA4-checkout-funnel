/*
[목적]
- 세션 1행 분석용 마트: 단계 기록 + 매출 + 기간 (기존 p1.sessions와 같은 표)

[결과 요약]
- 세션 360,129개 (사용자 270,154명, 기간 2020-11-01 ~ 2021-01-31)
- 컬럼 상세는 docs/project_overview.md (데이터 구조화)

[판단]
- 매출은 주문 단위로 중복 제거한 금액을 세션별로 합산
  · 같은 주문이 여러 번 기록되면 1번만 반영
  · 한 방문에서 주문을 여러 번 하면 모두 반영
- 기간은 세션 시작일 기준 (시즌 전 / 시즌 / 연휴 / 비시즌)

[참고사항]
- 구매 없는 세션은 revenue, tx_count가 NULL
- 실제 매출은 MAX(하한)와 SUM(상한) 사이, 주문 단위는 그 사이의 추정값 (기존 25번)
*/

WITH session_revenue AS (
  -- 세션별 매출 합계와 주문 수
  SELECT
    session_key,
    SUM(order_revenue) AS revenue,
    COUNT(*) AS tx_count
  FROM {{ ref('int_session_orders') }}
  GROUP BY session_key
)

SELECT
  s.*,
  r.revenue,
  r.tx_count,
  CASE
    WHEN s.session_date BETWEEN '2020-11-01' AND '2020-11-22' THEN 'pre'
    WHEN s.session_date BETWEEN '2020-11-23' AND '2020-12-18' THEN 'season'
    WHEN s.session_date BETWEEN '2020-12-19' AND '2021-01-04' THEN 'holiday'
    WHEN s.session_date BETWEEN '2021-01-05' AND '2021-01-31' THEN 'off'
  END AS period
FROM {{ ref('int_session_steps') }} AS s
LEFT JOIN session_revenue AS r USING (session_key)