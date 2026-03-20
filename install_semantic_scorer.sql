-- ============================================================================
-- SEMANTIC LAYER QUALITY MANAGEMENT - COMPLETE INSTALLATION SCRIPT
-- ============================================================================
-- Run this script to install all procedures in your target schema
-- Usage: Replace DEMO.DEMO with your target DATABASE.SCHEMA
-- ============================================================================

USE SCHEMA DEMO.DEMO;

-- ============================================================================
-- 1. CORE SCORING PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE SCORE_SEMANTIC_VIEW(sv_fqn VARCHAR)
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    ddl_text VARCHAR;
    table_count INT DEFAULT 0;
    comment_count INT DEFAULT 0;
    synonym_count INT DEFAULT 0;
    has_relationships INT DEFAULT 0;
    has_vqrs INT DEFAULT 0;
    has_custom_instructions INT DEFAULT 0;
    has_metrics INT DEFAULT 0;
    has_filters INT DEFAULT 0;
    has_facts INT DEFAULT 0;
    has_dimensions INT DEFAULT 0;
    
    doc_score FLOAT DEFAULT 0;
    synonym_score FLOAT DEFAULT 0;
    structure_score FLOAT DEFAULT 0;
    relationship_score FLOAT DEFAULT 0;
    advanced_score FLOAT DEFAULT 0;
    completeness_score FLOAT DEFAULT 0;
    total_score FLOAT DEFAULT 0;
    max_score INT DEFAULT 100;
    percentage FLOAT DEFAULT 0;
    letter_grade VARCHAR DEFAULT 'F';
    
    result VARIANT;
BEGIN
    SELECT GET_DDL('SEMANTIC_VIEW', :sv_fqn) INTO ddl_text;
    
    table_count := (LENGTH(ddl_text) - LENGTH(REPLACE(UPPER(ddl_text), 'DEMO.DEMO.', ''))) / 10;
    comment_count := (LENGTH(ddl_text) - LENGTH(REPLACE(LOWER(ddl_text), 'comment=', ''))) / 8;
    synonym_count := (LENGTH(ddl_text) - LENGTH(REPLACE(LOWER(ddl_text), 'synonyms=', ''))) / 9;
    has_relationships := CASE WHEN CONTAINS(LOWER(ddl_text), 'relationships') THEN 1 ELSE 0 END;
    has_vqrs := CASE WHEN CONTAINS(LOWER(ddl_text), 'verified_queries') THEN 1 ELSE 0 END;
    has_custom_instructions := CASE WHEN CONTAINS(LOWER(ddl_text), 'custom_instructions') THEN 1 ELSE 0 END;
    has_metrics := CASE WHEN CONTAINS(LOWER(ddl_text), 'metrics (') OR CONTAINS(LOWER(ddl_text), 'metrics(') THEN 1 ELSE 0 END;
    has_filters := CASE WHEN CONTAINS(LOWER(ddl_text), 'filters (') OR CONTAINS(LOWER(ddl_text), 'filters(') THEN 1 ELSE 0 END;
    has_facts := CASE WHEN CONTAINS(LOWER(ddl_text), 'facts (') OR CONTAINS(LOWER(ddl_text), 'facts(') THEN 1 ELSE 0 END;
    has_dimensions := CASE WHEN CONTAINS(LOWER(ddl_text), 'dimensions (') OR CONTAINS(LOWER(ddl_text), 'dimensions(') THEN 1 ELSE 0 END;
    
    doc_score := LEAST(25, comment_count * 1.5);
    synonym_score := LEAST(15, synonym_count * 1.0);
    
    IF (has_facts > 0 AND has_dimensions > 0) THEN
        structure_score := 20;
    ELSEIF (has_facts > 0 OR has_dimensions > 0) THEN
        structure_score := 12;
    ELSE
        structure_score := 5;
    END IF;
    
    IF (table_count <= 1) THEN
        relationship_score := 15;
    ELSEIF (has_relationships > 0) THEN
        relationship_score := 15;
    ELSE
        relationship_score := 0;
    END IF;
    
    advanced_score := 0;
    IF (has_vqrs > 0) THEN advanced_score := advanced_score + 6; END IF;
    IF (has_custom_instructions > 0) THEN advanced_score := advanced_score + 4; END IF;
    IF (has_metrics > 0) THEN advanced_score := advanced_score + 3; END IF;
    IF (has_filters > 0) THEN advanced_score := advanced_score + 2; END IF;
    
    IF (table_count > 0 AND (has_facts > 0 OR has_dimensions > 0) AND comment_count > 5) THEN
        completeness_score := 10;
    ELSEIF (table_count > 0 AND (has_facts > 0 OR has_dimensions > 0)) THEN
        completeness_score := 7;
    ELSEIF (table_count > 0) THEN
        completeness_score := 4;
    ELSE
        completeness_score := 0;
    END IF;
    
    total_score := doc_score + synonym_score + structure_score + relationship_score + advanced_score + completeness_score;
    percentage := ROUND(total_score / max_score * 100, 1);
    
    IF (percentage >= 97) THEN letter_grade := 'A+';
    ELSEIF (percentage >= 93) THEN letter_grade := 'A';
    ELSEIF (percentage >= 90) THEN letter_grade := 'A-';
    ELSEIF (percentage >= 87) THEN letter_grade := 'B+';
    ELSEIF (percentage >= 83) THEN letter_grade := 'B';
    ELSEIF (percentage >= 80) THEN letter_grade := 'B-';
    ELSEIF (percentage >= 77) THEN letter_grade := 'C+';
    ELSEIF (percentage >= 73) THEN letter_grade := 'C';
    ELSEIF (percentage >= 70) THEN letter_grade := 'C-';
    ELSEIF (percentage >= 67) THEN letter_grade := 'D+';
    ELSEIF (percentage >= 63) THEN letter_grade := 'D';
    ELSEIF (percentage >= 60) THEN letter_grade := 'D-';
    ELSE letter_grade := 'F';
    END IF;
    
    result := OBJECT_CONSTRUCT(
        'semantic_view', sv_fqn,
        'total_score', total_score,
        'max_score', max_score,
        'percentage', percentage,
        'letter_grade', letter_grade,
        'categories', OBJECT_CONSTRUCT(
            'documentation', OBJECT_CONSTRUCT('score', doc_score, 'max', 25),
            'synonyms', OBJECT_CONSTRUCT('score', synonym_score, 'max', 15),
            'structure', OBJECT_CONSTRUCT('score', structure_score, 'max', 20),
            'relationships', OBJECT_CONSTRUCT('score', relationship_score, 'max', 15),
            'advanced_features', OBJECT_CONSTRUCT('score', advanced_score, 'max', 15),
            'completeness', OBJECT_CONSTRUCT('score', completeness_score, 'max', 10)
        ),
        'summary', OBJECT_CONSTRUCT(
            'tables', table_count,
            'comments', comment_count,
            'synonyms', synonym_count,
            'has_relationships', has_relationships > 0,
            'has_vqrs', has_vqrs > 0,
            'has_custom_instructions', has_custom_instructions > 0,
            'has_metrics', has_metrics > 0
        )
    );
    
    RETURN result;
END;
$$;

-- ============================================================================
-- 2. VALIDATION PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE VALIDATE_SEMANTIC_VIEW(sv_fqn VARCHAR)
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    ddl_text VARCHAR;
    issues ARRAY DEFAULT ARRAY_CONSTRUCT();
    warnings ARRAY DEFAULT ARRAY_CONSTRUCT();
    info ARRAY DEFAULT ARRAY_CONSTRUCT();
    
    table_count INT DEFAULT 0;
    comment_count INT DEFAULT 0;
    synonym_count INT DEFAULT 0;
    has_relationships INT DEFAULT 0;
    has_vqrs INT DEFAULT 0;
    has_custom_instructions INT DEFAULT 0;
    has_metrics INT DEFAULT 0;
    has_facts INT DEFAULT 0;
    has_dimensions INT DEFAULT 0;
    has_filters INT DEFAULT 0;
    
    is_valid BOOLEAN DEFAULT TRUE;
    result VARIANT;
