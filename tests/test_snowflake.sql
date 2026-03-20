-- ============================================================================
-- SEMANTIC LAYER QUALITY SCORER - VALIDATION TEST SUITE
-- ============================================================================
-- Comprehensive tests for all Snowflake procedures and UDFs.
-- Run against a schema that has SCORE_SEMANTIC_VIEW etc. already installed.
-- Requires DEMO.DEMO.SV_AQ to exist as the reference semantic view.
-- ============================================================================

-- ============================================================================
-- MASTER TEST RUNNER
-- ============================================================================
CREATE OR REPLACE PROCEDURE DEMO.DEMO.RUN_ALL_TESTS()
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
    suite_tests ARRAY;
BEGIN
    -- Suite 1: Scoring tests
    CALL DEMO.DEMO.TEST_SCORING() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'scoring', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    -- Suite 2: Validation tests
    CALL DEMO.DEMO.TEST_VALIDATION() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'validation', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    -- Suite 3: Report tests
    CALL DEMO.DEMO.TEST_REPORT() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'report', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    -- Suite 4: Remediation tests
    CALL DEMO.DEMO.TEST_REMEDIATION() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'remediation', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    -- Suite 5: UDF tests
    CALL DEMO.DEMO.TEST_UDFS() INTO :suite_result;
    suite_passed := suite_result:passed::INT;
    suite_failed := suite_result:failed::INT;
    total_passed := total_passed + suite_passed;
    total_failed := total_failed + suite_failed;
    all_results := ARRAY_APPEND(all_results, OBJECT_CONSTRUCT('suite', 'udfs', 'passed', suite_passed, 'failed', suite_failed, 'results', suite_result:results));

    -- Suite 6: Optimization tests
    CALL DEMO.DEMO.TEST_OPTIMIZATION() INTO :suite_result;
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

-- ============================================================================
-- SUITE 1: SCORING PROCEDURE TESTS
-- ============================================================================
CREATE OR REPLACE PROCEDURE DEMO.DEMO.TEST_SCORING()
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
    -- T1: Returns valid JSON with all expected keys
    tn := 'score_has_required_keys';
    BEGIN
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:percentage IS NOT NULL AND r:letter_grade IS NOT NULL AND r:total_score IS NOT NULL AND r:max_score IS NOT NULL AND r:categories IS NOT NULL AND r:summary IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'All required keys present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing required keys'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T2: Score between 0 and 100
    tn := 'score_in_range';
    BEGIN
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:percentage >= 0 AND r:percentage <= 100) THEN
            tp_flag := TRUE; msg := 'Score ' || r:percentage || ' in [0,100]'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Score out of range: ' || r:percentage; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T3: Letter grade is valid value
    tn := 'valid_letter_grade';
    BEGIN
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:letter_grade IN ('A+','A','A-','B+','B','B-','C+','C','C-','D+','D','D-','F')) THEN
            tp_flag := TRUE; msg := 'Grade ' || r:letter_grade || ' is valid'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid grade: ' || r:letter_grade; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T4: All 6 categories present
    tn := 'all_categories_present';
    BEGIN
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:categories:documentation IS NOT NULL AND r:categories:synonyms IS NOT NULL AND r:categories:structure IS NOT NULL AND r:categories:relationships IS NOT NULL AND r:categories:advanced_features IS NOT NULL AND r:categories:completeness IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'All 6 categories present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing categories'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T5: Category scores sum to total
    tn := 'category_sum_equals_total';
    BEGIN
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        LET cat_sum FLOAT := r:categories:documentation:score::FLOAT + r:categories:synonyms:score::FLOAT + r:categories:structure:score::FLOAT + r:categories:relationships:score::FLOAT + r:categories:advanced_features:score::FLOAT + r:categories:completeness:score::FLOAT;
        IF (ABS(cat_sum - r:total_score::FLOAT) < 0.2) THEN
            tp_flag := TRUE; msg := 'Sum ' || cat_sum || ' matches total ' || r:total_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Sum ' || cat_sum || ' != total ' || r:total_score; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T6: No individual category exceeds its max
    tn := 'no_category_exceeds_max';
    BEGIN
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:categories:documentation:score <= 25 AND r:categories:synonyms:score <= 15 AND r:categories:structure:score <= 20 AND r:categories:relationships:score <= 15 AND r:categories:advanced_features:score <= 15 AND r:categories:completeness:score <= 10) THEN
            tp_flag := TRUE; msg := 'All categories within max'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Category exceeded max'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T7: Summary has required fields
    tn := 'summary_fields_present';
    BEGIN
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:summary:tables IS NOT NULL AND r:summary:comments IS NOT NULL AND r:summary:synonyms IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Summary has required fields'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Summary missing fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T8: Invalid FQN throws error
    tn := 'invalid_fqn_errors';
    BEGIN
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('NONEXISTENT.DB.VIEW') INTO :r;
        tp_flag := FALSE; msg := 'Should have thrown error'; tf := tf + 1;
    EXCEPTION WHEN OTHER THEN
        tp_flag := TRUE; msg := 'Correctly errored on bad FQN'; tp := tp + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T9: Deterministic - same view returns same score
    tn := 'deterministic_scoring';
    BEGIN
        LET r1 VARIANT;
        LET r2 VARIANT;
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r1;
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r2;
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

