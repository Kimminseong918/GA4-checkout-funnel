/*
[목적]
- 구매를 무엇으로 셀지 결정 (이벤트 수 / 주문 번호 / 세션)
  쿼리 1) 구매 이벤트 중복·주문 번호 누락 확인
  쿼리 2) 중복 기록이 특정 기간에 몰려 있는지 확인

[결과 요약]
- 쿼리 1) 구매 이벤트 5,692건 중 같은 주문이 두 번 이상 기록된 중복 335건
  (주문 번호가 있는 이벤트 4,786건 − 정상 주문 번호 4,451개)
- 쿼리 1) 주문 번호 확인 불가 906건(16%): 빈 값 23건 + '(not set)' 883건
  → 이벤트 수나 주문 번호로는 구매를 정확히 셀 수 없음
- 쿼리 2) 구매 세션 1개당 구매 이벤트: 11/18~11/23 1.90건(539 / 284), 그 외 기간 1.13건(5,153 / 4,564)
  → 11/18~11/23에 중복 기록이 몰려 있음 (그 외 기간의 1.7배)

[판단]
- 구매 = 구매 이벤트가 있었던 세션 (한 세션 안의 중복은 1건)
  → 세션 기준으로 세면 11/18~11/23의 중복 영향도 사라짐
- 매출은 세션 × 주문 번호 단위로 중복 제거 후 합산 (11, 25번)

[참고사항]
- 고유 주문 번호 4,452개 중 1개는 '(not set)' → 정상 주문 번호 4,451개
- 주문 번호가 없는 구매도 실제 구매라 삭제하지 않음
- 11/18~11/23 중 11/23은 시즌 첫날. 세션 기준으로 세므로 시즌 분석에는 영향 없음
- 검산: 쿼리 2) 구매 이벤트 539 + 5,153 = 5,692건 (쿼리 1)과 같음)
- 쿼리 1)과 2)는 따로 실행
*/

-- 1) 구매 이벤트 중복·주문 번호 누락 확인
SELECT
  COUNT(*) AS purchase_events,
  COUNT(DISTINCT ecommerce.transaction_id) AS unique_tx,
  COUNTIF(ecommerce.transaction_id IS NULL) AS null_tx,
  COUNTIF(ecommerce.transaction_id = '(not set)') AS not_set_tx
FROM
  `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE
  _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND event_name = 'purchase';


-- 2) 11/18~11/23과 그 외 기간의 구매 세션 1개당 구매 이벤트 수 비교
WITH purchases AS (
  SELECT
    PARSE_DATE('%Y%m%d', event_date) AS dt,
    CONCAT(
      user_pseudo_id, '-',
      CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)
    ) AS session_key
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name = 'purchase'
)
SELECT
  IF(dt BETWEEN '2020-11-18' AND '2020-11-23', '11/18~11/23', '그 외 기간') AS period,
  COUNT(*)                                         AS purchase_events,
  COUNT(DISTINCT session_key)                      AS purchase_sessions,
  ROUND(COUNT(*) / COUNT(DISTINCT session_key), 2) AS events_per_session
FROM purchases
GROUP BY period
ORDER BY period;