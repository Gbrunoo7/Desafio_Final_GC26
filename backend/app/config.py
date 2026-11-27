from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

REPO_ROOT = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    # Fonte dos lugares: "supabase", "local" ou "auto" (Supabase se configurado, senão local).
    data_source: str = "auto"
    local_data_path: Path = REPO_ROOT / "data" / "lugares_exemplo.json"

    supabase_url: str = ""
    supabase_anon_key: str = ""
    supabase_table: str = "lugares"

    weather_api_url: str = ""

    # Provedor de LLM ainda não escolhido; sem ele o roteiro é montado por regras.
    ai_api_url: str = ""
    ai_api_key: str = ""

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


settings = Settings()
