SET NAMES utf8mb4;

DELETE FROM lyadmin_menu WHERE id LIKE 'zz-zone-%' OR id LIKE 'zz-salt-%';

INSERT INTO lyadmin_menu
(id, description, modifier, dept_belong_id, update_datetime, create_datetime, icon, name, sort, is_link, web_path, component, component_name, status, isautopm, cache, visible, creator_id, parent_id)
VALUES
('zz-zone-root-0000000001', NULL, NULL, NULL, NOW(), NOW(), 'Location', '区服管理', 100, 0, NULL, NULL, NULL, 1, 0, 0, 1, NULL, NULL),
('zz-zone-list-0000000002',   NULL, NULL, NULL, NOW(), NOW(), 'List', '区服列表', 1, 0, 'zoneList',   NULL, NULL, 1, 0, 0, 1, NULL, 'zz-zone-root-0000000001'),
('zz-zone-create-0000000003', NULL, NULL, NULL, NOW(), NOW(), 'CirclePlus', '创建区服', 2, 0, 'createZone', NULL, NULL, 1, 0, 0, 1, NULL, 'zz-zone-root-0000000001'),
('zz-zone-batch-0000000004',  NULL, NULL, NULL, NOW(), NOW(), 'Grid', '批量建区', 3, 0, 'batchCreateZones', NULL, NULL, 1, 0, 0, 1, NULL, 'zz-zone-root-0000000001'),
('zz-zone-merge-0000000005',  NULL, NULL, NULL, NOW(), NOW(), 'Connection', '区服合并', 4, 0, 'zoneMerge',  NULL, NULL, 1, 0, 0, 1, NULL, 'zz-zone-root-0000000001'),
('zz-zone-move-0000000006',   NULL, NULL, NULL, NOW(), NOW(), 'Switch', '区服迁移', 5, 0, 'zoneMove',   NULL, NULL, 1, 0, 0, 1, NULL, 'zz-zone-root-0000000001'),
('zz-salt-root-0000000011', NULL, NULL, NULL, NOW(), NOW(), 'Cloudy', 'Salt管理', 101, 0, NULL, NULL, NULL, 1, 0, 0, 1, NULL, NULL),
('zz-salt-minion-0000000012', NULL, NULL, NULL, NOW(), NOW(), 'Monitor', 'Salt主机', 1, 0, 'minionTable', NULL, NULL, 1, 0, 0, 1, NULL, 'zz-salt-root-0000000011'),
('zz-salt-key-0000000013',    NULL, NULL, NULL, NOW(), NOW(), 'Key', 'Salt Key', 2, 0, 'saltKey',     NULL, NULL, 1, 0, 0, 1, NULL, 'zz-salt-root-0000000011'),
('zz-salt-cmd-0000000014',    NULL, NULL, NULL, NOW(), NOW(), 'Tickets', 'Salt命令集', 3, 0, 'saltCmdTable', NULL, NULL, 1, 0, 0, 1, NULL, 'zz-salt-root-0000000011'),
('zz-salt-exe-0000000015',    NULL, NULL, NULL, NOW(), NOW(), 'Promotion', 'Salt执行', 4, 0, 'saltExe', NULL, NULL, 1, 0, 0, 1, NULL, 'zz-salt-root-0000000011');
