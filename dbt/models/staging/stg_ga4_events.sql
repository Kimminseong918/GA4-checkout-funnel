/*
[목적]
- 원본 이벤트에서 분석에 필요한 컬럼만 꺼내고 세션 키를 붙인 정제 단계 (1행 = 이벤트 1건)

[결과 요약]
- 기간: 2020-11-01 ~ 2021-01-31, 이벤트 4,295,584건

[판단]
- 세션 키 = 사용자 ID + 세션 ID (세션 ID는 방문 시작 시각이라 다른 사용자와 겹칠 수 있어 함께 사용)
- view로 생성: 저장 공간을 쓰지 않고, 최종 마트를 만들 때만 원본을 읽음

[참고사항]
- 세션 ID가 없는 이벤트는 여기서 지우지 않고 다음 단계에서 제외
*/

SELECT
  PARSE_DATE('%Y%m%d', event_date) AS dt,
  event_name,
  CONCAT(
    user_pseudo_id, '-',
    CAST((SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') AS STRING)
  ) AS session_key,
  (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_number') AS session_number,
  device.category AS device,
  geo.country AS country,
  ecommerce.purchase_revenue_in_usd AS revenue,
  ecommerce.transaction_id AS tx_id
FROM {{ source('ga4', 'events') }}
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'