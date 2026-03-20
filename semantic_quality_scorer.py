#!/usr/bin/env python3
"""
Semantic Layer Quality Scorer for Snowflake
Measures semantic view quality and provides letter grade + percentage score.
"""

import os
import json
import argparse
from dataclasses import dataclass, field
from typing import Optional
import snowflake.connector


@dataclass
class ScoreResult:
    category: str
    max_points: int
    earned_points: float
    issues: list = field(default_factory=list)
    details: dict = field(default_factory=dict)


@dataclass 
class QualityReport:
    semantic_view: str
    total_score: float
    max_score: int
    percentage: float
    letter_grade: str
    categories: dict
    summary: dict
    recommendations: list


def get_letter_grade(percentage: float) -> str:
    if percentage >= 97: return "A+"
    if percentage >= 93: return "A"
    if percentage >= 90: return "A-"
    if percentage >= 87: return "B+"
    if percentage >= 83: return "B"
    if percentage >= 80: return "B-"
    if percentage >= 77: return "C+"
    if percentage >= 73: return "C"
    if percentage >= 70: return "C-"
    if percentage >= 67: return "D+"
    if percentage >= 63: return "D"
    if percentage >= 60: return "D-"
    return "F"


class SemanticQualityScorer:
    def __init__(self, connection_name: str):
        self.conn = snowflake.connector.connect(connection_name=connection_name)
        self.cursor = self.conn.cursor()

    def get_semantic_view_definition(self, fqn: str) -> dict:
        parts = fqn.upper().split(".")
        if len(parts) != 3:
            raise ValueError(f"Invalid FQN: {fqn}. Expected DATABASE.SCHEMA.VIEW_NAME")
        db, schema, view = parts
        
        query = f"""
        SELECT GET_DDL('SEMANTIC_VIEW', '{fqn}')
        """
        self.cursor.execute(query)
        ddl = self.cursor.fetchone()[0]
        
        yaml_start = ddl.find("$$") + 2
        yaml_end = ddl.rfind("$$")
        yaml_content = ddl[yaml_start:yaml_end].strip()
        
        import yaml
        return yaml.safe_load(yaml_content)

    def score_documentation(self, model: dict) -> ScoreResult:
        max_points = 25
        issues = []
        details = {"tables_with_desc": 0, "columns_with_desc": 0, "total_tables": 0, "total_columns": 0}
        
        tables = model.get("tables", [])
        details["total_tables"] = len(tables)
        
        for table in tables:
            if table.get("description"):
                details["tables_with_desc"] += 1
            else:
                issues.append(f"Table '{table.get('name')}' missing description")
            
            for col_type in ["dimensions", "time_dimensions", "facts"]:
                for col in table.get(col_type, []):
                    details["total_columns"] += 1
                    if col.get("description"):
                        details["columns_with_desc"] += 1
                    else:
                        issues.append(f"Column '{col.get('name')}' in table '{table.get('name')}' missing description")
        
        if details["total_tables"] == 0:
            return ScoreResult("Documentation", max_points, 0, issues, details)
        
        table_score = (details["tables_with_desc"] / details["total_tables"]) * 10 if details["total_tables"] > 0 else 0
        col_score = (details["columns_with_desc"] / details["total_columns"]) * 15 if details["total_columns"] > 0 else 0
        
        return ScoreResult("Documentation", max_points, table_score + col_score, issues[:10], details)

    def score_relationships(self, model: dict) -> ScoreResult:
        max_points = 20
        issues = []
        tables = model.get("tables", [])
        relationships = model.get("relationships", [])
        details = {"table_count": len(tables), "relationship_count": len(relationships)}
        
        if len(tables) <= 1:
            return ScoreResult("Relationships", max_points, max_points, [], details)
        
        expected_min = len(tables) - 1
        
        for rel in relationships:
            if not rel.get("left_columns") or not rel.get("right_columns"):
                issues.append(f"Relationship missing join columns")
            join_type = rel.get("relationship_type", "")
            if not join_type:
                issues.append(f"Relationship missing join type")
        
        if len(relationships) == 0:
            score = 0
            issues.append(f"No relationships defined for {len(tables)} tables")
        elif len(relationships) < expected_min:
            score = (len(relationships) / expected_min) * max_points * 0.8
            issues.append(f"Only {len(relationships)} relationships for {len(tables)} tables (expected at least {expected_min})")
        else:
            score = max_points - (len(issues) * 2)
        
        return ScoreResult("Relationships", max_points, max(0, score), issues, details)

    def score_naming_conventions(self, model: dict) -> ScoreResult:
        max_points = 15
        issues = []
        details = {"checked_names": 0, "valid_names": 0}
        
        import re
        valid_pattern = re.compile(r'^[A-Z][A-Z0-9_]*$')
        
        def check_name(name: str, context: str):
            details["checked_names"] += 1
            if valid_pattern.match(name.upper()):
                details["valid_names"] += 1
            else:
                issues.append(f"Non-standard name '{name}' in {context}")
        
        for table in model.get("tables", []):
            check_name(table.get("name", ""), "table")
            for col_type in ["dimensions", "time_dimensions", "facts"]:
                for col in table.get(col_type, []):
                    check_name(col.get("name", ""), f"table {table.get('name')}")
        
        if details["checked_names"] == 0:
            return ScoreResult("Naming Conventions", max_points, 0, issues, details)
        
        score = (details["valid_names"] / details["checked_names"]) * max_points
        return ScoreResult("Naming Conventions", max_points, score, issues[:5], details)

    def score_metrics(self, model: dict) -> ScoreResult:
        max_points = 15
        issues = []
        metrics = []
        fact_count = 0
        
        for table in model.get("tables", []):
            fact_count += len(table.get("facts", []))
            metrics.extend(table.get("metrics", []))
        
        details = {"metrics_count": len(metrics), "facts_count": fact_count}
        
        if fact_count == 0:
            return ScoreResult("Metrics", max_points, 5, ["No facts defined"], details)
        
        for metric in metrics:
            if not metric.get("description"):
                issues.append(f"Metric '{metric.get('name')}' missing description")
            if not metric.get("expression"):
                issues.append(f"Metric '{metric.get('name')}' missing expression")
        
        if len(metrics) == 0:
            score = max_points * 0.5
            issues.append("No computed metrics defined (consider adding aggregations)")
        else:
            metric_ratio = min(len(metrics) / max(fact_count, 1), 1.0)
            score = max_points * (0.5 + (metric_ratio * 0.5)) - (len(issues) * 1)
        
        return ScoreResult("Metrics", max_points, max(0, score), issues[:5], details)

    def score_custom_instructions(self, model: dict) -> ScoreResult:
        max_points = 10
        issues = []
        
        custom_instructions = model.get("custom_instructions", "")
        module_instructions = model.get("module_custom_instructions", {})
        
        details = {
            "has_custom_instructions": bool(custom_instructions),
            "custom_instructions_length": len(custom_instructions) if custom_instructions else 0,
            "has_module_instructions": bool(module_instructions),
            "module_count": len(module_instructions) if isinstance(module_instructions, dict) else 0
        }
        
        score = 0
        if custom_instructions:
            score += 5
            if len(custom_instructions) < 50:
                issues.append("Custom instructions are very short")
                score -= 1
        else:
            issues.append("No custom instructions defined")
        
        if module_instructions:
            score += 5
        else:
            issues.append("No module-specific instructions (sql_generation, question_categorization)")
            score += 2
        
        return ScoreResult("Custom Instructions", max_points, max(0, score), issues, details)

    def score_synonyms(self, model: dict) -> ScoreResult:
        max_points = 10
        issues = []
        synonym_count = 0
        total_columns = 0
        
        for table in model.get("tables", []):
            if table.get("synonyms"):
                synonym_count += len(table.get("synonyms", []))
            for col_type in ["dimensions", "time_dimensions", "facts"]:
                for col in table.get(col_type, []):
                    total_columns += 1
                    if col.get("synonyms"):
                        synonym_count += len(col.get("synonyms", []))
        
        details = {"synonym_count": synonym_count, "total_columns": total_columns}
        
        if total_columns == 0:
            return ScoreResult("Synonyms", max_points, 0, ["No columns found"], details)
        
        synonym_ratio = synonym_count / total_columns
        if synonym_ratio == 0:
            score = 3
            issues.append("No synonyms defined (add aliases for natural language matching)")
        elif synonym_ratio < 0.3:
            score = max_points * 0.5
            issues.append("Few synonyms defined (consider adding more)")
        else:
            score = max_points
        
        return ScoreResult("Synonyms", max_points, score, issues, details)

    def score_completeness(self, model: dict) -> ScoreResult:
        max_points = 5
        issues = []
        
        has_name = bool(model.get("name"))
        has_description = bool(model.get("description"))
        has_tables = len(model.get("tables", [])) > 0
        has_vqrs = len(model.get("verified_queries", [])) > 0
        
        details = {
            "has_name": has_name,
            "has_description": has_description,
            "has_tables": has_tables,
            "has_verified_queries": has_vqrs,
            "vqr_count": len(model.get("verified_queries", []))
        }
        
        score = 0
        if has_name: score += 1
        else: issues.append("Missing model name")
        
        if has_description: score += 1
        else: issues.append("Missing model description")
        
        if has_tables: score += 1
        else: issues.append("No tables defined")
        
        if has_vqrs: score += 2
        else: issues.append("No verified query references (VQRs) defined")
        
        return ScoreResult("Completeness", max_points, score, issues, details)

    def generate_recommendations(self, scores: list[ScoreResult]) -> list[str]:
        recommendations = []
        
        for score in scores:
            pct = (score.earned_points / score.max_points * 100) if score.max_points > 0 else 0
            if pct < 70:
                if score.category == "Documentation":
                    recommendations.append("🔴 CRITICAL: Add descriptions to all tables and columns for better NL understanding")
                elif score.category == "Relationships":
                    recommendations.append("🔴 CRITICAL: Define relationships between tables to enable cross-table queries")
                elif score.category == "Metrics":
                    recommendations.append("🟡 Add computed metrics (SUM, AVG, COUNT) for common aggregations")
                elif score.category == "Custom Instructions":
                    recommendations.append("🟡 Add custom instructions to guide SQL generation behavior")
                elif score.category == "Synonyms":
                    recommendations.append("🟢 Add synonyms for columns with domain-specific terminology")
                elif score.category == "Completeness":
                    recommendations.append("🟡 Add verified query references (VQRs) for better accuracy")
        
        return recommendations

    def score_semantic_view(self, fqn: str) -> QualityReport:
        model = self.get_semantic_view_definition(fqn)
        
        scores = [
            self.score_documentation(model),
            self.score_relationships(model),
            self.score_naming_conventions(model),
            self.score_metrics(model),
            self.score_custom_instructions(model),
            self.score_synonyms(model),
            self.score_completeness(model),
        ]
        
        total_earned = sum(s.earned_points for s in scores)
        total_max = sum(s.max_points for s in scores)
        percentage = (total_earned / total_max * 100) if total_max > 0 else 0
        
        categories = {
            s.category: {
                "score": round(s.earned_points, 1),
                "max": s.max_points,
                "percentage": round(s.earned_points / s.max_points * 100, 1) if s.max_points > 0 else 0,
                "issues": s.issues,
                "details": s.details
            }
            for s in scores
        }
        
        summary = {
            "tables": len(model.get("tables", [])),
            "total_columns": sum(
                len(t.get("dimensions", [])) + len(t.get("time_dimensions", [])) + len(t.get("facts", []))
                for t in model.get("tables", [])
            ),
            "relationships": len(model.get("relationships", [])),
            "metrics": sum(len(t.get("metrics", [])) for t in model.get("tables", [])),
            "vqrs": len(model.get("verified_queries", []))
        }
        
        return QualityReport(
            semantic_view=fqn,
            total_score=round(total_earned, 1),
            max_score=total_max,
            percentage=round(percentage, 1),
            letter_grade=get_letter_grade(percentage),
            categories=categories,
            summary=summary,
            recommendations=self.generate_recommendations(scores)
        )

    def close(self):
        self.cursor.close()
        self.conn.close()


