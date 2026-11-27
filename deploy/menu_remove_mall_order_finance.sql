SET NAMES utf8mb4;

DROP TEMPORARY TABLE IF EXISTS tmp_del_ids;
CREATE TEMPORARY TABLE tmp_del_ids AS
SELECT id FROM lyadmin_menu WHERE name IN ('商城管理','订单管理','财务管理')
UNION
SELECT id FROM lyadmin_menu WHERE parent_id IN (
  SELECT id FROM (SELECT id FROM lyadmin_menu WHERE name IN ('商城管理','订单管理','财务管理')) t
);

DELETE FROM lyadmin_role_menu WHERE menu_id IN (SELECT id FROM tmp_del_ids);
DELETE FROM lyadmin_menu_button WHERE menu_id IN (SELECT id FROM tmp_del_ids);
DELETE FROM lyadmin_menu WHERE id IN (SELECT id FROM tmp_del_ids);

SELECT 'remaining' AS stage, count(*) AS cnt FROM lyadmin_menu WHERE name IN ('商城管理','订单管理','财务管理');