BEGIN
    SELECT GET_DDL('SEMANTIC_VIEW', :sv_fqn) INTO ddl_text;
    
    table_count := (LENGTH(ddl_text) - LENGTH(REPLACE(UPPER(ddl_text), 'DEMO.DEMO.', ''))) / 10;
    comment_count := (LENGTH(ddl_text) - LENGTH(REPLACE(LOWER(ddl_text), 'comment=', ''))) / 8;
    synonym_count := (LENGTH(ddl_text) - LENGTH(REPLACE(LOWER(ddl_text), 'synonyms=', ''))) / 9;
    has_relationships := CASE WHEN CONTAINS(LOWER(ddl_text), 'relationships') THEN 1 ELSE 0 END;
    has_vqrs := CASE WHEN CONTAINS(LOWER(ddl_text), 'verified_queries') THEN 1 ELSE 0 END;
    has_custom_instructions := CASE WHEN CONTAINS(LOWER(ddl_text), 'custom_instructions') THEN 1 ELSE 0 END;
    has_metrics := CASE WHEN CONTAINS(LOWER(ddl_text), 'metrics (') OR CONTAINS(LOWER(ddl_text), 'metrics(') THEN 1 ELSE 0 END;
    has_filters := CASE WHEN CONTAINS(LOWER(ddl_text), 'filters (') OR CONTAINS(LOWER(ddl_text), 'filters(') THEN 1 ELSE 0 END;
    has_facts := CASE WHEN CONTAINS(LOWER(ddl_text), 'facts (') OR CONTAINS(LOWER(ddl_text), 'facts(') THEN 1 ELSE 0 END;
    has_dimensions := CASE WHEN CONTAINS(LOWER(ddl_text), 'dimensions (') OR CONTAINS(LOWER(ddl_text), 'dimensions(') THEN 1 ELSE 0 END;
    
    IF (has_facts = 0 AND has_dimensions = 0) THEN
        issues := ARRAY_APPEND(issues, OBJECT_CONSTRUCT('severity', 'CRITICAL', 'code', 'NO_COLUMNS', 'message', 'No facts or dimensions defined'));
        is_valid := FALSE;
    END IF;
    
    IF (table_count > 1 AND has_relationships = 0) THEN
        issues := ARRAY_APPEND(issues, OBJECT_CONSTRUCT('severity', 'CRITICAL', 'code', 'MISSING_RELATIONSHIPS', 'message', 'Multiple tables (' || table_count || ') but no relationships defined'));
        is_valid := FALSE;
    END IF;
    
    IF (comment_count < 3) THEN
        warnings := ARRAY_APPEND(warnings, OBJECT_CONSTRUCT('severity', 'WARNING', 'code', 'LOW_DOCUMENTATION', 'message', 'Only ' || comment_count || ' comments'));
    END IF;
    
    IF (synonym_count = 0) THEN
        warnings := ARRAY_APPEND(warnings, OBJECT_CONSTRUCT('severity', 'WARNING', 'code', 'NO_SYNONYMS', 'message', 'No synonyms defined'));
    END IF;
    
    IF (has_vqrs = 0) THEN
        warnings := ARRAY_APPEND(warnings, OBJECT_CONSTRUCT('severity', 'WARNING', 'code', 'NO_VQRS', 'message', 'No verified query references'));
    END IF;
    
    IF (has_custom_instructions = 0) THEN
        info := ARRAY_APPEND(info, OBJECT_CONSTRUCT('severity', 'INFO', 'code', 'NO_INSTRUCTIONS', 'message', 'Consider adding custom_instructions'));
    END IF;
    
    IF (has_metrics = 0 AND has_facts > 0) THEN
        info := ARRAY_APPEND(info, OBJECT_CONSTRUCT('severity', 'INFO', 'code', 'NO_METRICS', 'message', 'Consider adding computed metrics'));
    END IF;
    
    IF (has_filters = 0) THEN
        info := ARRAY_APPEND(info, OBJECT_CONSTRUCT('severity', 'INFO', 'code', 'NO_FILTERS', 'message', 'Consider adding named filters'));
    END IF;
    
    result := OBJECT_CONSTRUCT(
        'semantic_view', sv_fqn,
        'is_valid', is_valid,
        'issue_count', ARRAY_SIZE(issues),
        'warning_count', ARRAY_SIZE(warnings),
        'info_count', ARRAY_SIZE(info),
        'issues', issues,
        'warnings', warnings,
        'recommendations', info,
        'summary', OBJECT_CONSTRUCT(
            'tables', table_count,
            'comments', comment_count,
            'synonyms', synonym_count,
            'has_facts', has_facts > 0,
            'has_dimensions', has_dimensions > 0,
            'has_relationships', has_relationships > 0,
            'has_vqrs', has_vqrs > 0,
            'has_metrics', has_metrics > 0
        )
    );
    
    RETURN result;
END;
$$;

-- ============================================================================
-- 3. REPORT GENERATION PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE GENERATE_QUALITY_REPORT(sv_fqn VARCHAR)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
DECLARE
    score_result VARIANT;
    val_result VARIANT;
    report VARCHAR DEFAULT '';
    is_valid_str VARCHAR;
    has_facts_str VARCHAR;
    has_dims_str VARCHAR;
    has_vqrs_str VARCHAR;
BEGIN
    CALL SCORE_SEMANTIC_VIEW(:sv_fqn) INTO :score_result;
    CALL VALIDATE_SEMANTIC_VIEW(:sv_fqn) INTO :val_result;
    
    is_valid_str := CASE WHEN val_result:is_valid::BOOLEAN THEN '✅' ELSE '❌' END;
    has_facts_str := CASE WHEN val_result:summary:has_facts::BOOLEAN THEN '✅' ELSE '❌' END;
    has_dims_str := CASE WHEN val_result:summary:has_dimensions::BOOLEAN THEN '✅' ELSE '❌' END;
    has_vqrs_str := CASE WHEN val_result:summary:has_vqrs::BOOLEAN THEN '✅' ELSE '❌' END;
    
    report := '
╔══════════════════════════════════════════════════════════════════╗
║           SEMANTIC LAYER QUALITY REPORT                          ║
╚══════════════════════════════════════════════════════════════════╝

📊 Semantic View: ' || sv_fqn || '

┌──────────────────────────────────────────────────────────────────┐
│  OVERALL SCORE: ' || LPAD(score_result:percentage::VARCHAR, 5) || '%  |  Grade: ' || RPAD(score_result:letter_grade::VARCHAR, 3) || '  |  Valid: ' || is_valid_str || '     │
└──────────────────────────────────────────────────────────────────┘

📈 CATEGORY BREAKDOWN (score/max)
────────────────────────────────────────────────────────────────────
  Documentation     ' || LPAD(score_result:categories:documentation:score::VARCHAR, 5) || ' / 25
  Synonyms          ' || LPAD(score_result:categories:synonyms:score::VARCHAR, 5) || ' / 15
  Structure         ' || LPAD(score_result:categories:structure:score::VARCHAR, 5) || ' / 20
  Relationships     ' || LPAD(score_result:categories:relationships:score::VARCHAR, 5) || ' / 15
  Advanced Features ' || LPAD(score_result:categories:advanced_features:score::VARCHAR, 5) || ' / 15
  Completeness      ' || LPAD(score_result:categories:completeness:score::VARCHAR, 5) || ' / 10

📋 SUMMARY
────────────────────────────────────────────────────────────────────
  Tables: ' || val_result:summary:tables || '  |  Comments: ' || val_result:summary:comments || '  |  Synonyms: ' || val_result:summary:synonyms || '
  Has Facts: ' || has_facts_str || '  |  Has Dimensions: ' || has_dims_str || '  |  Has VQRs: ' || has_vqrs_str || '

⚠️  VALIDATION RESULTS
────────────────────────────────────────────────────────────────────
  Critical Issues:   ' || val_result:issue_count || '
  Warnings:          ' || val_result:warning_count || '
  Recommendations:   ' || val_result:info_count || '
';

    RETURN report;
END;
$$;

-- ============================================================================
-- 4. REMEDIATION PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE GET_REMEDIATION(sv_fqn VARCHAR)
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    score_result VARIANT;
    val_result VARIANT;
    remediation ARRAY DEFAULT ARRAY_CONSTRUCT();
    result VARIANT;
