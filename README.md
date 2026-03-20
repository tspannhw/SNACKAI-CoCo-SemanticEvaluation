# Semantic Layer Quality Scorer for Snowflake

A comprehensive toolkit for measuring, validating, and improving the quality of Snowflake Semantic Views. Provides a percentage score (0-100) and letter grade (A+ through F) across six quality dimensions.

## Table of Contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Installation](#installation)
- [Quick Start](#quick-start)
- [Scoring Methodology](#scoring-methodology)
- [Procedures Reference](#procedures-reference)
- [UDF Reference](#udf-reference)
- [Python CLI](#python-cli)
- [Testing](#testing)
- [Sample Results](#sample-results)
- [Best Practices Guide](#best-practices-guide)
- [Troubleshooting](#troubleshooting)
- [Project Structure](#project-structure)
- [Contributing](#contributing)
- [License](#license)

---

## Overview

Snowflake Semantic Views power Cortex Analyst's natural-language-to-SQL pipeline. A well-structured semantic view produces accurate SQL; a poorly structured one causes query failures and wrong results.

This toolkit automates quality measurement so you can:

1. **Score** any semantic view on a 0-100 scale with a letter grade
2. **Validate** for critical structural issues that cause runtime failures
3. **Generate** formatted quality reports for stakeholders
4. **Remediate** with prioritized, actionable fix steps and SQL templates
5. **Optimize** views automatically by adding synonyms, descriptions, and custom instructions
6. **Batch score** all views in a schema for portfolio-level visibility

---

## Architecture

```
┌─────────────────────────────────────────────────┐
│              User / CI Pipeline                  │
├────────┬──────────┬──────────┬──────────────────┤
│  CALL  │  SELECT  │  python3 │  CALL            │
│ SCORE  │ GET_SV   │  scorer  │ RUN_ALL_TESTS()  │
│ _SV()  │ _SCORE() │  .py     │                  │
├────────┴──────────┴──────────┴──────────────────┤
│         Snowflake SQL Procedures                 │
│  ┌───────────────────────────────────────────┐  │
│  │ SCORE_SEMANTIC_VIEW    - Core scoring      │  │
│  │ VALIDATE_SEMANTIC_VIEW - Issue detection   │  │
│  │ GENERATE_QUALITY_REPORT - Formatted output │  │
│  │ GET_REMEDIATION        - Fix suggestions   │  │
│  │ SCORE_ALL_IN_SCHEMA    - Batch scoring     │  │
│  │ TEST_SEMANTIC_SCORER   - Quick self-test   │  │
│  │ PREVIEW_OPTIMIZATION   - Preview enhance   │  │
│  │ APPLY_OPTIMIZATION     - Generate apply SQL │  │
│  │ OPTIMIZE_SCHEMA        - Batch optimization │  │
│  └───────────────────────────────────────────┘  │
│         Snowflake SQL UDFs / Python UDFs         │
│  ┌───────────────────────────────────────────┐  │
│  │ GET_SV_SCORE      - Inline scoring UDF     │  │
│  │ GET_LETTER_GRADE  - % to letter grade      │  │
│  │ ENHANCE_SEMANTIC_YAML - YAML enhancer (Py) │  │
│  └───────────────────────────────────────────┘  │
│         GET_DDL('SEMANTIC_VIEW', fqn)            │
└─────────────────────────────────────────────────┘
```

All scoring logic parses the DDL output of `GET_DDL('SEMANTIC_VIEW', ...)` using string functions. No external dependencies or network calls required.

---

## Installation

### Snowflake (Recommended)

Run the complete installation script in any Snowflake worksheet:

```sql
-- Execute the entire install script
-- Edit line 8 to change the target schema from DEMO.DEMO
@install_semantic_scorer.sql
```

Or copy-paste into a Snowflake worksheet and run. The script creates:
- 6 stored procedures
- 2 SQL UDFs

To install the test suite:
```sql
-- After the main install, run the test file
@tests/test_snowflake.sql
```

### Python CLI (Optional)

Requires `snowflake-connector-python` and `pyyaml`:

```bash
pip install snowflake-connector-python pyyaml
```

---

## Quick Start

```sql
-- 1. Score a single view
CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.MY_VIEW');

-- 2. Get a formatted report
CALL DEMO.DEMO.GENERATE_QUALITY_REPORT('DEMO.DEMO.MY_VIEW');

-- 3. Find out what to fix
CALL DEMO.DEMO.GET_REMEDIATION('DEMO.DEMO.MY_VIEW');

-- 4. Validate structural integrity
CALL DEMO.DEMO.VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.MY_VIEW');

-- 5. Run built-in self-tests
CALL DEMO.DEMO.TEST_SEMANTIC_SCORER();
```

---

## Optimization

The optimization feature automatically enhances semantic views by adding missing synonyms, descriptions, and custom instructions based on quality score deficiencies.

### Workflow

```sql
-- 1. Preview what optimization would do (no changes made)
CALL DEMO.DEMO.PREVIEW_OPTIMIZATION('DEMO.DEMO.MY_VIEW');

-- 2. Generate apply commands (still no changes - returns SQL to run)
CALL DEMO.DEMO.APPLY_OPTIMIZATION('DEMO.DEMO.MY_VIEW', FALSE);

-- 3. Copy and run the verify_command from the output to validate
-- 4. Copy and run the apply_command from the output to apply changes
-- 5. Re-score to confirm improvement
CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.MY_VIEW');
```

### What Gets Enhanced

| Enhancement | Description |
|-------------|-------------|
| **Column Synonyms** | Up to 4 synonyms per column using abbreviation expansion and domain-specific mappings |
| **Table Synonyms** | Readable name variants for table identifiers |
| **Descriptions** | Auto-generated description placeholders for undocumented columns |
| **Custom Instructions** | Template instructions for SQL generation guidance |

### Batch Optimization

```sql
-- Preview optimization for all views scoring below 70%
CALL DEMO.DEMO.OPTIMIZE_SCHEMA('DEMO.DEMO', 0, 70);
```

### Safety Features

- **No automatic changes**: `APPLY_OPTIMIZATION` returns SQL commands for you to review and execute manually
- **Backup DDL**: Every apply result includes the original DDL for rollback
- **Verify before apply**: Separate verify and apply commands let you validate before committing
- **Idempotent**: Running optimization on already-optimized views produces no changes

### Important Limitation

`SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML` cannot be called from within stored procedures due to Snowflake's side-effect restrictions. The `APPLY_OPTIMIZATION` procedure generates the SQL commands, but you must execute them directly in a worksheet.

---

## Scoring Methodology

### Categories (100 Points Total)

| Category | Points | Weight | What It Measures |
|----------|--------|--------|------------------|
| **Documentation** | 25 | 25% | `comment=` annotations on tables and columns |
| **Structure** | 20 | 20% | Both `facts` and `dimensions` sections defined |
| **Synonyms** | 15 | 15% | `synonyms=()` for natural language matching |
| **Relationships** | 15 | 15% | Join definitions between tables (multi-table views) |
| **Advanced Features** | 15 | 15% | VQRs (6), custom instructions (4), metrics (3), filters (2) |
| **Completeness** | 10 | 10% | Overall model with tables, columns, 5+ comments |

### Letter Grade Scale

| Grade | Range | Interpretation |
|-------|-------|----------------|
| A+ | 97-100 | Exceptional - production ready, fully optimized |
| A | 93-96 | Excellent - minor improvements possible |
| A- | 90-92 | Very good - a few missing elements |
| B+ | 87-89 | Good - some gaps in coverage |
| B | 83-86 | Above average - several areas need attention |
| B- | 80-82 | Acceptable for production with caveats |
| C+ | 77-79 | Fair - noticeable quality gaps |
| C | 73-76 | Below average - needs significant work |
| C- | 70-72 | Poor - multiple critical areas lacking |
| D+/D/D- | 60-69 | Deficient - major rework needed |
| F | 0-59 | Failing - likely causes runtime issues |

### How Scoring Works

Each procedure calls `GET_DDL('SEMANTIC_VIEW', fqn)` and parses the returned DDL text using `CONTAINS()` and string-length difference counting. This avoids YAML parsing overhead and works entirely within Snowflake SQL.

**Documentation scoring**: `LEAST(25, comment_count * 1.5)` - each `comment=` occurrence earns 1.5 points, capped at 25.

**Synonym scoring**: `LEAST(15, synonym_count * 1.0)` - each `synonyms=` occurrence earns 1 point, capped at 15.

**Structure scoring**: Full marks (20) if both `facts` and `dimensions` are present; 12 if only one; 5 if neither.

**Relationship scoring**: Full marks (15) if single-table (no joins needed) or if `relationships` section exists for multi-table views; 0 otherwise.

**Advanced features scoring**: Additive - verified_queries (+6), custom_instructions (+4), metrics (+3), filters (+2).

**Completeness scoring**: 10 if tables + columns + 5+ comments; 7 if tables + columns; 4 if tables only.

---

## Procedures Reference

### SCORE_SEMANTIC_VIEW(fqn VARCHAR) → VARIANT

Core scoring procedure. Returns JSON with score, grade, and category breakdown.

```sql
CALL DEMO.DEMO.SCORE_SEMANTIC_VIEW('DEMO.DEMO.SV_AQ');
```

**Output schema:**
```json
{
  "semantic_view": "DEMO.DEMO.SV_AQ",
  "total_score": 94,
  "max_score": 100,
  "percentage": 94,
  "letter_grade": "A",
  "categories": {
    "documentation":     { "score": 25, "max": 25 },
    "synonyms":          { "score": 15, "max": 15 },
    "structure":         { "score": 20, "max": 20 },
    "relationships":     { "score": 15, "max": 15 },
    "advanced_features": { "score": 9,  "max": 15 },
    "completeness":      { "score": 10, "max": 10 }
  },
  "summary": {
    "tables": 1,
    "comments": 26,
    "synonyms": 25,
    "has_relationships": false,
    "has_vqrs": true,
    "has_custom_instructions": false,
    "has_metrics": true
  }
}
```

### VALIDATE_SEMANTIC_VIEW(fqn VARCHAR) → VARIANT

Identifies structural issues that cause runtime failures or degrade Cortex Analyst accuracy.

```sql
CALL DEMO.DEMO.VALIDATE_SEMANTIC_VIEW('DEMO.DEMO.AIRQUALITY');
```

**Issue severity levels:**

| Severity | Meaning | Sets `is_valid` to FALSE? |
|----------|---------|---------------------------|
| CRITICAL | Will cause query failures | Yes |
| WARNING | Should be addressed | No |
| INFO | Recommendations | No |

**Checked conditions:**

| Code | Severity | Trigger |
|------|----------|---------|
| `NO_COLUMNS` | CRITICAL | No facts or dimensions defined |
| `MISSING_RELATIONSHIPS` | CRITICAL | Multi-table view without relationships |
| `LOW_DOCUMENTATION` | WARNING | Fewer than 3 comments |
| `NO_SYNONYMS` | WARNING | No synonyms defined |
| `NO_VQRS` | WARNING | No verified query references |
| `NO_INSTRUCTIONS` | INFO | No custom_instructions |
| `NO_METRICS` | INFO | No computed metrics (when facts exist) |
| `NO_FILTERS` | INFO | No named filters |

### GENERATE_QUALITY_REPORT(fqn VARCHAR) → VARCHAR

Returns a formatted ASCII report suitable for display or sharing.

```sql
CALL DEMO.DEMO.GENERATE_QUALITY_REPORT('DEMO.DEMO.SV_AQ');
```

### GET_REMEDIATION(fqn VARCHAR) → VARIANT

Returns prioritized remediation steps with SQL templates and estimated impact.

```sql
CALL DEMO.DEMO.GET_REMEDIATION('DEMO.DEMO.FINANCIAL');
```

**Output includes:**
- `current_score` / `current_grade` - where you are now
- `potential_score` - projected score after all remediations
- `remediation_steps[]` - prioritized actions with SQL templates

### SCORE_ALL_IN_SCHEMA(db VARCHAR, schema VARCHAR) → TABLE

Batch-scores all semantic views in a schema. Returns a result set sorted by score.

```sql
CALL DEMO.DEMO.SCORE_ALL_IN_SCHEMA('DEMO', 'DEMO');
```

> **Note:** This iterates with procedure calls per view. For large schemas, use the `GET_SV_SCORE` UDF approach instead.

### TEST_SEMANTIC_SCORER() → VARIANT

Quick built-in self-test. Validates the scoring system works correctly.

```sql
CALL DEMO.DEMO.TEST_SEMANTIC_SCORER();
```

### PREVIEW_OPTIMIZATION(fqn VARCHAR) → VARIANT

Reads the semantic view YAML, enhances it, and returns before/after scores with the enhanced YAML.

```sql
CALL DEMO.DEMO.PREVIEW_OPTIMIZATION('DEMO.DEMO.FINANCIAL');
```

**Output includes:** `current_score`, `projected_score`, `improvement`, `changes_count`, `enhanced_yaml`

### APPLY_OPTIMIZATION(fqn VARCHAR, dry_run BOOLEAN) → VARIANT

Generates ready-to-execute SQL commands for applying the optimization.

```sql
-- Preview mode (default)
CALL DEMO.DEMO.APPLY_OPTIMIZATION('DEMO.DEMO.FINANCIAL', TRUE);

-- Generate apply commands
CALL DEMO.DEMO.APPLY_OPTIMIZATION('DEMO.DEMO.FINANCIAL', FALSE);
```

**Output includes:** `verify_command`, `apply_command`, `backup_ddl`

### OPTIMIZE_SCHEMA(schema VARCHAR, min FLOAT, max FLOAT) → VARIANT

Batch previews optimization for all semantic views in a schema, filtered by score range.

```sql
CALL DEMO.DEMO.OPTIMIZE_SCHEMA('DEMO.DEMO', 0, 70);
```

---

## UDF Reference

### GET_SV_SCORE(fqn VARCHAR) → OBJECT

Inline scoring UDF. Faster than the procedure for batch queries since it runs as a single SQL expression.

```sql
SELECT
    DEMO.DEMO.GET_SV_SCORE('DEMO.DEMO.SV_AQ'):percentage::FLOAT AS score,
    DEMO.DEMO.GET_LETTER_GRADE(
        DEMO.DEMO.GET_SV_SCORE('DEMO.DEMO.SV_AQ'):percentage::FLOAT
    ) AS grade;
```

### GET_LETTER_GRADE(pct FLOAT) → VARCHAR

Converts a percentage (0-100) to a letter grade string.

```sql
SELECT DEMO.DEMO.GET_LETTER_GRADE(85.5);  -- Returns 'B'
```

### ENHANCE_SEMANTIC_YAML(yaml_text VARCHAR) → VARCHAR

Python UDF that parses semantic view YAML and adds missing synonyms, descriptions, and custom instructions. Uses abbreviation expansion and domain-specific synonym mappings.

```sql
SELECT DEMO.DEMO.ENHANCE_SEMANTIC_YAML(
    SYSTEM$READ_YAML_FROM_SEMANTIC_VIEW('DEMO.DEMO.MY_VIEW')
);
```

---

## Python CLI

The Python scorer provides a richer analysis using YAML parsing. It requires a working Snowflake connection.

```bash
# Score a view (backward compatible)
SNOWFLAKE_CONNECTION_NAME=my_conn python3 semantic_quality_scorer.py DEMO.DEMO.SV_AQ

# Explicit score command
python3 semantic_quality_scorer.py score DEMO.DEMO.SV_AQ --connection my_conn

# JSON output
python3 semantic_quality_scorer.py score DEMO.DEMO.SV_AQ --json

# Preview optimization
python3 semantic_quality_scorer.py optimize DEMO.DEMO.FINANCIAL --connection my_conn

# Generate apply commands
python3 semantic_quality_scorer.py optimize DEMO.DEMO.FINANCIAL --apply --json

# Batch optimize schema
python3 semantic_quality_scorer.py optimize-schema DEMO.DEMO --min-score 0 --max-score 70
```

The Python version scores 7 categories (adds Naming Conventions) and provides per-issue details with column-level granularity. The `optimize` and `optimize-schema` commands call the corresponding Snowflake procedures.

---

## Testing

### Snowflake Test Suites

Install and run the full test suite:

```sql
-- Install test procedures (run once)
@tests/test_snowflake.sql

-- Run all 38 tests across 6 suites
CALL DEMO.DEMO.RUN_ALL_TESTS();
```

**Test suites:**

| Suite | Tests | What it covers |
|-------|-------|----------------|
| `TEST_SCORING` | 9 | Score range, grades, categories, determinism, error handling |
| `TEST_VALIDATION` | 6 | is_valid logic, issue detection, severity codes |
| `TEST_REPORT` | 4 | Report content, formatting, all sections present |
| `TEST_REMEDIATION` | 5 | Score projections, step completeness, priority values |
| `TEST_UDFS` | 4 | Grade boundaries, UDF/procedure parity |
| `TEST_OPTIMIZATION` | 10 | YAML enhancement, preview, apply commands, determinism |

### Python Unit Tests

```bash
# Install test dependencies
pip install pytest

# Run all tests
python3 -m pytest tests/test_scorer.py tests/test_optimization.py -v

# Run specific test class
python3 -m pytest tests/test_scorer.py::TestLetterGrade -v

# Run optimization tests only
python3 -m pytest tests/test_optimization.py -v

# Run with coverage
pip install pytest-cov
python3 -m pytest tests/ --cov=semantic_quality_scorer --cov-report=term-missing
```

**Python test coverage:**

| Class | Tests | What it covers |
|-------|-------|----------------|
| `TestLetterGrade` | 14 | All grade boundaries and edge cases |
| `TestScoreResult` | 2 | Dataclass defaults and construction |
| `TestQualityReport` | 2 | Report construction and JSON serialization |
| `TestScorerLogic` | 17 | All 7 scoring categories with full/minimal/empty models |
| `TestPrintReport` | 1 | Report output formatting |
| `TestEndToEnd` | 2 | Full scoring pipeline with mocked connection |
| `TestSemanticViewOptimizer` | 5 | Preview, apply, schema optimize, close |
| `TestPrintOptimizationResult` | 3 | Preview output, apply output, empty result |
| `TestPrintSchemaOptimization` | 3 | Schema output, empty schema, error views |
| `TestOptimizationResultStructure` | 6 | Required keys, improvement logic, serialization |

---

## Sample Results (DEMO.DEMO Schema)

| Semantic View | Score | Grade | Valid | Comments | Synonyms |
|---------------|-------|-------|-------|----------|----------|
| SV_AQ | 94% | **A** | Yes | 26 | 25 |
| TRAFFIC | 91% | **A-** | Yes | 19 | 18 |
| SVMTA | 85% | **B** | Yes | 50 | 6 |
| MTA | 83% | **B** | Yes | 36 | 35 |
| SVADSBAIRCRAFT | 79% | **C+** | No | 44 | 24 |
| WEATHER | 77% | **C+** | Yes | 40 | 39 |
| AIRQUALITY | 76% | **C** | No | 65 | 64 |
| SALES | 61.5% | **D-** | Yes | 11 | 0 |
| SVSTOCKVALUES | 61.5% | **D-** | Yes | 7 | 0 |
| FINANCIAL | 57% | **F** | Yes | 8 | 0 |

**Key findings:**
- Views with `is_valid = No` have multiple tables but no relationships defined
- The biggest differentiator between A and F grades is **synonyms** and **advanced features**
- Documentation alone cannot get a view above ~70%

---

## Best Practices Guide

### Getting to an A (90+)

| Category | What to do | Points |
|----------|-----------|--------|
| Documentation | Add `comment=` to every table and column | 25 |
| Structure | Define both `facts` and `dimensions` | 20 |
| Synonyms | Add 3-5 `synonyms=()` per element | 15 |
| Relationships | Define joins for all related tables | 15 |
| VQRs | Add `verified_queries` for top 5-10 questions | 6 |
| Instructions | Add `custom_instructions` for domain context | 4 |
| Metrics | Pre-define `metrics` for common aggregations | 3 |
| Filters | Add `filters` for frequent WHERE conditions | 2 |
| Completeness | Ensure 5+ comments, proper model name | 10 |

### Common Pitfalls

| Issue | Impact | Fix |
|-------|--------|-----|
| Multi-table view without relationships | Cross-table queries fail | Add relationship definitions |
| No synonyms | NL queries miss columns | Add business-term aliases |
| Facts only, no dimensions | Cannot group or filter | Add categorical columns as dimensions |
| No VQRs | Lower accuracy on common questions | Add verified SQL for top questions |
| Generic descriptions | Cortex misinterprets columns | Use specific, domain-relevant descriptions |

---

## Troubleshooting

| Error | Cause | Fix |
|-------|-------|-----|
| `Semantic view not found` | Wrong FQN or no access | Use full `DATABASE.SCHEMA.VIEW` format |
| `Score seems too low` | Missing DDL elements | Run `SELECT GET_DDL('SEMANTIC_VIEW', 'FQN')` to inspect |
| `Batch scoring timeout` | Too many views | Use `GET_SV_SCORE()` UDF instead of `SCORE_ALL_IN_SCHEMA` |
| `Python connection error` | Proxy or auth issues | Verify `SNOWFLAKE_CONNECTION_NAME` and network access |
| `Test failures` | Schema changed | Verify `DEMO.DEMO.SV_AQ` exists, re-run `TEST_SEMANTIC_SCORER()` |

---

## Project Structure

```
semanticeval/
├── .gitignore                       # Git ignore rules
├── README.md                        # This file
├── CONTRIBUTING.md                  # Contribution guidelines
├── install_semantic_scorer.sql      # Complete Snowflake installation script
│                                    #   - SCORE_SEMANTIC_VIEW (procedure)
│                                    #   - VALIDATE_SEMANTIC_VIEW (procedure)
│                                    #   - GENERATE_QUALITY_REPORT (procedure)
│                                    #   - GET_REMEDIATION (procedure)
│                                    #   - TEST_SEMANTIC_SCORER (procedure)
│                                    #   - SCORE_ALL_IN_SCHEMA (procedure)
│                                    #   - ENHANCE_SEMANTIC_YAML (Python UDF)
│                                    #   - PREVIEW_OPTIMIZATION (procedure)
│                                    #   - APPLY_OPTIMIZATION (procedure)
│                                    #   - OPTIMIZE_SCHEMA (procedure)
│                                    #   - GET_SV_SCORE (UDF)
│                                    #   - GET_LETTER_GRADE (UDF)
├── score_semantic_view.sql          # Standalone SQL scoring reference
├── semantic_quality_scorer.py       # Python CLI with scoring + optimization
└── tests/
    ├── __init__.py
    ├── test_scorer.py               # Python unit tests - scoring (pytest)
    ├── test_optimization.py         # Python unit tests - optimization (pytest)
    └── test_snowflake.sql           # Snowflake test suites (38 tests)
                                     #   - TEST_SCORING (9 tests)
                                     #   - TEST_VALIDATION (6 tests)
                                     #   - TEST_REPORT (4 tests)
                                     #   - TEST_REMEDIATION (5 tests)
                                     #   - TEST_UDFS (4 tests)
                                     #   - TEST_OPTIMIZATION (10 tests)
                                     #   - RUN_ALL_TESTS (master runner)
```

---

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines on adding scoring categories, tests, and procedures.

---

## License

Internal use. Not for redistribution.
