-- Migration: Ensure every car has one thumbnail in car_images
-- For cars that have images but no is_thumbnail=TRUE, mark the first image as thumbnail

UPDATE car_images ci
JOIN (
  SELECT car_id, MIN(id) as first_img_id
  FROM car_images
  GROUP BY car_id
) t ON ci.car_id = t.car_id AND ci.id = t.first_img_id
SET ci.is_thumbnail = TRUE
WHERE ci.car_id IN (
  SELECT DISTINCT car_id FROM car_images
) AND ci.is_thumbnail = FALSE;

-- If you want to run in phpMyAdmin, paste into SQL tab and execute.