BEGIN
    CALL SCORE_SEMANTIC_VIEW(:sv_fqn) INTO :score_result;
    CALL VALIDATE_SEMANTIC_VIEW(:sv_fqn) INTO :val_result;
    
    IF (score_result:categories:documentation:score < 20) THEN
        remediation := ARRAY_APPEND(remediation, OBJECT_CONSTRUCT(
            'category', 'Documentation',
            'priority', 'HIGH',
            'action', 'Add comments to all tables and columns',
            'sql_template', 'ALTER SEMANTIC VIEW ' || sv_fqn || ' MODIFY TABLE <table_name> SET COMMENT = ''<description>'';',
            'impact', '+' || (25 - score_result:categories:documentation:score::INT) || ' points potential'
        ));
    END IF;
    
    IF (score_result:categories:synonyms:score < 10) THEN
        remediation := ARRAY_APPEND(remediation, OBJECT_CONSTRUCT(
            'category', 'Synonyms',
            'priority', 'MEDIUM',
            'action', 'Add synonyms for columns',
            'sql_template', 'ALTER SEMANTIC VIEW ' || sv_fqn || ' MODIFY FACT <fact_name> SET SYNONYMS = (''alias1'', ''alias2'');',
            'impact', '+' || (15 - score_result:categories:synonyms:score::INT) || ' points potential'
        ));
    END IF;
    
    IF (score_result:categories:relationships:score = 0) THEN
        remediation := ARRAY_APPEND(remediation, OBJECT_CONSTRUCT(
            'category', 'Relationships',
            'priority', 'CRITICAL',
            'action', 'Define relationships between tables',
            'sql_template', 'ALTER SEMANTIC VIEW ' || sv_fqn || ' ADD RELATIONSHIP <name> FROM <table1>(<col>) TO <table2>(<col>) AS MANY_TO_ONE;',
            'impact', '+15 points potential'
        ));
    END IF;
    
    IF (val_result:summary:has_vqrs::BOOLEAN = FALSE) THEN
        remediation := ARRAY_APPEND(remediation, OBJECT_CONSTRUCT(
            'category', 'Verified Queries',
            'priority', 'HIGH',
            'action', 'Add verified query references (VQRs)',
            'sql_template', 'ALTER SEMANTIC VIEW ' || sv_fqn || ' ADD VERIFIED_QUERY <name> AS ''SELECT ...'' WITH QUESTION = ''...'';',
            'impact', '+6 points potential'
        ));
    END IF;
    
    IF (val_result:summary:has_custom_instructions::BOOLEAN = FALSE) THEN
        remediation := ARRAY_APPEND(remediation, OBJECT_CONSTRUCT(
            'category', 'Custom Instructions',
            'priority', 'MEDIUM',
            'action', 'Add custom instructions',
            'sql_template', 'ALTER SEMANTIC VIEW ' || sv_fqn || ' SET CUSTOM_INSTRUCTIONS = ''When querying...'';',
            'impact', '+4 points potential'
        ));
    END IF;
    
    IF (val_result:summary:has_metrics::BOOLEAN = FALSE AND val_result:summary:has_facts::BOOLEAN = TRUE) THEN
        remediation := ARRAY_APPEND(remediation, OBJECT_CONSTRUCT(
            'category', 'Metrics',
            'priority', 'LOW',
            'action', 'Add computed metrics',
            'sql_template', 'ALTER SEMANTIC VIEW ' || sv_fqn || ' ADD METRIC <name> AS SUM(<fact>) WITH COMMENT = ''...'';',
            'impact', '+3 points potential'
        ));
    END IF;
    
    result := OBJECT_CONSTRUCT(
        'semantic_view', sv_fqn,
        'current_score', score_result:percentage,
        'current_grade', score_result:letter_grade,
        'remediation_count', ARRAY_SIZE(remediation),
        'potential_score', LEAST(100, score_result:percentage::INT + 
            CASE WHEN score_result:categories:documentation:score < 20 THEN 25 - score_result:categories:documentation:score::INT ELSE 0 END +
            CASE WHEN score_result:categories:synonyms:score < 10 THEN 15 - score_result:categories:synonyms:score::INT ELSE 0 END +
            CASE WHEN score_result:categories:relationships:score = 0 THEN 15 ELSE 0 END),
        'remediation_steps', remediation
    );
    
    RETURN result;
END;
$$;

-- ============================================================================
-- 5. TEST SUITE
-- ============================================================================

-- 5a. Suite 1: Scoring tests
CREATE OR REPLACE PROCEDURE TEST_SCORING()
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    tp INT DEFAULT 0;
    tf INT DEFAULT 0;
    res ARRAY DEFAULT ARRAY_CONSTRUCT();
    r VARIANT;
    tn VARCHAR;
    tp_flag BOOLEAN;
    msg VARCHAR;
BEGIN
    tn := 'score_has_required_keys';
    BEGIN
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:percentage IS NOT NULL AND r:letter_grade IS NOT NULL AND r:total_score IS NOT NULL AND r:max_score IS NOT NULL AND r:categories IS NOT NULL AND r:summary IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'All required keys present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing required keys'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'score_in_range';
    BEGIN
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:percentage >= 0 AND r:percentage <= 100) THEN
            tp_flag := TRUE; msg := 'Score ' || r:percentage || ' in [0,100]'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Score out of range: ' || r:percentage; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'valid_letter_grade';
    BEGIN
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:letter_grade IN ('A+','A','A-','B+','B','B-','C+','C','C-','D+','D','D-','F')) THEN
            tp_flag := TRUE; msg := 'Grade ' || r:letter_grade || ' is valid'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid grade: ' || r:letter_grade; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'all_categories_present';
    BEGIN
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:categories:documentation IS NOT NULL AND r:categories:synonyms IS NOT NULL AND r:categories:structure IS NOT NULL AND r:categories:relationships IS NOT NULL AND r:categories:advanced_features IS NOT NULL AND r:categories:completeness IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'All 6 categories present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing categories'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'category_sum_equals_total';
    BEGIN
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        LET cat_sum FLOAT := r:categories:documentation:score::FLOAT + r:categories:synonyms:score::FLOAT + r:categories:structure:score::FLOAT + r:categories:relationships:score::FLOAT + r:categories:advanced_features:score::FLOAT + r:categories:completeness:score::FLOAT;
        IF (ABS(cat_sum - r:total_score::FLOAT) < 0.2) THEN
            tp_flag := TRUE; msg := 'Sum ' || cat_sum || ' matches total ' || r:total_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Sum ' || cat_sum || ' != total ' || r:total_score; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'no_category_exceeds_max';
    BEGIN
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:categories:documentation:score <= 25 AND r:categories:synonyms:score <= 15 AND r:categories:structure:score <= 20 AND r:categories:relationships:score <= 15 AND r:categories:advanced_features:score <= 15 AND r:categories:completeness:score <= 10) THEN
            tp_flag := TRUE; msg := 'All categories within max'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Category exceeded max'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'summary_fields_present';
    BEGIN
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:summary:tables IS NOT NULL AND r:summary:comments IS NOT NULL AND r:summary:synonyms IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Summary has required fields'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Summary missing fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'invalid_fqn_errors';
    BEGIN
        CALL SCORE_SEMANTIC_VIEW('NONEXISTENT.DB.VIEW') INTO :r;
        tp_flag := FALSE; msg := 'Should have thrown error'; tf := tf + 1;
    EXCEPTION WHEN OTHER THEN
        tp_flag := TRUE; msg := 'Correctly errored on bad FQN'; tp := tp + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'deterministic_scoring';
    BEGIN
        LET r1 VARIANT;
        LET r2 VARIANT;
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r1;
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r2;
        IF (r1:percentage = r2:percentage) THEN
            tp_flag := TRUE; msg := 'Both runs returned ' || r1:percentage; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := r1:percentage || ' != ' || r2:percentage; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    RETURN OBJECT_CONSTRUCT('passed', tp, 'failed', tf, 'results', res);
END;
$$;

-- 5b. Suite 2: Validation tests
CREATE OR REPLACE PROCEDURE TEST_VALIDATION()
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    tp INT DEFAULT 0;
    tf INT DEFAULT 0;
    res ARRAY DEFAULT ARRAY_CONSTRUCT();
    r VARIANT;
    tn VARCHAR;
    tp_flag BOOLEAN;
    msg VARCHAR;
