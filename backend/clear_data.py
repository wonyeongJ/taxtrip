#!/usr/bin/env python3
"""
데이터 초기화 스크립트
"""

import os
from dotenv import load_dotenv
from supabase import create_client

def clear_all_data():
    """모든 환율 데이터 초기화"""
    load_dotenv()
    
    # Supabase 연결
    supabase = create_client(
        os.getenv('SUPABASE_URL'),
        os.getenv('SUPABASE_SERVICE_ROLE_KEY')
    )
    
    try:
        # 실시간 환율 데이터 초기화
        print('실시간 환율 데이터 초기화...')
        result = supabase.table('realtime_exchange_rates').delete().neq('id', 0).execute()
        print(f'삭제된 실시간 환율 데이터: {len(result.data) if result.data else 0}개')
        
        # 세금 환율 데이터 초기화
        print('세금 환율 데이터 초기화...')
        result = supabase.table('tax_exchange_rates').delete().neq('id', 0).execute()
        print(f'삭제된 세금 환율 데이터: {len(result.data) if result.data else 0}개')
        
        print('데이터 초기화 완료!')
        
    except Exception as e:
        print(f'오류 발생: {e}')

if __name__ == "__main__":
    clear_all_data()
