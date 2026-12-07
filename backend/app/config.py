from pathlib import Path

from pydantic import field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

REPO_ROOT = Path(__file__).resolve().parents[2]


class Settings(BaseSettings):
    # Fonte dos lugares: "supabase", "local" ou "auto" (Supabase se configurado, senão local).
    data_source: str = "auto"
    # Sem Supabase, usa os dados reais limpos pelo T1 (versionados no repositório). O arquivo
    # de exemplo (data/lugares_exemplo.json) continua disponível via LOCAL_DATA_PATH.
    local_data_path: Path = REPO_ROOT / "t1" / "processed" / "lugares_padronizados.json"

    supabase_url: str = ""
    supabase_anon_key: str = ""
    supabase_table: str = "lugares"

    weather_api_url: str = ""

    # IA: Google Gemini. Sem AI_API_KEY o roteiro é montado por regras.
    ai_api_key: str = ""
    ai_model: str = "gemini-2.5-flash"
    # 0 desliga o "raciocínio" interno (mais rápido); vazio deixa o padrão do modelo.
    ai_thinking_budget: int | None = 0
    ai_api_url: str = "https://generativelanguage.googleapis.com/v1beta"
    # Cabe no timeout de 15 s do app junto com o clima (5 s); estourou, vale o roteiro por regras.
    ai_timeout_seconds: float = 8.0

    # Origens liberadas no CORS, separadas por vírgula. "*" libera todas (o app nativo não
    # depende de CORS; isso vale para clientes web, como o Flutter Web e o Swagger em outro host).
    cors_origins: str = "*"

    @field_validator("local_data_path")
    @classmethod
    def _relative_to_repo(cls, path: Path) -> Path:
        # LOCAL_DATA_PATH relativo vale a partir da raiz do repositório, rode de onde rodar.
        return path if path.is_absolute() else REPO_ROOT / path

    @property
    def cors_origin_list(self) -> list[str]:
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


settings = Settings()