BEGIN
    tn := 'validation_returns_is_valid';
    BEGIN
        CALL VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:is_valid IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'is_valid = ' || r:is_valid; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing is_valid'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'issue_counts_non_negative';
    BEGIN
        CALL VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:issue_count >= 0 AND r:warning_count >= 0 AND r:info_count >= 0) THEN
            tp_flag := TRUE; msg := 'All counts >= 0'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Negative count found'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'result_arrays_valid';
    BEGIN
        CALL VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (ARRAY_SIZE(r:issues) >= 0 AND ARRAY_SIZE(r:warnings) >= 0 AND ARRAY_SIZE(r:recommendations) >= 0) THEN
            tp_flag := TRUE; msg := 'All result arrays present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid arrays'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'validation_summary_present';
    BEGIN
        CALL VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:summary:tables IS NOT NULL AND r:summary:has_facts IS NOT NULL AND r:summary:has_dimensions IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Summary fields present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Summary incomplete'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'multi_table_no_rels_invalid';
    BEGIN
        CALL VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.AIRQUALITY') INTO :r;
        IF (r:is_valid::BOOLEAN = FALSE AND r:issue_count > 0) THEN
            tp_flag := TRUE; msg := 'Correctly flagged invalid (multi-table, no rels)'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Should be invalid: is_valid=' || r:is_valid || ' issues=' || r:issue_count; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'issues_have_severity_and_code';
    BEGIN
        CALL VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.AIRQUALITY') INTO :r;
        LET first_issue VARIANT := r:issues[0];
        IF (first_issue:severity IS NOT NULL AND first_issue:code IS NOT NULL AND first_issue:message IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Issue has severity, code, message'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Issue missing fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    RETURN OBJECT_CONSTRUCT('passed', tp, 'failed', tf, 'results', res);
END;
$$;

-- 5c. Suite 3: Report tests
CREATE OR REPLACE PROCEDURE TEST_REPORT()
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    tp INT DEFAULT 0;
    tf INT DEFAULT 0;
    res ARRAY DEFAULT ARRAY_CONSTRUCT();
    r VARCHAR;
    tn VARCHAR;
    tp_flag BOOLEAN;
    msg VARCHAR;
BEGIN
    tn := 'report_not_empty';
    BEGIN
        CALL GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ') INTO :r;
        IF (LENGTH(r) > 100) THEN
            tp_flag := TRUE; msg := 'Report length: ' || LENGTH(r); tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Report too short: ' || LENGTH(r); tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'report_contains_score';
    BEGIN
        CALL GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ') INTO :r;
        IF (CONTAINS(r, 'OVERALL SCORE') AND CONTAINS(r, 'Grade:')) THEN
            tp_flag := TRUE; msg := 'Report has score and grade'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing score/grade in report'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'report_has_categories';
    BEGIN
        CALL GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ') INTO :r;
        IF (CONTAINS(r, 'Documentation') AND CONTAINS(r, 'Synonyms') AND CONTAINS(r, 'Structure') AND CONTAINS(r, 'Relationships') AND CONTAINS(r, 'Advanced Features') AND CONTAINS(r, 'Completeness')) THEN
            tp_flag := TRUE; msg := 'All categories in report'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing categories in report'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'report_has_validation';
    BEGIN
        CALL GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ') INTO :r;
        IF (CONTAINS(r, 'VALIDATION RESULTS') AND CONTAINS(r, 'Critical Issues')) THEN
            tp_flag := TRUE; msg := 'Validation section present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing validation section'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    RETURN OBJECT_CONSTRUCT('passed', tp, 'failed', tf, 'results', res);
END;
$$;

-- 5d. Suite 4: Remediation tests
CREATE OR REPLACE PROCEDURE TEST_REMEDIATION()
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    tp INT DEFAULT 0;
    tf INT DEFAULT 0;
    res ARRAY DEFAULT ARRAY_CONSTRUCT();
    r VARIANT;
    tn VARCHAR;
    tp_flag BOOLEAN;
    msg VARCHAR;
BEGIN
    tn := 'remediation_has_scores';
    BEGIN
        CALL GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:current_score IS NOT NULL AND r:potential_score IS NOT NULL AND r:current_grade IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Has current=' || r:current_score || ' potential=' || r:potential_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing score fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'potential_gte_current';
    BEGIN
        CALL GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:potential_score >= r:current_score) THEN
            tp_flag := TRUE; msg := r:potential_score || ' >= ' || r:current_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := r:potential_score || ' < ' || r:current_score; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'remediation_steps_complete';
    BEGIN
        CALL GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        LET step VARIANT := r:remediation_steps[0];
        IF (step:category IS NOT NULL AND step:priority IS NOT NULL AND step:action IS NOT NULL AND step:sql_template IS NOT NULL AND step:impact IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Step has all fields'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Step missing fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'low_score_has_steps';
    BEGIN
        CALL GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:remediation_count > 0) THEN
            tp_flag := TRUE; msg := r:remediation_count || ' steps for low-scoring view'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'No steps for low-scoring view'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'valid_priority_values';
    BEGIN
        CALL GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        LET all_valid BOOLEAN := TRUE;
        FOR i IN 0 TO ARRAY_SIZE(r:remediation_steps) - 1 DO
            LET p VARCHAR := r:remediation_steps[i]:priority::VARCHAR;
            IF (p NOT IN ('CRITICAL', 'HIGH', 'MEDIUM', 'LOW')) THEN
                all_valid := FALSE;
            END IF;
        END FOR;
        IF (all_valid) THEN
            tp_flag := TRUE; msg := 'All priorities valid'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid priority found'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    RETURN OBJECT_CONSTRUCT('passed', tp, 'failed', tf, 'results', res);
END;
$$;

-- 5e. Suite 5: UDF tests
CREATE OR REPLACE PROCEDURE TEST_UDFS()
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    tp INT DEFAULT 0;
    tf INT DEFAULT 0;
    res ARRAY DEFAULT ARRAY_CONSTRUCT();
    tn VARCHAR;
    tp_flag BOOLEAN;
    msg VARCHAR;
BEGIN
    tn := 'letter_grade_boundaries';
    BEGIN
        IF (GET_LETTER_GRADE(100) = 'A+' AND GET_LETTER_GRADE(97) = 'A+' AND GET_LETTER_GRADE(96) = 'A' AND GET_LETTER_GRADE(59) = 'F' AND GET_LETTER_GRADE(0) = 'F') THEN
            tp_flag := TRUE; msg := 'All boundary grades correct'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Grade boundary mismatch'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'letter_grade_all_tiers';
    BEGIN
        IF (GET_LETTER_GRADE(90) = 'A-' AND GET_LETTER_GRADE(87) = 'B+' AND GET_LETTER_GRADE(83) = 'B' AND GET_LETTER_GRADE(80) = 'B-' AND GET_LETTER_GRADE(77) = 'C+' AND GET_LETTER_GRADE(73) = 'C' AND GET_LETTER_GRADE(70) = 'C-' AND GET_LETTER_GRADE(67) = 'D+' AND GET_LETTER_GRADE(63) = 'D' AND GET_LETTER_GRADE(60) = 'D-') THEN
            tp_flag := TRUE; msg := 'All grade tiers correct'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Some tiers wrong'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'udf_score_has_percentage';
    BEGIN
        LET s OBJECT;
        SELECT GET_SV_SCORE('DEMO.DEMO.SV_AQ') INTO :s;
        IF (s:percentage IS NOT NULL AND s:percentage >= 0 AND s:percentage <= 100) THEN
            tp_flag := TRUE; msg := 'UDF score: ' || s:percentage; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid UDF score'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'udf_matches_procedure';
    BEGIN
        LET udf_score FLOAT;
        LET proc_result VARIANT;
        SELECT GET_SV_SCORE('DEMO.DEMO.SV_AQ'):percentage::FLOAT INTO :udf_score;
        CALL SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :proc_result;
        IF (ABS(udf_score - proc_result:percentage::FLOAT) < 5) THEN
            tp_flag := TRUE; msg := 'UDF=' || udf_score || ' ~= Proc=' || proc_result:percentage; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'UDF=' || udf_score || ' != Proc=' || proc_result:percentage; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    RETURN OBJECT_CONSTRUCT('passed', tp, 'failed', tf, 'results', res);
END;
$$;

-- 5f. Suite 6: Optimization tests
CREATE OR REPLACE PROCEDURE TEST_OPTIMIZATION()
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    tp INT DEFAULT 0;
    tf INT DEFAULT 0;
    res ARRAY DEFAULT ARRAY_CONSTRUCT();
    r VARIANT;
    tn VARCHAR;
    tp_flag BOOLEAN;
    msg VARCHAR;
