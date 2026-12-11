# Request TaxCloud data evidence

## Your responsibility

You supply the data question and scope, then judge whether the returned evidence supports
the claim. Production-data access and interpretation belong to the Devin investigation or
fix session through its playbook; Squadron does not need a production connection or tool catalog.

## Work with Devin

For empirical evidence about production, use `prod-sql-insights` in `txc-databricks`.
For A/B fixture and test-environment checks, use `write-taxcloud-sql-query` and
`query-staging-snapshot` in the SQL repository. Do not put
credentials, connection settings, SQL templates, or copied query procedures in its brief.

For case data gaps, ask the Devin session authoring cases to use ratevariant-case-data
and find an eligible situation or explain the coverage limit. Let Devin select substitute
merchants and investigate fixture requirements. A substitute must not be presented as the reported production transaction.

Ratevariant tests run against a stale, unmaintained SQL snapshot. Ground realistic
fixtures in production evidence, then check which prerequisites the test environment
lacks. Production observations do not establish that the test database contains those rows.

## Interpret the evidence

Production is the empirical source for actual configuration and transaction behavior;
record it in `production_evidence` with the governed source's freshness and completeness
limits. The stale FedTax/Reports copies support fixture inspection and controlled A/B
execution, not findings about real production conditions. Preserve the tested inputs
and fixture assumptions with captures. A controlled reproduction can explain a code
path but cannot substitute for production evidence that the reported case reaches it.

The workflow expects access to the curated production tools. Missing access or data
uses `txc_production_evidence`; do not replace that evidence with snapshot rows.

## Finish or pause

If access fails, have the Devin session check its environment wiring and report the missing
capability. Secrets remain in Devin's secret mechanism; use blocked_run for the resulting
operator dependency. Shared staging mutations run
through the repository's PR workflows, not ad hoc commands from a session.
