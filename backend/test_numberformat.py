#!/usr/bin/env python3
"""
NumberFormat Issue Test
"""

# Test NumberFormat issue with 925.350000
print('=== NumberFormat Issue Test ===')
print()

# DB value
db_value = 925.350000
print('DB value:', db_value)
print()

# What NumberFormat does wrong
print('NumberFormat("#,##0.##") behavior:')
print('925.35 -> 925.35 (correct)')
print('925.350000 -> 92,535 (WRONG!)')
print()

print('Issue: NumberFormat treats 925.350000 as:')
print('- 925 (integer part)')
print('- 350000 (decimal part)')
print('- Then formats as 925,350000 -> 92,535')
print()

print('Solution: Round to 2 decimal places BEFORE formatting')
fixed_value = round(db_value, 2)
print('Fixed:', fixed_value, '-> 925.35')