BEGIN
    tn := 'enhance_yaml_returns_string';
    BEGIN
        LET yaml_in VARCHAR;
        LET yaml_out VARCHAR;
        SELECT SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW('DEMO.DEMO.FINANCIAL') INTO yaml_in;
        SELECT ENHANCE_SEMANTIC_YAML(:yaml_in) INTO yaml_out;
        IF (LENGTH(yaml_out) > LENGTH(yaml_in)) THEN
            tp_flag := TRUE; msg := 'Enhanced YAML is longer (' || LENGTH(yaml_out) || ' > ' || LENGTH(yaml_in) || ')'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Enhanced YAML not larger'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'enhance_adds_synonyms';
    BEGIN
        LET yaml_in VARCHAR;
        LET yaml_out VARCHAR;
        SELECT SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW('DEMO.DEMO.FINANCIAL') INTO yaml_in;
        SELECT ENHANCE_SEMANTIC_YAML(:yaml_in) INTO yaml_out;
        IF (CONTAINS(LOWER(yaml_out), 'synonyms:')) THEN
            tp_flag := TRUE; msg := 'Synonyms added to YAML'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'No synonyms in output'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'enhance_adds_custom_instructions';
    BEGIN
        LET yaml_in VARCHAR;
        LET yaml_out VARCHAR;
        SELECT SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW('DEMO.DEMO.FINANCIAL') INTO yaml_in;
        SELECT ENHANCE_SEMANTIC_YAML(:yaml_in) INTO yaml_out;
        IF (CONTAINS(LOWER(yaml_out), 'custom_instructions:')) THEN
            tp_flag := TRUE; msg := 'Custom instructions added'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'No custom_instructions'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'preview_has_required_fields';
    BEGIN
        CALL PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:current_score IS NOT NULL AND r:projected_score IS NOT NULL AND r:improvement IS NOT NULL AND r:current_grade IS NOT NULL AND r:projected_grade IS NOT NULL AND r:enhanced_yaml IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'All preview fields present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing preview fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'preview_projected_gte_current';
    BEGIN
        CALL PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:projected_score >= r:current_score) THEN
            tp_flag := TRUE; msg := 'Projected ' || r:projected_score || ' >= current ' || r:current_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Projected < current'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'apply_dry_run_returns_preview';
    BEGIN
        CALL APPLY_OPTIMIZATION('DEMO.DEMO.FINANCIAL', TRUE) INTO :r;
        IF (r:status = 'PREVIEW') THEN
            tp_flag := TRUE; msg := 'Dry run returns PREVIEW'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Status: ' || r:status; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'apply_returns_commands';
    BEGIN
        CALL APPLY_OPTIMIZATION('DEMO.DEMO.FINANCIAL', FALSE) INTO :r;
        IF (r:status = 'READY_TO_APPLY' AND r:apply_command IS NOT NULL AND r:verify_command IS NOT NULL AND r:backup_ddl IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'READY_TO_APPLY with commands and backup'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing commands or status wrong: ' || r:status; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'apply_command_valid_sql';
    BEGIN
        CALL APPLY_OPTIMIZATION('DEMO.DEMO.FINANCIAL', FALSE) INTO :r;
        IF (CONTAINS(r:apply_command::VARCHAR, 'SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML')) THEN
            tp_flag := TRUE; msg := 'Apply command contains correct function'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid apply command'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'apply_invalid_fqn_errors';
    BEGIN
        CALL APPLY_OPTIMIZATION('BADVIEW', TRUE) INTO :r;
        IF (r:status = 'ERROR') THEN
            tp_flag := TRUE; msg := 'Correctly returned ERROR for bad FQN'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Should have returned ERROR'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN
        tp_flag := TRUE; msg := 'Correctly errored on bad FQN'; tp := tp + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    tn := 'preview_deterministic';
    BEGIN
        LET r1 VARIANT;
        LET r2 VARIANT;
        CALL PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL') INTO :r1;
        CALL PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL') INTO :r2;
        IF (r1:projected_score = r2:projected_score) THEN
            tp_flag := TRUE; msg := 'Both runs returned ' || r1:projected_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := r1:projected_score || ' != ' || r2:projected_score; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    RETURN OBJECT_CONSTRUCT('passed', tp, 'failed', tf, 'results', res);
END;
$$;

-- 5g. Master test runner
CREATE OR REPLACE PROCEDURE RUN_ALL_TESTS()
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    total_passed INT DEFAULT 0;
    total_failed INT DEFAULT 0;
    all_results ARRAY DEFAULT ARRAY_CONSTRUCT();
    suite_result VARIANT;
    suite_passed INT;
    suite_failed INT;
BEGIN
    CALL TEST_SCORING() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'scoring', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    CALL TEST_VALIDATION() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'validation', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    CALL TEST_REPORT() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'report', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    CALL TEST_REMEDIATION() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'remediation', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    CALL TEST_UDFS() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'udfs', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    CALL TEST_OPTIMIZATION() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'optimization', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    RETURN OBJECT_CONSTRUCT(
        'total_tests', total_passed + total_failed,
        'passed', total_passed,
        'failed', total_failed,
        'success_rate', ROUND(total_passed / NULLIF(total_passed + total_failed, 0) * 100, 1),
        'status', CASE WHEN total_failed = 0 THEN 'ALL PASSED' ELSE 'FAILURES' END,
        'suites', all_results
    );
END;
$$;

-- 5h. Legacy test runner (backward compatibility)
CREATE OR REPLACE PROCEDURE TEST_SEMANTIC_SCORER()
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    r VARIANT;
BEGIN
    CALL RUN_ALL_TESTS() INTO :r;
    RETURN r;
END;
$$;

-- ============================================================================
-- 6. BATCH SCORING PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE SCORE_ALL_IN_SCHEMA(db_name VARCHAR, schema_name VARCHAR)
RETURNS TABLE (
    semantic_view VARCHAR,
    score FLOAT,
    grade VARCHAR,
    is_valid BOOLEAN,
    issues INT,
    warnings INT,
    documentation FLOAT,
    synonyms FLOAT,
    structure FLOAT,
    relationships FLOAT,
    advanced FLOAT,
    completeness FLOAT
)
LANGUAGE SQL
AS
$$
DECLARE
    rs RESULTSET;
    sv_cursor CURSOR FOR 
        SELECT name FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));
BEGIN
    EXECUTE IMMEDIATE 'SHOW SEMANTIC VIEWS IN ' || db_name || '.' || schema_name;
    
    CREATE OR REPLACE TEMPORARY TABLE _sv_scores (
        semantic_view VARCHAR,
        score FLOAT,
        grade VARCHAR,
        is_valid BOOLEAN,
        issues INT,
        warnings INT,
        documentation FLOAT,
        synonyms FLOAT,
        structure FLOAT,
        relationships FLOAT,
        advanced FLOAT,
        completeness FLOAT
    );
    
    FOR sv IN sv_cursor DO
        LET fqn VARCHAR := db_name || '.' || schema_name || '.' || sv.name;
        LET score_result VARIANT;
        LET val_result VARIANT;
        
        BEGIN
            CALL SCORE_SEMANTIC_VIEW(:fqn) INTO :score_result;
            CALL VALIDATE_SEMANTIC_VIEW(:fqn) INTO :val_result;
            
            INSERT INTO _sv_scores VALUES (
                :fqn,
                score_result:percentage::FLOAT,
                score_result:letter_grade::VARCHAR,
                val_result:is_valid::BOOLEAN,
                val_result:issue_count::INT,
                val_result:warning_count::INT,
                score_result:categories:documentation:score::FLOAT,
                score_result:categories:synonyms:score::FLOAT,
                score_result:categories:structure:score::FLOAT,
                score_result:categories:relationships:score::FLOAT,
                score_result:categories:advanced_features:score::FLOAT,
                score_result:categories:completeness:score::FLOAT
            );
        EXCEPTION WHEN OTHER THEN
            INSERT INTO _sv_scores VALUES (:fqn, 0, 'ERR', FALSE, -1, -1, 0, 0, 0, 0, 0, 0);
        END;
    END FOR;
    
    rs := (SELECT * FROM _sv_scores ORDER BY score DESC);
    RETURN TABLE(rs);