-- ============================================================================
-- SUITE 6: OPTIMIZATION PROCEDURE TESTS
-- ============================================================================
CREATE OR REPLACE PROCEDURE DEMO.DEMO.TEST_OPTIMIZATION()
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
    -- T1: ENHANCE_SEMANTIC_YAML returns valid YAML string
    tn := 'enhance_yaml_returns_string';
    BEGIN
        LET yaml_in VARCHAR;
        LET yaml_out VARCHAR;
        SELECT SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW('DEMO.DEMO.FINANCIAL') INTO yaml_in;
        SELECT DEMO.DEMO.ENHANCE_SEMANTIC_YAML(:yaml_in) INTO yaml_out;
        IF (LENGTH(yaml_out) > LENGTH(yaml_in)) THEN
            tp_flag := TRUE; msg := 'Enhanced YAML is longer (' || LENGTH(yaml_out) || ' > ' || LENGTH(yaml_in) || ')'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Enhanced YAML not larger'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T2: ENHANCE_SEMANTIC_YAML adds synonyms
    tn := 'enhance_adds_synonyms';
    BEGIN
        LET yaml_in VARCHAR;
        LET yaml_out VARCHAR;
        SELECT SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW('DEMO.DEMO.FINANCIAL') INTO yaml_in;
        SELECT DEMO.DEMO.ENHANCE_SEMANTIC_YAML(:yaml_in) INTO yaml_out;
        IF (CONTAINS(LOWER(yaml_out), 'synonyms:')) THEN
            tp_flag := TRUE; msg := 'Synonyms added to YAML'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'No synonyms in output'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T3: ENHANCE_SEMANTIC_YAML adds custom_instructions
    tn := 'enhance_adds_custom_instructions';
    BEGIN
        LET yaml_in VARCHAR;
        LET yaml_out VARCHAR;
        SELECT SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW('DEMO.DEMO.FINANCIAL') INTO yaml_in;
        SELECT DEMO.DEMO.ENHANCE_SEMANTIC_YAML(:yaml_in) INTO yaml_out;
        IF (CONTAINS(LOWER(yaml_out), 'custom_instructions:')) THEN
            tp_flag := TRUE; msg := 'Custom instructions added'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'No custom_instructions'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T4: PREVIEW_OPTIMIZATION returns required fields
    tn := 'preview_has_required_fields';
    BEGIN
        CALL DEMO.DEMO.PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:current_score IS NOT NULL AND r:projected_score IS NOT NULL AND r:improvement IS NOT NULL AND r:current_grade IS NOT NULL AND r:projected_grade IS NOT NULL AND r:enhanced_yaml IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'All preview fields present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing preview fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T5: PREVIEW_OPTIMIZATION projected >= current
    tn := 'preview_projected_gte_current';
    BEGIN
        CALL DEMO.DEMO.PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:projected_score >= r:current_score) THEN
            tp_flag := TRUE; msg := 'Projected ' || r:projected_score || ' >= current ' || r:current_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Projected < current'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T6: APPLY_OPTIMIZATION dry_run returns PREVIEW status
    tn := 'apply_dry_run_returns_preview';
    BEGIN
        CALL DEMO.DEMO.APPLY_OPTIMIZATION('DEMO.DEMO.FINANCIAL', TRUE) INTO :r;
        IF (r:status = 'PREVIEW') THEN
            tp_flag := TRUE; msg := 'Dry run returns PREVIEW'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Status: ' || r:status; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T7: APPLY_OPTIMIZATION non-dry returns READY_TO_APPLY with commands
    tn := 'apply_returns_commands';
    BEGIN
        CALL DEMO.DEMO.APPLY_OPTIMIZATION('DEMO.DEMO.FINANCIAL', FALSE) INTO :r;
        IF (r:status = 'READY_TO_APPLY' AND r:apply_command IS NOT NULL AND r:verify_command IS NOT NULL AND r:backup_ddl IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'READY_TO_APPLY with commands and backup'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing commands or status wrong: ' || r:status; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T8: APPLY_OPTIMIZATION apply_command contains SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML
    tn := 'apply_command_valid_sql';
    BEGIN
        CALL DEMO.DEMO.APPLY_OPTIMIZATION('DEMO.DEMO.FINANCIAL', FALSE) INTO :r;
        IF (CONTAINS(r:apply_command::VARCHAR, 'SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML')) THEN
            tp_flag := TRUE; msg := 'Apply command contains correct function'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid apply command'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T9: APPLY_OPTIMIZATION invalid FQN returns ERROR
    tn := 'apply_invalid_fqn_errors';
    BEGIN
        CALL DEMO.DEMO.APPLY_OPTIMIZATION('BADVIEW', TRUE) INTO :r;
        IF (r:status = 'ERROR') THEN
            tp_flag := TRUE; msg := 'Correctly returned ERROR for bad FQN'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Should have returned ERROR'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN
        tp_flag := TRUE; msg := 'Correctly errored on bad FQN'; tp := tp + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T10: PREVIEW deterministic - same view returns same projected score
    tn := 'preview_deterministic';
    BEGIN
        LET r1 VARIANT;
        LET r2 VARIANT;
        CALL DEMO.DEMO.PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL') INTO :r1;
        CALL DEMO.DEMO.PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL') INTO :r2;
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

-- ============================================================================
-- SUITE 2: VALIDATION PROCEDURE TESTS
-- ============================================================================
CREATE OR REPLACE PROCEDURE DEMO.DEMO.TEST_VALIDATION()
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
    -- T1: Returns is_valid boolean
    tn := 'validation_returns_is_valid';
    BEGIN
        CALL DEMO.DEMO.VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:is_valid IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'is_valid = ' || r:is_valid; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing is_valid'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T2: Issue counts are non-negative
    tn := 'issue_counts_non_negative';
    BEGIN
        CALL DEMO.DEMO.VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:issue_count >= 0 AND r:warning_count >= 0 AND r:info_count >= 0) THEN
            tp_flag := TRUE; msg := 'All counts >= 0'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Negative count found'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T3: Issues/warnings/recommendations are arrays
    tn := 'result_arrays_valid';
    BEGIN
        CALL DEMO.DEMO.VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (ARRAY_SIZE(r:issues) >= 0 AND ARRAY_SIZE(r:warnings) >= 0 AND ARRAY_SIZE(r:recommendations) >= 0) THEN
            tp_flag := TRUE; msg := 'All result arrays present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid arrays'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T4: Summary section present and populated
    tn := 'validation_summary_present';
    BEGIN
        CALL DEMO.DEMO.VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :r;
        IF (r:summary:tables IS NOT NULL AND r:summary:has_facts IS NOT NULL AND r:summary:has_dimensions IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Summary fields present'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Summary incomplete'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T5: Multi-table view without relationships is invalid
    tn := 'multi_table_no_rels_invalid';
    BEGIN
        CALL DEMO.DEMO.VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.AIRQUALITY') INTO :r;
        IF (r:is_valid::BOOLEAN = FALSE AND r:issue_count > 0) THEN
            tp_flag := TRUE; msg := 'Correctly flagged invalid (multi-table, no rels)'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Should be invalid: is_valid=' || r:is_valid || ' issues=' || r:issue_count; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T6: Each issue has severity and code
    tn := 'issues_have_severity_and_code';
    BEGIN
        CALL DEMO.DEMO.VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.AIRQUALITY') INTO :r;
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

-- ============================================================================
-- SUITE 3: REPORT GENERATION TESTS
-- ============================================================================
CREATE OR REPLACE PROCEDURE DEMO.DEMO.TEST_REPORT()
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
    -- T1: Report returns non-empty string
    tn := 'report_not_empty';
    BEGIN
        CALL DEMO.DEMO.GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ') INTO :r;
        IF (LENGTH(r) > 100) THEN
            tp_flag := TRUE; msg := 'Report length: ' || LENGTH(r); tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Report too short: ' || LENGTH(r); tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T2: Report contains score
    tn := 'report_contains_score';
    BEGIN
        CALL DEMO.DEMO.GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ') INTO :r;
        IF (CONTAINS(r, 'OVERALL SCORE') AND CONTAINS(r, 'Grade:')) THEN
            tp_flag := TRUE; msg := 'Report has score and grade'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing score/grade in report'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T3: Report contains all category names
    tn := 'report_has_categories';
    BEGIN
        CALL DEMO.DEMO.GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ') INTO :r;
        IF (CONTAINS(r, 'Documentation') AND CONTAINS(r, 'Synonyms') AND CONTAINS(r, 'Structure') AND CONTAINS(r, 'Relationships') AND CONTAINS(r, 'Advanced Features') AND CONTAINS(r, 'Completeness')) THEN
            tp_flag := TRUE; msg := 'All categories in report'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing categories in report'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T4: Report contains validation section
    tn := 'report_has_validation';
    BEGIN
        CALL DEMO.DEMO.GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ') INTO :r;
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

-- ============================================================================
-- SUITE 4: REMEDIATION PROCEDURE TESTS
-- ============================================================================
CREATE OR REPLACE PROCEDURE DEMO.DEMO.TEST_REMEDIATION()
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
    -- T1: Returns current and potential scores
    tn := 'remediation_has_scores';
    BEGIN
        CALL DEMO.DEMO.GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:current_score IS NOT NULL AND r:potential_score IS NOT NULL AND r:current_grade IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Has current=' || r:current_score || ' potential=' || r:potential_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Missing score fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T2: Potential score >= current score
    tn := 'potential_gte_current';
    BEGIN
        CALL DEMO.DEMO.GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:potential_score >= r:current_score) THEN
            tp_flag := TRUE; msg := r:potential_score || ' >= ' || r:current_score; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := r:potential_score || ' < ' || r:current_score; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T3: Each step has required fields
    tn := 'remediation_steps_complete';
    BEGIN
        CALL DEMO.DEMO.GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        LET step VARIANT := r:remediation_steps[0];
        IF (step:category IS NOT NULL AND step:priority IS NOT NULL AND step:action IS NOT NULL AND step:sql_template IS NOT NULL AND step:impact IS NOT NULL) THEN
            tp_flag := TRUE; msg := 'Step has all fields'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Step missing fields'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T4: Low-scoring view has remediation steps
    tn := 'low_score_has_steps';
    BEGIN
        CALL DEMO.DEMO.GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
        IF (r:remediation_count > 0) THEN
            tp_flag := TRUE; msg := r:remediation_count || ' steps for low-scoring view'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'No steps for low-scoring view'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T5: Priority values are valid
    tn := 'valid_priority_values';
    BEGIN
        CALL DEMO.DEMO.GET_REMEDIATION('DEMO.DEMO.FINANCIAL') INTO :r;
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

