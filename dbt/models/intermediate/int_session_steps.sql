/*
[목적]
- 세션별 퍼널 단계 기록 여부와 세그먼트 정보 정리 (1행 = 세션)

[결과 요약]
- 단계별 기록 여부(1/0), 세션 시작일, 방문 순서, 첫 방문 이벤트 유무, 기기, 국가

[판단]
- 세션 시작일 = 세션 안 가장 이른 이벤트 날짜 → 자정을 넘긴 방문도 한 기간에만 배정
- 방문 순서(session_number) 1 = 신규 (첫 방문 이벤트와 98.4% 일치, 기존 22번)

[참고사항]
- 기기·국가는 세션 안에서 바뀌지 않는다고 보고 임의의 1개 값 사용 (ANY_VALUE)
- 세션 키가 없는 이벤트는 제외 (기존 11번과 같은 처리)
*/

SELECT
  session_key,
  MIN(dt) AS session_date,
  MAX(IF(event_name = 'view_item', 1, 0))         AS view_item,
  MAX(IF(event_name = 'add_to_cart', 1, 0))       AS add_to_cart,
  MAX(IF(event_name = 'begin_checkout', 1, 0))    AS begin_checkout,
  MAX(IF(event_name = 'add_shipping_info', 1, 0)) AS add_shipping_info,
  MAX(IF(event_name = 'add_payment_info', 1, 0))  AS add_payment_info,
  MAX(IF(event_name = 'purchase', 1, 0))          AS purchase,
  MAX(IF(event_name = 'first_visit', 1, 0))       AS has_first_visit,
  MIN(session_number) AS session_number,
  ANY_VALUE(device)   AS device,
  ANY_VALUE(country)  AS country
FROM {{ ref('stg_ga4_events') }}
WHERE session_key IS NOT NULL
GROUP BY session_key