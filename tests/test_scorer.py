#!/usr/bin/env python3
"""
Unit tests for semantic_quality_scorer.py
Run: python3 -m pytest tests/test_scorer.py -v
"""

import json
import pytest
from unittest.mock import MagicMock, patch
from dataclasses import asdict

import sys
import os
sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from semantic_quality_scorer import (
    get_letter_grade,
    ScoreResult,
    QualityReport,
    SemanticQualityScorer,
    print_report,
)


class TestLetterGrade:
    def test_a_plus(self):
        assert get_letter_grade(97) == "A+"
        assert get_letter_grade(100) == "A+"

    def test_a(self):
        assert get_letter_grade(93) == "A"
        assert get_letter_grade(96.9) == "A"

    def test_a_minus(self):
        assert get_letter_grade(90) == "A-"
        assert get_letter_grade(92.9) == "A-"

    def test_b_plus(self):
        assert get_letter_grade(87) == "B+"

    def test_b(self):
        assert get_letter_grade(83) == "B"

    def test_b_minus(self):
        assert get_letter_grade(80) == "B-"

    def test_c_plus(self):
        assert get_letter_grade(77) == "C+"

    def test_c(self):
        assert get_letter_grade(73) == "C"

    def test_c_minus(self):
        assert get_letter_grade(70) == "C-"

    def test_d_plus(self):
        assert get_letter_grade(67) == "D+"

    def test_d(self):
        assert get_letter_grade(63) == "D"

    def test_d_minus(self):
        assert get_letter_grade(60) == "D-"

    def test_f(self):
        assert get_letter_grade(59) == "F"
        assert get_letter_grade(0) == "F"

    def test_boundaries(self):
        assert get_letter_grade(96.999) == "A"
        assert get_letter_grade(97.0) == "A+"
        assert get_letter_grade(59.999) == "F"
        assert get_letter_grade(60.0) == "D-"


class TestScoreResult:
    def test_defaults(self):
        sr = ScoreResult("Test", 10, 5.0)
        assert sr.category == "Test"
        assert sr.max_points == 10
        assert sr.earned_points == 5.0
        assert sr.issues == []
        assert sr.details == {}

    def test_with_issues(self):
        sr = ScoreResult("Doc", 25, 10.0, ["missing desc"], {"count": 1})
        assert len(sr.issues) == 1
        assert sr.details["count"] == 1


class TestQualityReport:
    def test_construction(self):
        rpt = QualityReport(
            semantic_view="DB.SCH.V",
            total_score=80.0,
            max_score=100,
            percentage=80.0,
            letter_grade="B-",
            categories={},
            summary={},
            recommendations=[],
        )
        assert rpt.letter_grade == "B-"
        assert rpt.percentage == 80.0

    def test_serializable(self):
        rpt = QualityReport("A.B.C", 50.0, 100, 50.0, "F", {}, {}, ["fix it"])
        d = asdict(rpt)
        assert json.dumps(d)


FULL_MODEL = {
    "name": "test_model",
    "description": "A test model",
    "tables": [
        {
            "name": "ORDERS",
            "description": "Order data",
            "base_table": {"database": "DB", "schema": "SCH", "table": "TBL_ORDERS"},
            "dimensions": [
                {"name": "STATUS", "description": "Order status", "synonyms": ["state"]},
                {"name": "REGION", "description": "Region", "synonyms": ["area"]},
            ],
            "time_dimensions": [
                {"name": "ORDER_DATE", "description": "Date of order"},
            ],
            "facts": [
                {"name": "AMOUNT", "description": "Order amount", "synonyms": ["total"]},
                {"name": "QTY", "description": "Quantity"},
            ],
            "metrics": [
                {"name": "TOTAL_AMOUNT", "description": "Sum of amounts", "expression": "SUM(AMOUNT)"},
            ],
        },
        {
            "name": "CUSTOMERS",
            "description": "Customer data",
            "base_table": {"database": "DB", "schema": "SCH", "table": "TBL_CUST"},
            "dimensions": [
                {"name": "NAME", "description": "Customer name", "synonyms": ["customer"]},
            ],
            "facts": [],
        },
    ],
    "relationships": [
        {
            "left_table": "ORDERS",
            "right_table": "CUSTOMERS",
            "left_columns": ["CUST_ID"],
            "right_columns": ["ID"],
            "relationship_type": "many_to_one",
        }
    ],
    "verified_queries": [
        {"question": "total revenue", "sql": "SELECT SUM(AMOUNT) FROM TBL_ORDERS"},
    ],
    "custom_instructions": "When asked about revenue, always use the AMOUNT fact.",
    "module_custom_instructions": {"sql_generation": "Prefer SUM over COUNT for totals."},
}

MINIMAL_MODEL = {
    "tables": [
        {
            "name": "RAW",
            "facts": [{"name": "VAL"}],
            "dimensions": [],
        }
    ],
}