class SemanticViewOptimizer:
    def __init__(self, connection_name: str):
        self.conn = snowflake.connector.connect(connection_name=connection_name)
        self.cursor = self.conn.cursor()

    def preview(self, fqn: str) -> dict:
        self.cursor.execute(f"CALL DEMO.DEMO.PREVIEW_OPTIMIZATION('{fqn}')")
        return json.loads(self.cursor.fetchone()[0])

    def apply(self, fqn: str, dry_run: bool = True) -> dict:
        dr = 'TRUE' if dry_run else 'FALSE'
        self.cursor.execute(f"CALL DEMO.DEMO.APPLY_OPTIMIZATION('{fqn}', {dr})")
        return json.loads(self.cursor.fetchone()[0])

    def optimize_schema(self, schema_fqn: str, min_score: float = 0, max_score: float = 100) -> dict:
        self.cursor.execute(f"CALL DEMO.DEMO.OPTIMIZE_SCHEMA('{schema_fqn}', {min_score}, {max_score})")
        return json.loads(self.cursor.fetchone()[0])

    def close(self):
        self.cursor.close()
        self.conn.close()


def print_optimization_result(result: dict):
    status = result.get("status", "UNKNOWN")
    print("\n" + "=" * 60)
    print(f"  SEMANTIC VIEW OPTIMIZATION - {status}")
    print("=" * 60)
    print(f"\n  Semantic View: {result.get('semantic_view', 'N/A')}")
    before = result.get("before_score", result.get("current_score", "N/A"))
    before_grade = result.get("before_grade", result.get("current_grade", "N/A"))
    after = result.get("projected_score", "N/A")
    after_grade = result.get("projected_grade", "N/A")
    print(f"\n  Before: {before}% ({before_grade})  ->  After: {after}% ({after_grade})")
    improvement = result.get("improvement", 0)
    print(f"  Improvement: +{improvement} points")
    print(f"  Changes: {result.get('changes_count', 0)}")

    if status == "READY_TO_APPLY":
        print(f"\n  To apply, run the following SQL commands:")
        print(f"  1. Verify: {result.get('verify_command', 'N/A')[:80]}...")
        print(f"  2. Apply:  {result.get('apply_command', 'N/A')[:80]}...")
        print(f"\n  Backup DDL saved in result JSON.")

    print("\n" + "=" * 60)