END;
$$;

-- ============================================================================
-- 7. UDF FOR FAST BATCH SCORING (No procedure call overhead)
-- ============================================================================
CREATE OR REPLACE FUNCTION GET_SV_SCORE(sv_fqn VARCHAR)
RETURNS OBJECT
LANGUAGE SQL
AS
$$
    SELECT OBJECT_CONSTRUCT(
        'semantic_view', sv_fqn,
        'percentage', 
            LEAST(25, (LENGTH(ddl) - LENGTH(REPLACE(LOWER(ddl), 'comment=', ''))) / 8 * 1.5) +
            LEAST(15, (LENGTH(ddl) - LENGTH(REPLACE(LOWER(ddl), 'synonyms=', ''))) / 9 * 1.0) +
            CASE WHEN CONTAINS(LOWER(ddl), 'facts (') AND CONTAINS(LOWER(ddl), 'dimensions (') THEN 20
                 WHEN CONTAINS(LOWER(ddl), 'facts (') OR CONTAINS(LOWER(ddl), 'dimensions (') THEN 12 ELSE 5 END +
            CASE WHEN (LENGTH(ddl) - LENGTH(REPLACE(UPPER(ddl), 'DEMO.DEMO.', ''))) / 10 <= 1 THEN 15
                 WHEN CONTAINS(LOWER(ddl), 'relationships') THEN 15 ELSE 0 END +
            CASE WHEN CONTAINS(LOWER(ddl), 'verified_queries') THEN 6 ELSE 0 END +
            CASE WHEN CONTAINS(LOWER(ddl), 'custom_instructions') THEN 4 ELSE 0 END +
            CASE WHEN CONTAINS(LOWER(ddl), 'metrics (') THEN 3 ELSE 0 END +
            CASE WHEN CONTAINS(LOWER(ddl), 'filters (') THEN 2 ELSE 0 END +
            CASE WHEN (LENGTH(ddl) - LENGTH(REPLACE(LOWER(ddl), 'comment=', ''))) / 8 > 5 THEN 10
                 WHEN (LENGTH(ddl) - LENGTH(REPLACE(UPPER(ddl), 'DEMO.DEMO.', ''))) / 10 > 0 THEN 7 ELSE 4 END,
        'comments', (LENGTH(ddl) - LENGTH(REPLACE(LOWER(ddl), 'comment=', ''))) / 8,
        'synonyms', (LENGTH(ddl) - LENGTH(REPLACE(LOWER(ddl), 'synonyms=', ''))) / 9,
        'has_vqrs', CONTAINS(LOWER(ddl), 'verified_queries'),
        'has_relationships', CONTAINS(LOWER(ddl), 'relationships'),
        'is_valid', NOT ((LENGTH(ddl) - LENGTH(REPLACE(UPPER(ddl), 'DEMO.DEMO.', ''))) / 10 > 1 AND NOT CONTAINS(LOWER(ddl), 'relationships'))
    )
    FROM (SELECT GET_DDL('SEMANTIC_VIEW', sv_fqn) AS ddl)
$$;

CREATE OR REPLACE FUNCTION GET_LETTER_GRADE(pct FLOAT)
RETURNS VARCHAR
LANGUAGE SQL
AS
$$
    CASE 
        WHEN pct >= 97 THEN 'A+'
        WHEN pct >= 93 THEN 'A'
        WHEN pct >= 90 THEN 'A-'
        WHEN pct >= 87 THEN 'B+'
        WHEN pct >= 83 THEN 'B'
        WHEN pct >= 80 THEN 'B-'
        WHEN pct >= 77 THEN 'C+'
        WHEN pct >= 73 THEN 'C'
        WHEN pct >= 70 THEN 'C-'
        WHEN pct >= 67 THEN 'D+'
        WHEN pct >= 63 THEN 'D'
        WHEN pct >= 60 THEN 'D-'
        ELSE 'F'
    END
$$;

-- ============================================================================
-- 8. YAML ENHANCEMENT UDF (Python)
-- ============================================================================
CREATE OR REPLACE FUNCTION ENHANCE_SEMANTIC_YAML(yaml_text VARCHAR)
RETURNS VARCHAR
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('pyyaml')
HANDLER = 'enhance_yaml'
AS '
import yaml
import re

ABBREVIATIONS = {
    ''id'': ''identifier'', ''qty'': ''quantity'', ''amt'': ''amount'', ''dt'': ''date'',
    ''ts'': ''timestamp'', ''num'': ''number'', ''desc'': ''description'', ''addr'': ''address'',
    ''msg'': ''message'', ''val'': ''value'', ''cnt'': ''count'', ''avg'': ''average'',
    ''max'': ''maximum'', ''min'': ''minimum'', ''pct'': ''percent'', ''cat'': ''category'',
    ''loc'': ''location'', ''lat'': ''latitude'', ''lon'': ''longitude'', ''lng'': ''longitude'',
    ''src'': ''source'', ''dst'': ''destination'', ''yr'': ''year'', ''mo'': ''month'',
    ''hr'': ''hour'', ''sec'': ''second'', ''temp'': ''temperature'', ''vol'': ''volume'',
    ''txn'': ''transaction'', ''acct'': ''account'', ''cust'': ''customer'', ''emp'': ''employee'',
    ''dept'': ''department'', ''org'': ''organization'', ''prod'': ''product'',
    ''inv'': ''inventory'', ''rev'': ''revenue'', ''mgr'': ''manager'', ''info'': ''information'',
    ''stat'': ''status'', ''cfg'': ''configuration'', ''env'': ''environment'',
    ''prc'': ''price'', ''idx'': ''index'',
}

DOMAIN_SYNONYMS = {
    ''close'': [''closing price'', ''close price'', ''closing value''],
    ''open'': [''opening price'', ''open price'', ''opening value''],
    ''high'': [''highest price'', ''high price'', ''peak price''],
    ''low'': [''lowest price'', ''low price'', ''minimum price''],
    ''volume'': [''trading volume'', ''trade volume'', ''vol''],
    ''timestamp'': [''time'', ''datetime'', ''recorded at''],
    ''date'': [''calendar date'', ''day''],
    ''price'': [''cost'', ''rate'', ''value''],
    ''amount'': [''total'', ''sum'', ''value''],
    ''name'': [''label'', ''title''],
    ''status'': [''state'', ''condition''],
    ''type'': [''kind'', ''category''],
    ''count'': [''total count'', ''number of''],
    ''revenue'': [''income'', ''earnings'', ''sales''],
    ''cost'': [''expense'', ''spend'', ''price''],
    ''quantity'': [''qty'', ''count'', ''number''],
    ''latitude'': [''lat'', ''geographic latitude''],
    ''longitude'': [''lon'', ''geographic longitude''],
    ''id'': [''identifier'', ''key'', ''unique id''],
    ''uuid'': [''unique identifier'', ''record id''],
    ''email'': [''email address'', ''e-mail''],
    ''phone'': [''phone number'', ''telephone''],
    ''address'': [''location'', ''street address''],
    ''city'': [''town'', ''municipality''],
    ''state'': [''province'', ''region''],
    ''country'': [''nation''],
    ''zip'': [''zipcode'', ''postal code''],
    ''age'': [''years old''],
    ''salary'': [''pay'', ''compensation'', ''wage''],
    ''score'': [''rating'', ''grade'', ''points''],
    ''description'': [''desc'', ''details'', ''summary''],
    ''category'': [''group'', ''class'', ''type''],
    ''region'': [''area'', ''zone'', ''territory''],
}

def name_to_words(name):
    words = re.split(r"[_\\s]+", name.lower().strip())
    return [w for w in words if w]

def generate_synonyms(name, existing_synonyms=None, description=None):
    existing = set(s.lower() for s in (existing_synonyms or []))
    existing.add(name.lower())
    words = name_to_words(name)
    synonyms = set()
    readable = " ".join(words)
    if readable.lower() not in existing:
        synonyms.add(readable)
    expanded = []
    has_abbrev = False
    for w in words:
        if w in ABBREVIATIONS:
            expanded.append(ABBREVIATIONS[w])
            has_abbrev = True
        else:
            expanded.append(w)
    if has_abbrev:
        exp_str = " ".join(expanded)
        if exp_str.lower() not in existing:
            synonyms.add(exp_str)
    if len(words) > 1:
        joined = "_".join(expanded)
        if joined.lower() not in existing:
            synonyms.add(joined)
    for w in words:
        if w in DOMAIN_SYNONYMS:
            for syn in DOMAIN_SYNONYMS[w]:
                if syn.lower() not in existing and syn.lower() != name.lower():
                    synonyms.add(syn)
    result = list(synonyms - existing)[:4]
    return result

