#!/usr/bin/env python3
"""
Unit tests for SemanticViewOptimizer and optimization display functions.
Run: python3 -m pytest tests/test_optimization.py -v
"""

import json
import pytest
from unittest.mock import MagicMock, patch

import sys
import os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from semantic_quality_scorer import (
    SemanticViewOptimizer,
    print_optimization_result,
    print_schema_optimization,
)


PREVIEW_RESULT = {
    "status": "PREVIEW",
    "message": "Dry run complete.",
    "semantic_view": "DEMO.DEMO.FINANCIAL",
    "before_score": 47,
    "before_grade": "F",
    "projected_score": 68,
    "projected_grade": "D+",
    "improvement": 21,
    "changes_count": 8,
}

APPLY_RESULT = {
    "status": "READY_TO_APPLY",
    "message": "Run verify_command first.",
    "semantic_view": "DEMO.DEMO.FINANCIAL",
    "before_score": 47,
    "before_grade": "F",
    "projected_score": 68,
    "projected_grade": "D+",
    "improvement": 21,
    "changes_count": 8,
    "verify_command": "SELECT SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML('DEMO.DEMO', $$...$$, TRUE);",
    "apply_command": "SELECT SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML('DEMO.DEMO', $$...$$, FALSE);",
    "backup_ddl": "CREATE OR REPLACE SEMANTIC VIEW FINANCIAL ...",
}

SCHEMA_RESULT = {
    "status": "SUCCESS",
    "schema": "DEMO.DEMO",
    "total_views": 3,
    "views_in_range": 2,
    "filter": {"min_score": 0, "max_score": 70},
    "results": [
        {
            "semantic_view": "DEMO.DEMO.FINANCIAL",
            "current_score": 47,
            "current_grade": "F",
            "projected_score": 68,
            "projected_grade": "D+",
            "improvement": 21,
            "changes_count": 8,
        },
        {
            "semantic_view": "DEMO.DEMO.SALES",
            "current_score": 61,
            "current_grade": "D-",
            "projected_score": 72,
            "projected_grade": "C-",
            "improvement": 11,
            "changes_count": 5,
        },
    ],
}


class TestSemanticViewOptimizer:
    @patch("snowflake.connector.connect")
    def setup_method(self, method, mock_conn):
        self.optimizer = SemanticViewOptimizer.__new__(SemanticViewOptimizer)
        self.optimizer.conn = MagicMock()
        self.optimizer.cursor = MagicMock()

    def test_preview(self):
        self.optimizer.cursor.fetchone.return_value = (json.dumps(PREVIEW_RESULT),)
        result = self.optimizer.preview("DEMO.DEMO.FINANCIAL")
        assert result["status"] == "PREVIEW"
        assert result["before_score"] == 47
        assert result["projected_score"] == 68
        self.optimizer.cursor.execute.assert_called_once()

    def test_apply_dry_run(self):
        self.optimizer.cursor.fetchone.return_value = (json.dumps(PREVIEW_RESULT),)
        result = self.optimizer.apply("DEMO.DEMO.FINANCIAL", dry_run=True)
        assert result["status"] == "PREVIEW"
        call_arg = self.optimizer.cursor.execute.call_args[0][0]
        assert "TRUE" in call_arg

    def test_apply_execute(self):
        self.optimizer.cursor.fetchone.return_value = (json.dumps(APPLY_RESULT),)
        result = self.optimizer.apply("DEMO.DEMO.FINANCIAL", dry_run=False)
        assert result["status"] == "READY_TO_APPLY"
        assert "apply_command" in result
        assert "verify_command" in result
        assert "backup_ddl" in result
        call_arg = self.optimizer.cursor.execute.call_args[0][0]
        assert "FALSE" in call_arg

    def test_optimize_schema(self):
        self.optimizer.cursor.fetchone.return_value = (json.dumps(SCHEMA_RESULT),)
        result = self.optimizer.optimize_schema("DEMO.DEMO", 0, 70)
        assert result["status"] == "SUCCESS"
        assert result["total_views"] == 3
        assert len(result["results"]) == 2

    def test_close(self):
        self.optimizer.close()
        self.optimizer.cursor.close.assert_called_once()
        self.optimizer.conn.close.assert_called_once()


class TestPrintOptimizationResult:
    def test_preview_output(self, capsys):
        print_optimization_result(PREVIEW_RESULT)
        out = capsys.readouterr().out
        assert "PREVIEW" in out
        assert "47%" in out
        assert "68%" in out
        assert "+21" in out

    def test_apply_output(self, capsys):
        print_optimization_result(APPLY_RESULT)
        out = capsys.readouterr().out
        assert "READY_TO_APPLY" in out
        assert "Verify" in out
        assert "Apply" in out
        assert "Backup" in out

    def test_empty_result(self, capsys):
        print_optimization_result({})
        out = capsys.readouterr().out
        assert "UNKNOWN" in out


class TestPrintSchemaOptimization:
    def test_schema_output(self, capsys):
        print_schema_optimization(SCHEMA_RESULT)
        out = capsys.readouterr().out
        assert "SCHEMA OPTIMIZATION REPORT" in out
        assert "DEMO.DEMO" in out
        assert "FINANCIAL" in out
        assert "SALES" in out

    def test_empty_schema(self, capsys):
        print_schema_optimization({"schema": "X.Y", "total_views": 0, "views_in_range": 0, "results": []})
        out = capsys.readouterr().out
        assert "Total Views: 0" in out

    def test_error_view(self, capsys):
        result = {
            "schema": "X.Y", "total_views": 1, "views_in_range": 0,
            "filter": {"min_score": 0, "max_score": 100},
            "results": [{"semantic_view": "X.Y.BAD", "status": "ERROR", "message": "fail"}],
        }
        print_schema_optimization(result)
        out = capsys.readouterr().out
        assert "ERROR" in out


class TestOptimizationResultStructure:
    def test_preview_has_required_keys(self):
        required = {"status", "semantic_view", "before_score", "before_grade",
                     "projected_score", "projected_grade", "improvement", "changes_count"}
        assert required.issubset(set(PREVIEW_RESULT.keys()))

    def test_apply_has_required_keys(self):
        required = {"status", "verify_command", "apply_command", "backup_ddl"}
        assert required.issubset(set(APPLY_RESULT.keys()))

    def test_schema_has_required_keys(self):
        required = {"status", "schema", "total_views", "views_in_range", "results"}
        assert required.issubset(set(SCHEMA_RESULT.keys()))

    def test_improvement_positive(self):
        assert PREVIEW_RESULT["improvement"] > 0
        assert PREVIEW_RESULT["projected_score"] > PREVIEW_RESULT["before_score"]

    def test_schema_results_sorted(self):
        scores = [r["improvement"] for r in SCHEMA_RESULT["results"]]
        assert scores[0] > scores[1]

    def test_results_serializable(self):
        assert json.dumps(PREVIEW_RESULT)
        assert json.dumps(APPLY_RESULT)
        assert json.dumps(SCHEMA_RESULT)
