-- 기여도는 같은 묶음(level × segment) 안에서 합계가 100%여야 함 (로그 분해의 정의)
-- 각 값을 소수 4자리로 반올림해서 생기는 오차를 고려해 0.001까지 허용
SELECT
  level,
  segment,
  SUM(contribution) AS total_contribution
FROM {{ ref('dash_contribution') }}
GROUP BY level, segment
HAVING ABS(SUM(contribution) - 1) > 0.001