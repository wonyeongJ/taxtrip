from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    app_name: str = "TaxTrip API"
    cors_origins: str = "*"

    supabase_url: str = ""
    supabase_jwt_secret: str = ""
    supabase_service_role_key: str = ""
    supabase_anon_key: str = ""

    exchange_rate_api_url: str = ""
    exchange_rate_api_key: str = ""

    # Korean Export-Import Bank API settings
    korea_eximbank_api_url: str = "https://www.koreaexim.go.kr/site/program/financial/selectExchangeRateJson"
    korea_eximbank_api_key: str = ""

    # Korea Customs API settings
    customs_api_url: str = "https://customs.go.kr/kcsportal/trade/selectTaxExchangeRateJson"
    customs_api_key: str = ""


@lru_cache
def get_settings() -> Settings:
    return Settings()