def print_schema_optimization(result: dict):
    print("\n" + "=" * 60)
    print(f"  SCHEMA OPTIMIZATION REPORT")
    print("=" * 60)
    print(f"\n  Schema: {result.get('schema', 'N/A')}")
    print(f"  Total Views: {result.get('total_views', 0)}")
    print(f"  Views in Range: {result.get('views_in_range', 0)}")
    filt = result.get("filter", {})
    print(f"  Filter: {filt.get('min_score', 0)}% - {filt.get('max_score', 100)}%")

    views = result.get("results", [])
    if views:
        print(f"\n  {'View':<40} {'Score':>6} {'Grade':>6} {'Projected':>10} {'Improv':>7}")
        print("  " + "-" * 72)
        for v in sorted(views, key=lambda x: x.get("improvement", 0), reverse=True):
            if v.get("status") == "ERROR":
                print(f"  {v.get('semantic_view',''):<40} {'ERROR':>6}")
            else:
                print(f"  {v.get('semantic_view',''):<40} {v.get('current_score',''):>5}% {v.get('current_grade',''):>5} {v.get('projected_score',''):>9}% {'+' + str(v.get('improvement', 0)):>6}")
    print("\n" + "=" * 60)


def print_report(report: QualityReport):
    print("\n" + "=" * 60)
    print(f"  SEMANTIC LAYER QUALITY REPORT")
    print("=" * 60)
    print(f"\n  📊 Semantic View: {report.semantic_view}")
    print(f"\n  ╔══════════════════════════════════════╗")
    print(f"  ║  OVERALL SCORE: {report.percentage:>5.1f}% | Grade: {report.letter_grade:<3} ║")
    print(f"  ╚══════════════════════════════════════╝")
    
    print(f"\n  Summary:")
    print(f"    Tables: {report.summary['tables']} | Columns: {report.summary['total_columns']}")
    print(f"    Relationships: {report.summary['relationships']} | Metrics: {report.summary['metrics']}")
    print(f"    Verified Queries: {report.summary['vqrs']}")
    
    print(f"\n  Category Breakdown:")
    print("  " + "-" * 50)
    for cat, data in report.categories.items():
        bar_len = int(data['percentage'] / 5)
        bar = "█" * bar_len + "░" * (20 - bar_len)
        print(f"  {cat:<22} [{bar}] {data['score']:>4.1f}/{data['max']:<2} ({data['percentage']:>5.1f}%)")
    
    if report.recommendations:
        print(f"\n  Recommendations:")
        print("  " + "-" * 50)
        for rec in report.recommendations:
            print(f"  • {rec}")
    
    print("\n" + "=" * 60)


