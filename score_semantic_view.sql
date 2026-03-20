-- Semantic Layer Quality Scorer for Snowflake
-- Run with: cortex source <connection> -- snowsql -f score_semantic_view.sql -D sv_fqn=DATABASE.SCHEMA.VIEW_NAME
-- Or execute each section manually substituting the FQN

-- Set your semantic view FQN here:
SET sv_fqn = 'DEMO.DEMO.SV_AQ';

-- Get DDL and parse into temp table for analysis
CREATE OR REPLACE TEMPORARY TABLE semantic_view_analysis AS
WITH ddl AS (
    SELECT GET_DDL('SEMANTIC_VIEW', $sv_fqn) AS ddl_text
),
parsed AS (
    SELECT 
        ddl_text,
        -- Count tables
        REGEXP_COUNT(ddl_text, 'DEMO\\.[A-Z_]+\\.[A-Z_]+(?=\\s+(primary|with|comment|\\)))', 0, 'i') AS table_count,
        -- Count facts
        REGEXP_COUNT(ddl_text, '\\s+facts\\s*\\(', 0, 'i') AS has_facts,
        (LENGTH(REGEXP_SUBSTR(ddl_text, 'facts\\s*\\([^)]+\\)', 1, 1, 'is')) - 
         LENGTH(REPLACE(REGEXP_SUBSTR(ddl_text, 'facts\\s*\\([^)]+\\)', 1, 1, 'is'), ' as ', ''))) / 4 AS fact_count,
        -- Count dimensions  
        REGEXP_COUNT(ddl_text, '\\s+dimensions\\s*\\(', 0, 'i') AS has_dimensions,
        (LENGTH(REGEXP_SUBSTR(ddl_text, 'dimensions\\s*\\([^)]+\\)', 1, 1, 'is')) - 
         LENGTH(REPLACE(REGEXP_SUBSTR(ddl_text, 'dimensions\\s*\\([^)]+\\)', 1, 1, 'is'), ' as ', ''))) / 4 AS dimension_count,
        -- Count comments
        REGEXP_COUNT(ddl_text, 'comment=''[^'']+''', 0, 'i') AS comment_count,
        -- Count synonyms
        REGEXP_COUNT(ddl_text, 'synonyms=\\(', 0, 'i') AS synonym_count,
        -- Has relationships
        REGEXP_COUNT(ddl_text, 'relationships\\s*\\(', 0, 'i') AS has_relationships,
        -- Has verified queries
        REGEXP_COUNT(ddl_text, 'verified_queries', 0, 'i') AS has_vqrs,
        -- Has custom instructions
        REGEXP_COUNT(ddl_text, 'custom_instructions', 0, 'i') AS has_custom_instructions,
        -- Has metrics
        REGEXP_COUNT(ddl_text, 'metrics\\s*\\(', 0, 'i') AS has_metrics
    FROM ddl
)
SELECT * FROM parsed;

-- Calculate quality score
SELECT 
    $sv_fqn AS semantic_view,
    
    -- Documentation Score (25 points max)
    LEAST(25, (comment_count * 2)) AS documentation_score,
    25 AS documentation_max,
    
    -- Synonyms Score (15 points max)  
    LEAST(15, (synonym_count * 1.5)) AS synonym_score,
    15 AS synonym_max,
    
    -- Structure Score (20 points max)
    CASE 
        WHEN fact_count > 0 AND dimension_count > 0 THEN 20
        WHEN fact_count > 0 OR dimension_count > 0 THEN 10
        ELSE 0
    END AS structure_score,
    20 AS structure_max,
    
    -- Relationships Score (15 points max)
    CASE 
        WHEN table_count <= 1 THEN 15  -- Single table doesn't need relationships
        WHEN has_relationships > 0 THEN 15
        ELSE 0
    END AS relationship_score,
    15 AS relationship_max,
    
    -- Advanced Features Score (15 points max)
    (CASE WHEN has_vqrs > 0 THEN 7 ELSE 0 END +
     CASE WHEN has_custom_instructions > 0 THEN 5 ELSE 0 END +
     CASE WHEN has_metrics > 0 THEN 3 ELSE 0 END) AS advanced_score,
    15 AS advanced_max,
    
    -- Completeness Score (10 points max)
    CASE 
        WHEN table_count > 0 AND (fact_count > 0 OR dimension_count > 0) AND comment_count > 0 THEN 10
        WHEN table_count > 0 AND (fact_count > 0 OR dimension_count > 0) THEN 7
        WHEN table_count > 0 THEN 4
        ELSE 0
    END AS completeness_score,
    10 AS completeness_max,
    
    -- Summary stats
    table_count,
    fact_count,
    dimension_count,
    comment_count,
    synonym_count,
    has_relationships > 0 AS has_relationships,
    has_vqrs > 0 AS has_verified_queries,
    has_custom_instructions > 0 AS has_custom_instructions,
    has_metrics > 0 AS has_metrics
FROM semantic_view_analysis;

-- Final score calculation
WITH scores AS (
    SELECT 
        LEAST(25, (comment_count * 2)) AS documentation_score,
        LEAST(15, (synonym_count * 1.5)) AS synonym_score,
        CASE 
            WHEN fact_count > 0 AND dimension_count > 0 THEN 20
            WHEN fact_count > 0 OR dimension_count > 0 THEN 10
            ELSE 0
        END AS structure_score,
        CASE 
            WHEN table_count <= 1 THEN 15
            WHEN has_relationships > 0 THEN 15
            ELSE 0
        END AS relationship_score,
        (CASE WHEN has_vqrs > 0 THEN 7 ELSE 0 END +
         CASE WHEN has_custom_instructions > 0 THEN 5 ELSE 0 END +
         CASE WHEN has_metrics > 0 THEN 3 ELSE 0 END) AS advanced_score,
        CASE 
            WHEN table_count > 0 AND (fact_count > 0 OR dimension_count > 0) AND comment_count > 0 THEN 10
            WHEN table_count > 0 AND (fact_count > 0 OR dimension_count > 0) THEN 7
            WHEN table_count > 0 THEN 4
            ELSE 0
        END AS completeness_score
    FROM semantic_view_analysis
),
final AS (
    SELECT 
        documentation_score + synonym_score + structure_score + 
        relationship_score + advanced_score + completeness_score AS total_score,
        100 AS max_score
    FROM scores
)
SELECT 
    $sv_fqn AS semantic_view,
    total_score,
    max_score,
    ROUND(total_score::FLOAT / max_score * 100, 1) AS percentage,
    CASE 
        WHEN total_score >= 97 THEN 'A+'
        WHEN total_score >= 93 THEN 'A'
        WHEN total_score >= 90 THEN 'A-'
        WHEN total_score >= 87 THEN 'B+'
        WHEN total_score >= 83 THEN 'B'
        WHEN total_score >= 80 THEN 'B-'
        WHEN total_score >= 77 THEN 'C+'
        WHEN total_score >= 73 THEN 'C'
        WHEN total_score >= 70 THEN 'C-'
        WHEN total_score >= 67 THEN 'D+'
        WHEN total_score >= 63 THEN 'D'
        WHEN total_score >= 60 THEN 'D-'
        ELSE 'F'
    END AS letter_grade
FROM final;
