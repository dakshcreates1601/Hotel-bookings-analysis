USE hotels_project ;
SELECT * FROM hotel_bookings;

-- 1st. What is the overall cancellation rate? Which segments cancel most?

-- Overall rate, plus cancellation rate by deposit type, distribution channel, and customer type

CREATE VIEW vw_cancellation_summary AS
SELECT hotel, ROUND(AVG(is_canceled)*100,1) AS cancel_rate_pct
FROM hotel_bookings GROUP BY hotel ;

SELECT
    'Overall' AS segment_type,
    'All bookings' AS segment,
    COUNT(*) AS bookings,
    SUM(is_canceled) AS cancellations,
    ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2) AS cancellation_rate_pct
FROM hotels_project.hotel_bookings

UNION ALL

SELECT 'Deposit type', deposit_type, COUNT(*), SUM(is_canceled),
       ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2)
FROM hotels_project.hotel_bookings
GROUP BY deposit_type

UNION ALL

SELECT 'Distribution channel', distribution_channel, COUNT(*), SUM(is_canceled),
       ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2)
FROM hotels_project.hotel_bookings
GROUP BY distribution_channel

UNION ALL

SELECT 'Customer type', customer_type, COUNT(*), SUM(is_canceled),
       ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2)
FROM hotels_project.hotel_bookings
GROUP BY customer_type

ORDER BY segment_type, cancellation_rate_pct DESC;

-- Cancellation rate by lead-time band
CREATE VIEW vw_cancellation_rate_by_lead_time AS
SELECT
    CASE
        WHEN lead_time <= 7 THEN '0-7 days'
        WHEN lead_time <= 30 THEN '8-30 days'
        WHEN lead_time <= 90 THEN '31-90 days'
        ELSE '91+ days'
    END AS lead_time_band,
    COUNT(*) AS bookings,
    SUM(is_canceled) AS cancellations,
    ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2) AS cancellation_rate_pct
FROM hotels_project.hotel_bookings
GROUP BY lead_time_band
ORDER BY MIN(lead_time);

-- How does ADR (average daily rate) vary by month, hotel, and room type? What is estimated revenue lost to cancellations?

-- Average ADR by arrival month, hotel, and reserved room type. 
CREATE VIEW vw_ADR_variation AS
SELECT
    DATE_FORMAT(arrival_date, '%Y-%m') AS arrival_month,
    hotel,
    reserved_room_type,
    COUNT(*) AS completed_bookings,
    ROUND(AVG(adr), 2) AS average_adr
FROM hotels_project.hotel_bookings
WHERE is_canceled = 0
GROUP BY DATE_FORMAT(arrival_date, '%Y-%m'), hotel, reserved_room_type
ORDER BY arrival_month, hotel, reserved_room_type;

-- Estimated lodging revenue associated with canceled bookings, using ADR × nights

CREATE VIEW vw_estimated_lodging_rev AS
SELECT
    hotel,
    DATE_FORMAT(arrival_date, '%Y-%m') AS arrival_month,
    COUNT(*) AS cancellations,
    ROUND(SUM(COALESCE(adr, 0) *
        (COALESCE(stays_in_week_nights, 0) +
         COALESCE(stays_in_weekend_nights, 0))), 2) AS estimated_cancelled_room_revenue
FROM hotels_project.hotel_bookings
WHERE is_canceled = 1
GROUP BY hotel, DATE_FORMAT(arrival_date, '%Y-%m')
ORDER BY arrival_month, hotel;

-- Which months are busiest? How do the two hotels compare year over year?

-- Busiest arrival months by completed bookings and nights stayed

CREATE VIEW vw_busiest_months AS
SELECT
    MONTH(arrival_date) AS month_number,
    DATE_FORMAT(arrival_date, '%M') AS month_name,
    COUNT(*) AS completed_bookings,
    SUM(COALESCE(stays_in_week_nights, 0) +
        COALESCE(stays_in_weekend_nights, 0)) AS nights_stayed
FROM hotels_project.hotel_bookings
WHERE is_canceled = 0
GROUP BY MONTH(arrival_date), DATE_FORMAT(arrival_date, '%M')
ORDER BY completed_bookings DESC;

-- Year-over-year comparison of the two hotels

CREATE VIEW vw_yoy_comp_of_2_hotels AS
SELECT
    YEAR(arrival_date) AS arrival_year,
    hotel,
    COUNT(*) AS completed_bookings,
    SUM(COALESCE(stays_in_week_nights, 0) +
        COALESCE(stays_in_weekend_nights, 0)) AS nights_stayed,
    ROUND(AVG(adr), 2) AS average_adr,
    ROUND(SUM(COALESCE(adr, 0) *
        (COALESCE(stays_in_week_nights, 0) +
         COALESCE(stays_in_weekend_nights, 0))), 2) AS estimated_room_revenue
FROM hotels_project.hotel_bookings
WHERE is_canceled = 0
GROUP BY YEAR(arrival_date), hotel
ORDER BY arrival_year, hotel;

