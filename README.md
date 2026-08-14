# Customer Purchase Analysis

A customer analytics and retention project focused on understanding purchasing behavior, customer value, and churn risk using a structured SQL-based analysis layer and a Power BI dashboard.

This repository combines:

- a MySQL analytics script for customer segmentation and KPI logic
- a Power BI report for executive and operational storytelling
- supporting datasets and visual assets used for reporting and analysis

## Project Objective

The goal of this project is to help stakeholders answer key business questions such as:

- Who are the most valuable customers?
- What is the repeat purchase rate?
- Which customers are likely to churn?
- Which products drive repeat purchases?
- How do customer segments behave over time?
- What patterns explain customer lifetime value and cohort retention?

## Business Use Cases

This project is designed for customer analytics teams, business intelligence teams, and decision-makers who need actionable insights into:

- customer retention and loyalty
- revenue contribution by customer and segment
- product and channel performance
- repeat purchase behavior
- churn risk evaluation
- customer lifetime value (CLV)

## Repository Structure

```text
customer-purchase-analysis/
├── .gitignore
├── LICENSE
├── README.md
├── Customer_Purchase_Analysis_End-End-Project.pbix
├── data/
│   └── (raw or staged data files)
├── images/
│   ├── 01_Executive_Summary.png
│   ├── 02_RFM_Analysis.png
│   ├── 03_CLV_Analysis.png
│   ├── 04_Cohort_Retention.png
│   └── 05_Churn_Analysis.png
└── sql/
    └── query.sql
```

## Key Analysis Areas

The analytical workflow includes the following business intelligence components:

1. KPI summary
   - total customers
   - total orders
   - total revenue
   - average order value
   - average revenue per customer

2. Repeat purchase analysis
   - repeat purchase rate
   - customer frequency segmentation

3. RFM analysis
   - recency, frequency, monetary scoring
   - segment assignment and customer ranking

4. Customer value analysis
   - CLV distribution
   - first-order value vs lifetime value
   - product-level repeat drivers

5. Cohort and retention analysis
   - cohort retention matrix
   - monthly active customers trend

6. Churn analysis
   - days inactive
   - churn flag
   - at-risk and inactive customer identification

## Data Model

The analysis is built around an order-level staging table (`stg_orders`) with fields typically including:

- `customer_id`
- `invoice_no`
- `invoice_date`
- `country`
- `description`
- `quantity`
- `unit_price`
- `total_amount`

The SQL script calculates derived metrics such as:

- `total_amount = quantity * unit_price`
- customer frequency and segmentation
- recency and churn flags
- monetary and lifetime value metrics

## Setup Instructions

### Prerequisites

- MySQL 8.x or later
- Power BI Desktop (for report viewing/editing)
- Git for version control

### Database Setup

1. Create the database:

```sql
CREATE DATABASE customer_analytics;
USE customer_analytics;
```

2. Import your raw transactional data into a table such as `stg_orders`.

3. Run the SQL scripts in `sql/query.sql` to create:
   - KPI views
   - RFM views
   - CLV views
   - retention views
   - churn views
   - master customer mart view

### Power BI Usage

1. Open the Power BI file:
   - `Customer_Purchase_Analysis_End-End-Project.pbix`
2. Refresh the data source connection if needed.
3. Validate the dashboard visuals against the SQL output and business definitions.

## Dashboard Visuals

The project includes five core dashboard views covering the main analytics story.

### 1. Executive Summary

![Executive Summary](images/01_Executive_Summary.png)

### 2. RFM Analysis

![RFM Analysis](images/02_RFM_Analysis.png)

### 3. CLV Analysis

![CLV Analysis](images/03_CLV_Analysis.png)

### 4. Cohort Retention

![Cohort Retention](images/04_Cohort_Retention.png)

### 5. Churn Analysis

![Churn Analysis](images/05_Churn_Analysis.png)

## Example SQL Workflow

The core analytical logic is located in `sql/query.sql` and includes:

- customer KPI summaries
- repeat purchase rate calculations
- monthly customer activity trends
- churn signal identification
- customer segmentation and scoring
- cohort retention modeling
- CLV and RFM reporting

## Outputs

This project produces analytical outputs that can be used for:

- executive dashboards
- marketing segmentation plans
- retention strategy development
- customer health scoring
- product performance review
- lifecycle marketing optimization

## Technologies Used

- MySQL
- SQL analytics modeling
- Power BI
- Git for version control

## License

This project is licensed under the MIT License. See the [LICENSE](LICENSE) file for more details.

## Contact

This repository is intended as a customer analytics case study and reporting asset. It can be adapted for custom business datasets and analytical KPI frameworks.
