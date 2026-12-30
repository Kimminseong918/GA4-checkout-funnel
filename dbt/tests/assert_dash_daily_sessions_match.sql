-- 대시보드 집계표의 세션 합계가 세션 마트의 세션 수와 같아야 함 (53번 1) 확인을 테스트로 고정)
-- 다르면 집계 과정에서 세션이 빠지거나 중복된 것
SELECT
  d.dash_sessions,
  f.fct_sessions
FROM (SELECT SUM(sessions) AS dash_sessions FROM {{ ref('dash_daily') }}) AS d
CROSS JOIN (SELECT COUNT(*) AS fct_sessions FROM {{ ref('fct_sessions') }}) AS f
WHERE d.dash_sessions != f.fct_sessions