-- Who books (families, couples, solo)? How many repeat guests are there? Where do guests come from?

-- Booking party types: family means children or babies are present; couple means two adults and no children; solo means one adult and no children

CREATE VIEW vw_family_types AS
SELECT
    CASE
        WHEN COALESCE(children, 0) + COALESCE(babies, 0) > 0 THEN 'Family'
        WHEN adults = 2 THEN 'Couple'
        WHEN adults = 1 THEN 'Solo'
        ELSE 'Other group'
    END AS guest_group,
    COUNT(*) AS completed_bookings,
    SUM(COALESCE(adults, 0) + COALESCE(children, 0) + COALESCE(babies, 0)) AS guests
FROM hotels_project.hotel_bookings
WHERE is_canceled = 0
GROUP BY guest_group
ORDER BY completed_bookings DESC;

-- Bookings flagged as repeat guests

CREATE VIEW vw_repeat_guests AS
SELECT
    SUM(is_repeated_guest = 1) AS bookings_flagged_repeat_guest,
    COUNT(*) AS total_bookings,
    ROUND(100.0 * SUM(is_repeated_guest = 1) / COUNT(*), 2) AS repeat_guest_booking_pct
FROM hotels_project.hotel_bookings;

-- Top guest-origin countries, by completed booking

CREATE VIEW vw_top_guest_countries AS
SELECT
    country,
    COUNT(*) AS completed_bookings
FROM hotels_project.hotel_bookings
WHERE is_canceled = 0
  AND country IS NOT NULL
GROUP BY country
ORDER BY completed_bookings DESC
LIMIT 20;

-- What is the typical lead time and length of stay? How do special requests and parking requests relate to cancellations?

-- Average lead time and stay length

CREATE VIEW vw_avg_lead_time_and_stay_length AS
SELECT
    ROUND(AVG(lead_time), 1) AS average_lead_time_days,
    ROUND(AVG(COALESCE(stays_in_week_nights, 0) +
              COALESCE(stays_in_weekend_nights, 0)), 2) AS average_stay_nights
FROM hotels_project.hotel_bookings;

-- Cancellation rate by special-request count

CREATE VIEW vw_cancellation_rate_spcl_req AS
SELECT
    total_of_special_requests,
    COUNT(*) AS bookings,
    SUM(is_canceled) AS cancellations,
    ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2) AS cancellation_rate_pct
FROM hotels_project.hotel_bookings
GROUP BY total_of_special_requests
ORDER BY total_of_special_requests;

-- Cancellation rate by parking spaces requested

CREATE VIEW vw_cancellation_rate_prkng_space AS
SELECT
    required_car_parking_spaces,
    COUNT(*) AS bookings,
    SUM(is_canceled) AS cancellations,
    ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2) AS cancellation_rate_pct
FROM hotels_project.hotel_bookings
GROUP BY required_car_parking_spaces
ORDER BY required_car_parking_spaces;

-- Which distribution channels and market segments bring the most revenue and the most cancellations?

-- Completed room revenue and cancellations by distribution channel and market segment

CREATE VIEW vw_rev_and_cancellations_by_distributionchannel_mktsegment AS
SELECT
    distribution_channel,
    market_segment,
    COUNT(*) AS bookings,
    SUM(is_canceled) AS cancellations,
    ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2) AS cancellation_rate_pct,
    ROUND(SUM(CASE WHEN is_canceled = 0 THEN
        COALESCE(adr, 0) *
        (COALESCE(stays_in_week_nights, 0) +
         COALESCE(stays_in_weekend_nights, 0))
        ELSE 0 END), 2) AS completed_room_revenue
FROM hotels_project.hotel_bookings
GROUP BY distribution_channel, market_segment
ORDER BY completed_room_revenue DESC;

-- How often is the assigned room different from the reserved room, and does it affect cancellations?

CREATE VIEW vw_assignedroom_difference_affecting_cancellations AS
SELECT
    COUNT(*) AS bookings_with_room_types,
    SUM(reserved_room_type <> assigned_room_type) AS room_mismatches,
    ROUND(100.0 * SUM(reserved_room_type <> assigned_room_type) / COUNT(*), 2)
        AS mismatch_rate_pct
FROM hotels_project.hotel_bookings
WHERE reserved_room_type IS NOT NULL
  AND assigned_room_type IS NOT NULL;

-- Cancellation rate for matching versus mismatching room types

CREATE VIEW vw_matching_mismatching_roomtypes_cancellation_rate AS
SELECT
    CASE
        WHEN reserved_room_type = assigned_room_type THEN 'Match'
        ELSE 'Mismatch'
    END AS room_assignment,
    COUNT(*) AS bookings,
    SUM(is_canceled) AS cancellations,
    ROUND(100.0 * SUM(is_canceled) / COUNT(*), 2) AS cancellation_rate_pct
FROM hotels_project.hotel_bookings
WHERE reserved_room_type IS NOT NULL
  AND assigned_room_type IS NOT NULL
GROUP BY room_assignment;