class TestScorerLogic:
    @patch("snowflake.connector.connect")
    def setup_method(self, method, mock_conn):
        self.scorer = SemanticQualityScorer.__new__(SemanticQualityScorer)
        self.scorer.conn = MagicMock()
        self.scorer.cursor = MagicMock()

    def test_documentation_full(self):
        result = self.scorer.score_documentation(FULL_MODEL)
        assert result.category == "Documentation"
        assert result.max_points == 25
        assert result.earned_points > 20
        assert len(result.issues) == 0

    def test_documentation_minimal(self):
        result = self.scorer.score_documentation(MINIMAL_MODEL)
        assert result.earned_points < 5
        assert len(result.issues) > 0

    def test_documentation_empty(self):
        result = self.scorer.score_documentation({"tables": []})
        assert result.earned_points == 0

    def test_relationships_multi_table_with_rels(self):
        result = self.scorer.score_relationships(FULL_MODEL)
        assert result.earned_points > 0

    def test_relationships_single_table(self):
        result = self.scorer.score_relationships(MINIMAL_MODEL)
        assert result.earned_points == result.max_points

    def test_relationships_multi_table_no_rels(self):
        model = {
            "tables": [{"name": "A"}, {"name": "B"}],
            "relationships": [],
        }
        result = self.scorer.score_relationships(model)
        assert result.earned_points == 0
        assert any("No relationships" in i for i in result.issues)

    def test_naming_conventions_good(self):
        result = self.scorer.score_naming_conventions(FULL_MODEL)
        assert result.earned_points == result.max_points

    def test_naming_conventions_bad(self):
        model = {
            "tables": [
                {
                    "name": "bad-name!",
                    "dimensions": [{"name": "also bad!"}],
                    "facts": [],
                }
            ]
        }
        result = self.scorer.score_naming_conventions(model)
        assert result.earned_points < result.max_points

    def test_metrics_with_metrics(self):
        result = self.scorer.score_metrics(FULL_MODEL)
        assert result.earned_points > 7.5

    def test_metrics_no_metrics(self):
        model = {
            "tables": [{"name": "T", "facts": [{"name": "X"}], "metrics": []}]
        }
        result = self.scorer.score_metrics(model)
        assert any("No computed metrics" in i for i in result.issues)

    def test_metrics_no_facts(self):
        model = {"tables": [{"name": "T", "facts": []}]}
        result = self.scorer.score_metrics(model)
        assert result.earned_points == 5

    def test_custom_instructions_full(self):
        result = self.scorer.score_custom_instructions(FULL_MODEL)
        assert result.earned_points == 10

    def test_custom_instructions_none(self):
        result = self.scorer.score_custom_instructions(MINIMAL_MODEL)
        assert result.earned_points < 5

    def test_synonyms_with_synonyms(self):
        result = self.scorer.score_synonyms(FULL_MODEL)
        assert result.earned_points > 5

    def test_synonyms_none(self):
        result = self.scorer.score_synonyms(MINIMAL_MODEL)
        assert result.earned_points <= 3

    def test_completeness_full(self):
        result = self.scorer.score_completeness(FULL_MODEL)
        assert result.earned_points == 5

    def test_completeness_minimal(self):
        result = self.scorer.score_completeness(MINIMAL_MODEL)
        assert result.earned_points < 5

    def test_recommendations_low_scores(self):
        low_scores = [
            ScoreResult("Documentation", 25, 5.0),
            ScoreResult("Relationships", 20, 0.0),
            ScoreResult("Metrics", 15, 3.0),
            ScoreResult("Custom Instructions", 10, 1.0),
            ScoreResult("Synonyms", 10, 1.0),
            ScoreResult("Completeness", 5, 1.0),
        ]
        recs = self.scorer.generate_recommendations(low_scores)
        assert len(recs) >= 4

    def test_recommendations_high_scores(self):
        high_scores = [
            ScoreResult("Documentation", 25, 25.0),
            ScoreResult("Relationships", 20, 20.0),
        ]
        recs = self.scorer.generate_recommendations(high_scores)
        assert len(recs) == 0


class TestPrintReport:
    def test_print_report_runs(self, capsys):
        rpt = QualityReport(
            semantic_view="DB.SCH.V",
            total_score=75.0,
            max_score=100,
            percentage=75.0,
            letter_grade="C",
            categories={
                "Documentation": {"score": 20.0, "max": 25, "percentage": 80.0, "issues": [], "details": {}},
                "Synonyms": {"score": 10.0, "max": 15, "percentage": 66.7, "issues": [], "details": {}},
            },
            summary={"tables": 2, "total_columns": 10, "relationships": 1, "metrics": 0, "vqrs": 0},
            recommendations=["Add VQRs"],
        )
        print_report(rpt)
        captured = capsys.readouterr()
        assert "75.0%" in captured.out
        assert "Grade: C" in captured.out
        assert "Add VQRs" in captured.out


class TestEndToEnd:
    @patch("snowflake.connector.connect")
    def test_score_semantic_view(self, mock_connect):
        mock_cursor = MagicMock()
        mock_connect.return_value.cursor.return_value = mock_cursor

        scorer = SemanticQualityScorer.__new__(SemanticQualityScorer)
        scorer.conn = mock_connect.return_value
        scorer.cursor = mock_cursor

        with patch.object(scorer, "get_semantic_view_definition", return_value=FULL_MODEL):
            report = scorer.score_semantic_view("DB.SCH.V")

        assert 0 <= report.percentage <= 100
        assert report.letter_grade in ("A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D+", "D", "D-", "F")
        assert report.total_score <= report.max_score
        assert len(report.categories) == 7

        cat_sum = sum(c["score"] for c in report.categories.values())
        assert abs(cat_sum - report.total_score) < 0.1

    @patch("snowflake.connector.connect")
    def test_score_minimal_view(self, mock_connect):
        scorer = SemanticQualityScorer.__new__(SemanticQualityScorer)
        scorer.conn = MagicMock()
        scorer.cursor = MagicMock()

        with patch.object(scorer, "get_semantic_view_definition", return_value=MINIMAL_MODEL):
            report = scorer.score_semantic_view("DB.SCH.V")

        assert report.percentage < 50
        assert report.letter_grade == "F"
        assert len(report.recommendations) > 0