def enhance_yaml(yaml_text):
    try:
        model = yaml.safe_load(yaml_text)
    except Exception:
        return yaml_text
    if not isinstance(model, dict):
        return yaml_text
    changes = []
    tables = model.get("tables", [])
    table_names = [t.get("name", "") for t in tables]
    if not model.get("description") and model.get("name"):
        model["description"] = f"{model[''name'']} data analysis"
        changes.append("added model description")
    for table in tables:
        tname = table.get("name", "")
        if not table.get("synonyms"):
            tsyns = generate_synonyms(tname)
            if tsyns:
                table["synonyms"] = tsyns
                changes.append(f"added table synonyms for {tname}")
        for col_type in ["facts", "dimensions", "time_dimensions"]:
            for col in table.get(col_type, []):
                cname = col.get("name", "")
                if not col.get("synonyms"):
                    csyns = generate_synonyms(cname, description=col.get("description"))
                    if csyns:
                        col["synonyms"] = csyns
                        changes.append(f"added synonyms for {cname}")
                if not col.get("description"):
                    dtype = col.get("data_type", "")
                    readable = " ".join(name_to_words(cname))
                    col["description"] = f"The {readable} column ({dtype})." if dtype else f"The {readable} column."
                    changes.append(f"added description for {cname}")
    if not model.get("custom_instructions"):
        model["custom_instructions"] = f"This semantic model covers {model.get(''name'', ''data'')} data from tables: {'', ''.join(table_names)}. Use the defined facts for numeric aggregations and dimensions for grouping and filtering. When users ask about trends, use time dimensions for temporal analysis."
        changes.append("added custom_instructions")
    result = yaml.dump(model, default_flow_style=False, sort_keys=False, allow_unicode=True)
    if changes:
        result += f"\\n_enhancement_metadata:\\n  changes_count: {len(changes)}\\n  changes:\\n"
        for c in changes:
            result += f"  - {c}\\n"
    return result
';

-- ============================================================================
-- 9. PREVIEW OPTIMIZATION PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE PREVIEW_OPTIMIZATION(sv_fqn VARCHAR)
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    current_yaml VARCHAR;
    enhanced_yaml VARCHAR;
    clean_yaml VARCHAR;
    current_score VARIANT;
    metadata VARCHAR;
    changes_count INT;
    current_pct FLOAT;
    current_grade VARCHAR;
    enhanced_comment_count INT;
    enhanced_synonym_count INT;
    enhanced_has_vqrs INT;
    enhanced_has_custom INT;
    enhanced_has_metrics INT;
    enhanced_has_filters INT;
    enhanced_has_facts INT;
    enhanced_has_dims INT;
    enhanced_has_rels INT;
    enhanced_table_count INT;
    doc_score FLOAT;
    syn_score FLOAT;
    struct_score FLOAT;
    rel_score FLOAT;
    adv_score FLOAT;
    comp_score FLOAT;
    proj_total FLOAT;
    projected_pct FLOAT;
    projected_grade VARCHAR;
BEGIN
    CALL SCORE_SEMANTIC_VIEW(:sv_fqn) INTO :current_score;
    current_pct := current_score:percentage::FLOAT;
    current_grade := current_score:letter_grade::VARCHAR;
    SELECT SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW(:sv_fqn) INTO current_yaml;
    SELECT ENHANCE_SEMANTIC_YAML(:current_yaml) INTO enhanced_yaml;

    LET meta_start INT := POSITION('_enhancement_metadata:' IN enhanced_yaml);
    IF (meta_start > 0) THEN
        metadata := SUBSTRING(enhanced_yaml, meta_start);
        clean_yaml := TRIM(SUBSTRING(enhanced_yaml, 1, meta_start - 1));
        LET cnt_start INT := POSITION('changes_count: ' IN metadata);
        IF (cnt_start > 0) THEN
            LET cnt_str VARCHAR := SUBSTRING(metadata, cnt_start + 16, 5);
            changes_count := TRY_TO_NUMBER(TRIM(cnt_str));
        ELSE
            changes_count := 0;
        END IF;
    ELSE
        clean_yaml := enhanced_yaml;
        changes_count := 0;
    END IF;

    enhanced_comment_count := (LENGTH(clean_yaml) - LENGTH(REPLACE(LOWER(clean_yaml), 'description:', ''))) / 12;
    enhanced_synonym_count := (LENGTH(clean_yaml) - LENGTH(REPLACE(LOWER(clean_yaml), 'synonyms:', ''))) / 9;
    enhanced_has_custom := CASE WHEN CONTAINS(LOWER(clean_yaml), 'custom_instructions:') THEN 1 ELSE 0 END;
    enhanced_has_facts := CASE WHEN CONTAINS(LOWER(clean_yaml), 'facts:') THEN 1 ELSE 0 END;
    enhanced_has_dims := CASE WHEN CONTAINS(LOWER(clean_yaml), 'dimensions:') THEN 1 ELSE 0 END;
    enhanced_has_rels := CASE WHEN CONTAINS(LOWER(clean_yaml), 'relationships:') THEN 1 ELSE 0 END;
    enhanced_has_vqrs := CASE WHEN CONTAINS(LOWER(clean_yaml), 'verified_queries:') THEN 1 ELSE 0 END;
    enhanced_has_metrics := CASE WHEN CONTAINS(LOWER(clean_yaml), 'metrics:') THEN 1 ELSE 0 END;
    enhanced_has_filters := CASE WHEN CONTAINS(LOWER(clean_yaml), 'filters:') THEN 1 ELSE 0 END;
    enhanced_table_count := (LENGTH(clean_yaml) - LENGTH(REPLACE(LOWER(clean_yaml), 'base_table:', ''))) / 10;
    IF (enhanced_table_count < 1) THEN enhanced_table_count := 1; END IF;

    doc_score := LEAST(25, enhanced_comment_count * 1.5);
    syn_score := LEAST(15, enhanced_synonym_count * 1.0);
    IF (enhanced_has_facts > 0 AND enhanced_has_dims > 0) THEN struct_score := 20;
    ELSEIF (enhanced_has_facts > 0 OR enhanced_has_dims > 0) THEN struct_score := 12;
    ELSE struct_score := 5; END IF;
    IF (enhanced_table_count <= 1) THEN rel_score := 15;
    ELSEIF (enhanced_has_rels > 0) THEN rel_score := 15;
    ELSE rel_score := 0; END IF;
    adv_score := 0;
    IF (enhanced_has_vqrs > 0) THEN adv_score := adv_score + 6; END IF;
    IF (enhanced_has_custom > 0) THEN adv_score := adv_score + 4; END IF;
    IF (enhanced_has_metrics > 0) THEN adv_score := adv_score + 3; END IF;
    IF (enhanced_has_filters > 0) THEN adv_score := adv_score + 2; END IF;
    IF (enhanced_table_count > 0 AND (enhanced_has_facts > 0 OR enhanced_has_dims > 0) AND enhanced_comment_count > 5) THEN comp_score := 10;
    ELSEIF (enhanced_table_count > 0 AND (enhanced_has_facts > 0 OR enhanced_has_dims > 0)) THEN comp_score := 7;
    ELSE comp_score := 4; END IF;

    proj_total := doc_score + syn_score + struct_score + rel_score + adv_score + comp_score;
    projected_pct := ROUND(proj_total, 1);
    IF (projected_pct >= 97) THEN projected_grade := 'A+';
    ELSEIF (projected_pct >= 93) THEN projected_grade := 'A';
    ELSEIF (projected_pct >= 90) THEN projected_grade := 'A-';
    ELSEIF (projected_pct >= 87) THEN projected_grade := 'B+';
    ELSEIF (projected_pct >= 83) THEN projected_grade := 'B';
    ELSEIF (projected_pct >= 80) THEN projected_grade := 'B-';
    ELSEIF (projected_pct >= 77) THEN projected_grade := 'C+';
    ELSEIF (projected_pct >= 73) THEN projected_grade := 'C';
    ELSEIF (projected_pct >= 70) THEN projected_grade := 'C-';
    ELSEIF (projected_pct >= 67) THEN projected_grade := 'D+';
    ELSEIF (projected_pct >= 63) THEN projected_grade := 'D';
    ELSEIF (projected_pct >= 60) THEN projected_grade := 'D-';
    ELSE projected_grade := 'F'; END IF;

    RETURN OBJECT_CONSTRUCT(
        'semantic_view', sv_fqn,
        'current_score', current_pct,
        'current_grade', current_grade,
        'projected_score', projected_pct,
        'projected_grade', projected_grade,
        'improvement', ROUND(projected_pct - current_pct, 1),
        'changes_count', changes_count,
        'projected_categories', OBJECT_CONSTRUCT(
            'documentation', doc_score, 'synonyms', syn_score,
            'structure', struct_score, 'relationships', rel_score,
            'advanced_features', adv_score, 'completeness', comp_score
        ),
        'enhanced_yaml', clean_yaml
    );
