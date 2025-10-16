# DBT Snowflake Data Profiler

A secure data profiling solution for Snowflake that enables LLMs and analytical tools to understand your data structure without requiring direct table access.

## The Challenge

Large Language Models (LLMs) need context about your data to be effective, but providing access to production data raises security concerns. This project solves that by creating a secure profiling layer.

## The Solution

This project provides Snowflake User-Defined Functions (UDFs) that can profile your data using elevated privileges while allowing controlled access through a restricted role. The architecture leverages Snowflake's security model where UDFs run with the permissions of their owner, not the caller.

### Key Benefits

- **Secure**: UDFs run with elevated privileges, but users only get execution access
- **Comprehensive**: Profile table metadata, row counts, column statistics, and more
- **LLM-Ready**: Structured JSON outputs perfect for AI context
- **DBT Integration**: Ready-made macros for seamless integration with your dbt projects

## Quick Start

1. **Deploy UDFs**: Create the profiling functions with a role that has read access to your data
2. **Set up Security**: Grant execution permissions to users/roles that need profiling capabilities
3. **Integrate with dbt**: Copy the provided macros into your dbt project
4. **Profile Your Data**: Use the macros or call UDFs directly to generate data profiles

> 📋 **Detailed Setup Instructions**: See [SETUP.md](SETUP.md) for complete deployment guide with examples.

## Architecture

```
┌─────────────────┐    ┌──────────────────┐    ┌─────────────────┐
│   User/LLM      │───▶│  Profiler UDFs   │───▶│  Production     │
│ (Limited Role)  │    │ (Elevated Role)   │    │     Data        │
└─────────────────┘    └──────────────────┘    └─────────────────┘
```

## Available Profiling Functions

- **Table Row Count**: Get accurate row counts
- **Table Metadata**: Column types, constraints, and table information
- **Data Profile**: Null counts, distinct values, uniqueness analysis
- **Column Values**: Distinct values for categorical columns
- **Primary Key Detection**: Intelligent primary key suggestions

## Roadmap

- [ ] DBT package for easier installation
- [ ] Example prompts for generating dbt tests and YAML
- [ ] Support for dbt 1.11+ UDF features
- [ ] Template security roles and permissions
- [ ] Integration examples with popular LLM frameworks