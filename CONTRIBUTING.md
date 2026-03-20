# Contributing to Semantic Layer Quality Scorer

## Adding a New Scoring Category

1. Add logic to `SCORE_SEMANTIC_VIEW` in `install_semantic_scorer.sql`
2. Update the `max_score` total and `percentage` calculation
3. Add corresponding logic to `GET_SV_SCORE` UDF
4. Add tests to both `tests/test_snowflake.sql` and `tests/test_scorer.py`
5. Update the scoring table in `README.md`

## Adding Tests

### Snowflake Tests
Add test cases inside the appropriate suite procedure in `tests/test_snowflake.sql`.
Follow the existing pattern:

```sql
tn := 'your_test_name';
BEGIN
    -- test logic
    IF (condition) THEN
        tp_flag := TRUE; msg := 'Pass message'; tp := tp + 1;
    ELSE
        tp_flag := FALSE; msg := 'Fail message'; tf := tf + 1;
    END IF;
EXCEPTION WHEN OTHER THEN tp_flag := FALSE; msg := SQLERRM; tf := tf + 1;
END;
res := ARRAY_APPEND(res, OBJECT_CONSTRUCT('test', tn, 'passed', tp_flag, 'message', msg));
```

### Python Tests
Add tests to `tests/test_scorer.py` using pytest. Mock the Snowflake connection:

```python
@patch("snowflake.connector.connect")
def test_something(self, mock_connect):
    scorer = SemanticQualityScorer.__new__(SemanticQualityScorer)
    scorer.conn = MagicMock()
    scorer.cursor = MagicMock()
    # test logic
```

## Running Tests

```bash
# Snowflake (deploy then run)
CALL DEMO.DEMO.RUN_ALL_TESTS();

# Python
python3 -m pytest tests/test_scorer.py -v
```

## Code Style

- SQL: UPPERCASE keywords, lowercase variables, 4-space indent
- Python: PEP 8, type hints, dataclasses for structured data
- No comments unless explaining non-obvious logic
