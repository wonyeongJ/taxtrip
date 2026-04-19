#!/usr/bin/env python3
"""
Fix Tax Exchange Rates Table Duplicates
"""

import os
from dotenv import load_dotenv
from supabase import create_client

def fix_tax_duplicates():
    """Fix duplicates in tax_exchange_rates table"""
    load_dotenv()
    
    # Supabase connection
    supabase = create_client(
        os.getenv('SUPABASE_URL'),
        os.getenv('SUPABASE_SERVICE_ROLE_KEY')
    )
    
    print('=== Fixing Tax Exchange Rates Duplicates ===')
    
    try:
        # Get all tax exchange rates
        result = supabase.table('tax_exchange_rates').select('*').execute()
        data = result.data
        
        print(f'Total rows before cleanup: {len(data)}')
        
        # Group by currency to find duplicates
        currency_groups = {}
        for row in data:
            currency = row['target_currency']
            if currency not in currency_groups:
                currency_groups[currency] = []
            currency_groups[currency].append(row)
        
        # Keep only the latest row for each currency
        rows_to_keep = []
        duplicates_removed = 0
        
        for currency, rows in currency_groups.items():
            # Sort by fetched_at descending to get the latest
            rows.sort(key=lambda x: x.get('fetched_at', ''), reverse=True)
            
            # Keep only the latest row
            rows_to_keep.append(rows[0])
            duplicates_removed += len(rows) - 1
        
        print(f'Duplicates to remove: {duplicates_removed}')
        print(f'Rows to keep: {len(rows_to_keep)}')
        
        # Delete all existing data
        print('Deleting all existing tax exchange rates...')
        supabase.table('tax_exchange_rates').delete().neq('base_currency', 'ZZZ').execute()
        
        # Insert the cleaned data
        print('Inserting cleaned data...')
        if rows_to_keep:
            supabase.table('tax_exchange_rates').insert(rows_to_keep).execute()
        
        # Verify the cleanup
        result = supabase.table('tax_exchange_rates').select('*').execute()
        final_data = result.data
        
        print(f'Total rows after cleanup: {len(final_data)}')
        
        # Show final currency list
        print('\n=== Final Currency List ===')
        for row in sorted(final_data, key=lambda x: x['target_currency']):
            print(f'{row["target_currency"]}: {row["rate"]} (effective: {row["effective_date"]})')
        
        print('\n*** Cleanup completed successfully! ***')
        
    except Exception as e:
        print(f'Error: {e}')

if __name__ == "__main__":
    fix_tax_duplicates()