END;
$$;

-- ============================================================================
-- 10. APPLY OPTIMIZATION PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE APPLY_OPTIMIZATION(sv_fqn VARCHAR, dry_run BOOLEAN DEFAULT TRUE)
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    preview VARIANT;
    enhanced_yaml VARCHAR;
    backup_ddl VARCHAR;
    schema_parts ARRAY;
    target_schema VARCHAR;
    apply_cmd VARCHAR;
    verify_cmd VARCHAR;
    dd CHAR(2);
BEGIN
    dd := CHR(36) || CHR(36);
    CALL PREVIEW_OPTIMIZATION(:sv_fqn) INTO :preview;
    enhanced_yaml := preview:enhanced_yaml::VARCHAR;

    schema_parts := SPLIT(:sv_fqn, '.');
    IF (ARRAY_SIZE(schema_parts) != 3) THEN
        RETURN OBJECT_CONSTRUCT('status', 'ERROR', 'message', 'Invalid FQN. Use DATABASE.SCHEMA.VIEW format.');
    END IF;
    target_schema := schema_parts[0] || '.' || schema_parts[1];

    SELECT GET_DDL('SEMANTIC_VIEW', :sv_fqn) INTO backup_ddl;

    verify_cmd := 'SELECT SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML(''' || target_schema || ''', ' || dd || enhanced_yaml || dd || ', TRUE);';
    apply_cmd := 'SELECT SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML(''' || target_schema || ''', ' || dd || enhanced_yaml || dd || ', FALSE);';

    IF (dry_run) THEN
        RETURN OBJECT_CONSTRUCT(
            'status', 'PREVIEW',
            'message', 'Dry run complete. Review projected improvements. Set dry_run=FALSE to generate apply commands.',
            'semantic_view', sv_fqn,
            'before_score', preview:current_score,
            'before_grade', preview:current_grade,
            'projected_score', preview:projected_score,
            'projected_grade', preview:projected_grade,
            'improvement', preview:improvement,
            'changes_count', preview:changes_count
        );
    ELSE
        RETURN OBJECT_CONSTRUCT(
            'status', 'READY_TO_APPLY',
            'message', 'Run verify_command first, then apply_command to optimize. Keep backup_ddl to rollback.',
            'semantic_view', sv_fqn,
            'before_score', preview:current_score,
            'before_grade', preview:current_grade,
            'projected_score', preview:projected_score,
            'projected_grade', preview:projected_grade,
            'improvement', preview:improvement,
            'changes_count', preview:changes_count,
            'verify_command', verify_cmd,
            'apply_command', apply_cmd,
            'backup_ddl', backup_ddl
        );
    END IF;
END;
$$;

-- ============================================================================
-- 11. BATCH OPTIMIZATION PROCEDURE
-- ============================================================================
CREATE OR REPLACE PROCEDURE OPTIMIZE_SCHEMA(schema_fqn VARCHAR, min_score FLOAT DEFAULT 0, max_score FLOAT DEFAULT 100)
RETURNS VARIANT
LANGUAGE SQL
AS
$$
DECLARE
    db_name VARCHAR;
    schema_name VARCHAR;
    parts ARRAY;
    sv_name VARCHAR;
    sv_fqn VARCHAR;
    preview VARIANT;
    results ARRAY DEFAULT ARRAY_CONSTRUCT();
    total_count INT DEFAULT 0;
    optimizable_count INT DEFAULT 0;
    cur CURSOR FOR SELECT TABLE_NAME FROM IDENTIFIER(?) WHERE TABLE_TYPE = 'SEMANTIC VIEW';
BEGIN
    parts := SPLIT(:schema_fqn, '.');
    IF (ARRAY_SIZE(parts) != 2) THEN
        RETURN OBJECT_CONSTRUCT('status', 'ERROR', 'message', 'Invalid schema. Use DATABASE.SCHEMA format.');
    END IF;
    db_name := parts[0];
    schema_name := parts[1];

    LET info_schema VARCHAR := db_name || '.INFORMATION_SCHEMA.TABLES';
    OPEN cur USING (info_schema);

    FOR rec IN cur DO
        sv_name := rec.TABLE_NAME;
        sv_fqn := db_name || '.' || schema_name || '.' || sv_name;
        total_count := total_count + 1;

        BEGIN
            CALL PREVIEW_OPTIMIZATION(:sv_fqn) INTO :preview;
            LET curr_score FLOAT := preview:current_score::FLOAT;

            IF (curr_score >= :min_score AND curr_score <= :max_score) THEN
                optimizable_count := optimizable_count + 1;
                results := ARRAY_APPEND(results, OBJECT_CONSTRUCT(
                    'semantic_view', sv_fqn,
                    'current_score', preview:current_score,
                    'current_grade', preview:current_grade,
                    'projected_score', preview:projected_score,
                    'projected_grade', preview:projected_grade,
                    'improvement', preview:improvement,
                    'changes_count', preview:changes_count
                ));
            END IF;
        EXCEPTION WHEN OTHER THEN
            results := ARRAY_APPEND(results, OBJECT_CONSTRUCT(
                'semantic_view', sv_fqn,
                'status', 'ERROR',
                'message', SQLERRM
            ));
        END;
    END FOR;

    RETURN OBJECT_CONSTRUCT(
        'status', 'SUCCESS',
        'schema', schema_fqn,
        'total_views', total_count,
        'views_in_range', optimizable_count,
        'filter', OBJECT_CONSTRUCT('min_score', min_score, 'max_score', max_score),
        'results', results
    );
END;
$$;

-- ============================================================================
-- INSTALLATION COMPLETE
-- ============================================================================
-- Available procedures:
--   CALL SCORE_SEMANTIC_VIEW('DB.SCHEMA.VIEW');      -- Detailed scoring
--   CALL VALIDATE_SEMANTIC_VIEW('DB.SCHEMA.VIEW');   -- Validation with issues
--   CALL GENERATE_QUALITY_REPORT('DB.SCHEMA.VIEW');  -- Formatted report
--   CALL GET_REMEDIATION('DB.SCHEMA.VIEW');          -- Fix suggestions
--   CALL TEST_SEMANTIC_SCORER();                      -- Run unit tests
--   CALL PREVIEW_OPTIMIZATION('DB.SCHEMA.VIEW');     -- Preview optimization
--   CALL APPLY_OPTIMIZATION('DB.SCHEMA.VIEW', TRUE); -- Generate apply commands
--   CALL OPTIMIZE_SCHEMA('DB.SCHEMA');               -- Batch optimization
--
-- Available functions (for batch scoring):
--   SELECT GET_SV_SCORE('DB.SCHEMA.VIEW');           -- Fast scoring UDF
--   SELECT GET_LETTER_GRADE(85.5);                   -- Convert % to grade
--   SELECT ENHANCE_SEMANTIC_YAML(yaml_text);         -- Enhance YAML
--
-- Optimization workflow:
--   1. CALL PREVIEW_OPTIMIZATION('DB.SCHEMA.VIEW');   -- See projected improvement
--   2. CALL APPLY_OPTIMIZATION('DB.SCHEMA.VIEW', FALSE); -- Get apply commands
--   3. Copy and run the verify_command, then apply_command from the output
-- ============================================================================

SELECT 'Installation complete! Run CALL TEST_SEMANTIC_SCORER() to verify.' AS status;
