# THE/STUDIO SQL Case

This project solves a revenue attribution and conversion problem using SQL.

## Goal

Calculate:
- Paid Revenue per Sales Rep
- Lead Conversion (Paid DIY Orders / Total DIY Leads)

## Logic

1. Paid Date is not available in invoices  
   It is derived from checkout transitions where state = 'completed'

2. Invoices are not directly linked to checkouts  
   The connection is made through the orders table

3. Attribution logic:
   - VirtualCustomer: revenue is assigned to the invoice creator
   - Customer: revenue is assigned to the HubSpot contact owner

4. Avoiding duplication:
   - One invoice can be linked to multiple orders  
   - Aggregation is done at invoice level before calculations

## Output

Query 1:
- Paid invoices with correct attribution

Query 2:
- Paid revenue and lead conversion per rep

## Tech

- BigQuery SQL