def main():
    import sys
    from dataclasses import asdict

    parser = argparse.ArgumentParser(description="Semantic view quality scorer and optimizer")
    subparsers = parser.add_subparsers(dest="command")

    score_p = subparsers.add_parser("score", help="Score a semantic view")
    score_p.add_argument("semantic_view", help="DATABASE.SCHEMA.VIEW_NAME")
    score_p.add_argument("--connection", default=os.getenv("SNOWFLAKE_CONNECTION_NAME", "default"))
    score_p.add_argument("--json", action="store_true")

    opt_p = subparsers.add_parser("optimize", help="Preview or prepare optimization")
    opt_p.add_argument("semantic_view", help="DATABASE.SCHEMA.VIEW_NAME")
    opt_p.add_argument("--connection", default=os.getenv("SNOWFLAKE_CONNECTION_NAME", "default"))
    opt_p.add_argument("--apply", action="store_true", help="Generate apply commands (dry_run=FALSE)")
    opt_p.add_argument("--json", action="store_true")

    schema_p = subparsers.add_parser("optimize-schema", help="Batch optimize all views in schema")
    schema_p.add_argument("schema", help="DATABASE.SCHEMA")
    schema_p.add_argument("--connection", default=os.getenv("SNOWFLAKE_CONNECTION_NAME", "default"))
    schema_p.add_argument("--min-score", type=float, default=0)
    schema_p.add_argument("--max-score", type=float, default=100)
    schema_p.add_argument("--json", action="store_true")

    if len(sys.argv) > 1 and sys.argv[1] not in ("score", "optimize", "optimize-schema", "-h", "--help"):
        sys.argv.insert(1, "score")

    args = parser.parse_args()

    if args.command is None:
        parser.print_help()
        return

    if args.command == "score":
        scorer = SemanticQualityScorer(args.connection)
        try:
            report = scorer.score_semantic_view(args.semantic_view)
            if args.json:
                print(json.dumps(asdict(report), indent=2))
            else:
                print_report(report)
        finally:
            scorer.close()

    elif args.command == "optimize":
        optimizer = SemanticViewOptimizer(args.connection)
        try:
            result = optimizer.apply(args.semantic_view, dry_run=not args.apply)
            if args.json:
                print(json.dumps(result, indent=2))
            else:
                print_optimization_result(result)
        finally:
            optimizer.close()

    elif args.command == "optimize-schema":
        optimizer = SemanticViewOptimizer(args.connection)
        try:
            result = optimizer.optimize_schema(args.schema, args.min_score, args.max_score)
            if args.json:
                print(json.dumps(result, indent=2))
            else:
                print_schema_optimization(result)
        finally:
            optimizer.close()


if __name__ == "__main__":
    main()
