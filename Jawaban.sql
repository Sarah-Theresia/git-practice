-- STEP 1: Build complete mapping using 1, 2, 3, and 4 hops upward
DROP TEMPORARY TABLE IF EXISTS tmp_level2_map;
CREATE TEMPORARY TABLE tmp_level2_map AS

-- 1 hop: node is directly L2 itself
SELECT l2.id AS node_id, l2.id AS level2
FROM nodes AS l2
WHERE l2.parent_id = 'ROOT'

UNION

-- 2 hops: node is L3 (parent is L2)
SELECT n1.id AS node_id, l2.id AS level2
FROM nodes AS n1
JOIN nodes AS l2 ON n1.parent_id = l2.id
WHERE l2.parent_id = 'ROOT'

UNION

-- 3 hops: node is L4 (grandparent is L2)
SELECT n1.id AS node_id, l2.id AS level2
FROM nodes AS n1
JOIN nodes AS n2 ON n1.parent_id = n2.id
JOIN nodes AS l2 ON n2.parent_id = l2.id
WHERE l2.parent_id = 'ROOT'

UNION

-- 4 hops: node is L5 (great-grandparent is L2)
SELECT n1.id AS node_id, l2.id AS level2
FROM nodes AS n1
JOIN nodes AS n2 ON n1.parent_id = n2.id
JOIN nodes AS n3 ON n2.parent_id = n3.id
JOIN nodes AS l2 ON n3.parent_id = l2.id
WHERE l2.parent_id = 'ROOT'

UNION

-- 5 hops: node is L6 (great-great-grandparent is L2)
SELECT n1.id AS node_id, l2.id AS level2
FROM nodes AS n1
JOIN nodes AS n2 ON n1.parent_id = n2.id
JOIN nodes AS n3 ON n2.parent_id = n3.id
JOIN nodes AS n4 ON n3.parent_id = n4.id
JOIN nodes AS l2 ON n4.parent_id = l2.id
WHERE l2.parent_id = 'ROOT';


-- Verify: should be close to 509
SELECT COUNT(*) FROM tmp_level2_map;


-- STEP 2: Per-Level2 stats
DROP TEMPORARY TABLE IF EXISTS tmp_stats;
CREATE TEMPORARY TABLE tmp_stats AS
SELECT
    lm.level2,
    AVG(o.nilai_order)        AS average,
    STDDEV_POP(o.nilai_order) AS stdev
FROM orders o
JOIN tmp_level2_map lm ON o.node_id = lm.node_id
GROUP BY lm.level2;

SELECT * FROM tmp_stats;


-- STEP 3: Outlier transactions
DROP TEMPORARY TABLE IF EXISTS tmp_outliers;
CREATE TEMPORARY TABLE tmp_outliers AS
SELECT
    lm.level2,
    o.node_id                              AS id,
    o.nilai_order,
    s.average,
    s.stdev,
    (o.nilai_order - s.average)            AS jarak_average,
    (o.nilai_order - s.average) / s.stdev  AS z_score
FROM orders o
JOIN tmp_level2_map lm ON o.node_id = lm.node_id
JOIN tmp_stats s        ON lm.level2 = s.level2
WHERE
    o.nilai_order > s.average + 3 * s.stdev
    OR o.nilai_order < s.average - 3 * s.stdev;


-- STEP 4: Summary (separate temp table to avoid error 1137)
DROP TEMPORARY TABLE IF EXISTS tmp_summary;
CREATE TEMPORARY TABLE tmp_summary AS
SELECT
    level2,
    COUNT(*) AS jumlah_anomali
FROM tmp_outliers
GROUP BY level2;


-- STEP 5: Final output
SELECT
    level2,
    jumlah_anomali,
    NULL  AS id,
    NULL  AS nilai_order,
    NULL  AS average,
    NULL  AS stdev,
    NULL  AS jarak_average,
    NULL  AS z_score
FROM tmp_summary

UNION ALL

SELECT
    level2,
    NULL  AS jumlah_anomali,
    id,
    nilai_order,
    average,
    stdev,
    jarak_average,
    z_score
FROM tmp_outliers

ORDER BY level2, jumlah_anomali DESC;