-- ============================================================================
-- SUITE 5: UDF TESTS
-- ============================================================================
CREATE OR REPLACE PROCEDURE DEMO.DEMO.TEST_UDFS()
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
    -- T1: GET_LETTER_GRADE boundary tests
    tn := 'letter_grade_boundaries';
    BEGIN
        IF (DEMO.DEMO.GET_LETTER_GRADE(100) = 'A+' AND DEMO.DEMO.GET_LETTER_GRADE(97) = 'A+' AND DEMO.DEMO.GET_LETTER_GRADE(96) = 'A' AND DEMO.DEMO.GET_LETTER_GRADE(59) = 'F' AND DEMO.DEMO.GET_LETTER_GRADE(0) = 'F') THEN
            tp_flag := TRUE; msg := 'All boundary grades correct'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Grade boundary mismatch'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T2: GET_LETTER_GRADE all tiers
    tn := 'letter_grade_all_tiers';
    BEGIN
        IF (DEMO.DEMO.GET_LETTER_GRADE(90) = 'A-' AND DEMO.DEMO.GET_LETTER_GRADE(87) = 'B+' AND DEMO.DEMO.GET_LETTER_GRADE(83) = 'B' AND DEMO.DEMO.GET_LETTER_GRADE(80) = 'B-' AND DEMO.DEMO.GET_LETTER_GRADE(77) = 'C+' AND DEMO.DEMO.GET_LETTER_GRADE(73) = 'C' AND DEMO.DEMO.GET_LETTER_GRADE(70) = 'C-' AND DEMO.DEMO.GET_LETTER_GRADE(67) = 'D+' AND DEMO.DEMO.GET_LETTER_GRADE(63) = 'D' AND DEMO.DEMO.GET_LETTER_GRADE(60) = 'D-') THEN
            tp_flag := TRUE; msg := 'All grade tiers correct'; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Some tiers wrong'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T3: GET_SV_SCORE returns object with percentage
    tn := 'udf_score_has_percentage';
    BEGIN
        LET s OBJECT;
        SELECT DEMO.DEMO.GET_SV_SCORE('DEMO.DEMO.SV_AQ') INTO :s;
        IF (s:percentage IS NOT NULL AND s:percentage >= 0 AND s:percentage <= 100) THEN
            tp_flag := TRUE; msg := 'UDF score: ' || s:percentage; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'Invalid UDF score'; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    -- T4: UDF and procedure give same score
    tn := 'udf_matches_procedure';
    BEGIN
        LET udf_score FLOAT;
        LET proc_result VARIANT;
        SELECT DEMO.DEMO.GET_SV_SCORE('DEMO.DEMO.SV_AQ'):percentage::FLOAT INTO :udf_score;
        CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ') INTO :proc_result;
        IF (ABS(udf_score - proc_result:percentage::FLOAT) < 5) THEN
            tp_flag := TRUE; msg := 'UDF=' || udf_score || ' ~= Proc=' || proc_result:percentage; tp := tp + 1;
        ELSE tp_flag := FALSE; msg := 'UDF=' || udf_score || ' != Proc=' || proc_result:percentage; tf := tf + 1;
        END IF;
    EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
    END;
    res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));

    RETURN OBJECT_CONSTRUCT('passed', tp, 'failed', tf, 'results', res);
END;
$$
