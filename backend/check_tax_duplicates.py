#!/usr/bin/env python3
"""
Tax Exchange Rates Table Duplicate Analysis
"""

import os
from dotenv import load_dotenv
from supabase import create_client

def analyze_tax_duplicates():
    """Analyze duplicates in tax_exchange_rates table"""
    load_dotenv()
    
    # Supabase connection
    supabase = create_client(
        os.getenv('SUPABASE_URL'),
        os.getenv('SUPABASE_SERVICE_ROLE_KEY')
    )
    
    print('=== Tax Exchange Rates Table Analysis ===')
    
    try:
        result = supabase.table('tax_exchange_rates').select('*').execute()
        data = result.data
        
        print(f'Total rows: {len(data)}')
        print()
        
        # Group by currency to see duplicates
        currency_groups = {}
        for row in data:
            currency = row['target_currency']
            if currency not in currency_groups:
                currency_groups[currency] = []
            currency_groups[currency].append(row)
        
        print('=== Currency Groups ===')
        duplicates_found = False
        for currency, rows in sorted(currency_groups.items()):
            if len(rows) > 1:
                duplicates_found = True
                print(f'{currency}: {len(rows)} rows')
                for i, row in enumerate(rows):
                    rate = row.get('rate', 'N/A')
                    effective = row.get('effective_date', 'N/A')
                    fetched = row.get('fetched_at', 'N/A')
                    print(f'  [{i+1}] Rate: {rate}, Effective: {effective}, Fetched: {fetched}')
            else:
                rate = rows[0].get('rate', 'N/A')
                effective = rows[0].get('effective_date', 'N/A')
                print(f'{currency}: 1 row - Rate: {rate}, Effective: {effective}')
        
        print()
        if duplicates_found:
            print('*** DUPLICATES FOUND! ***')
            print()
            print('=== Problem Analysis ===')
            print('The tax_exchange_rates table has duplicate currency entries.')
            print('This suggests the upsert logic is not working correctly.')
            print('Expected: 1 row per currency')
            print('Actual: Multiple rows per currency')
        else:
            print('*** No duplicates found ***')
            
    except Exception as e:
        print(f'Error: {e}')

if __name__ == "__main__":
    analyze_tax_duplicates()
