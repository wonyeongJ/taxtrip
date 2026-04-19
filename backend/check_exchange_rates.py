#!/usr/bin/env python3
"""Check exchange rates in database"""

from supabase import Client, create_client
from app.settings import get_settings

def check_exchange_rates():
    settings = get_settings()
    supabase = create_client(settings.supabase_url, settings.supabase_service_role_key)
    
    print("=== Realtime Exchange Rates ===")
    response = supabase.table("realtime_exchange_rates").select("*").execute()
    
    if response.data:
        for item in response.data:
            print(f"{item['target_currency']}: {item['rate']} (fetched: {item['fetched_at']})")
    else:
        print("No realtime exchange rates found")
    
    print("\n=== Tax Exchange Rates ===")
    response = supabase.table("tax_exchange_rates").select("*").execute()
    
    if response.data:
        for item in response.data:
            # Add unit label for JPY
            unit_label = ' (1 JPY)' if item['target_currency'] == 'JPY' else ''
            print(f"{item['target_currency']}: {item['rate']}{unit_label} (effective: {item['effective_date']})")
    else:
        print("No tax exchange rates found")

if __name__ == "__main__":
    check_exchange_rates()
